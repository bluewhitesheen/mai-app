/// 抓遊玩次數的流程（T24c）：挑要抓的歌、依序開單曲頁、每頁抓完就存。
///
/// - 依序抓，不並行、不重試。單曲頁之前等 [playStatsPageInterval]，成績清單之前等
///   [netRecordPageInterval]。
/// - 每頁抓完就寫進資料庫，隨時停下來都不會白抓，下次從剩下的接著來。
/// - 登入失效、連不上、伺服器異常就停。單一首讀不懂就記下來跳過（隔
///   [playStatsSkipFor] 才再試），連續 [playStatsMaxUnreadable] 首讀不懂就停，當作官方
///   改版。
/// - 開單曲頁要用成績清單給的 `idx`（[NetRecord.idx]），每次抓清單都不一樣，能放多久也
///   不知道，所以一份清單最多用 [playStatsListMaxAge]。
/// - log 只印數量和錯誤種類，不印曲名、次數、`idx`。
library;

import 'package:flutter/foundation.dart';

import '../../domain/play_stats.dart';
import '../../domain/rating.dart';
import '../db/app_database.dart';
import '../db/domain_mapping.dart';
import '../db/play_stats_dao.dart';
import '../net/net_client.dart';
import '../net/net_music_detail_parser.dart';
import '../net/net_music_detail_source.dart';
import '../net/net_record_parser.dart';
import '../net/net_records_fetcher.dart';
import '../net/net_regions.dart';
import '../songs/catalog.dart';
import '../songs/song_matcher.dart';
import 'sync_writer.dart';

/// 抓單曲頁之前等多久（上一個回應收完才開始算）。一頁只有約 25 KB，所以比成績清單的
/// [netRecordPageInterval] 短。
const Duration playStatsPageInterval = Duration(milliseconds: 500);

/// 同步最後補遊玩次數，最多花多久。時間到就不再送新的請求。
const Duration playStatsSyncLimit = Duration(minutes: 3);

/// 一次抓完時，一份成績清單最多用多久，超過就重抓一份。跟 [playStatsSyncLimit] 一樣長，
/// 這樣兩種抓法對 `idx` 能放多久的假設相同。每首約 0.95 秒，所以一份約用 190 首。
const Duration playStatsListMaxAge = playStatsSyncLimit;

/// 連續幾首讀不懂就停。
const int playStatsMaxUnreadable = 3;

/// 預估抓 [songs] 首要多久：一頁約 0.95 秒（實測，含每 190 首左右重抓一次清單）。
Duration estimatePlayStatsTime(int songs) =>
    Duration(milliseconds: songs * 950);

/// 全部類別的 MASTER 清單。一般歌曲的每種類型都有 MASTER，沒玩過的也列出來、也有 `idx`，
/// 宴的 `idx` 則由宴清單提供。
final NetRecordPageSpec _masterList = netRecordPages.firstWhere(
  (p) => p.difficulty == DifficultyCode.master,
);

/// 從資料庫挑出 [region] 要抓單曲頁的歌。歌曲資料要已經匯入。
///
/// 對不到歌曲資料的成績不在裡面：沒有 song_id 可以存。換歌曲資料後對到了就會出現。
Future<PlayStatsPlan> loadPlayStatsPlan(
  AppDatabase db,
  NetRegion region, {
  required DateTime now,
}) async {
  final charts = <(String, String), List<(DbBestRecord, BestRecord?)>>{};
  for (final row in await db.recordsDao.bestRecordsWithCharts(region)) {
    if (row.record.songId case final songId?) {
      (charts[(songId, row.record.type)] ??= []).add((
        row.record,
        bestRecordOf(row, region),
      ));
    }
  }
  final b50 = computeB50([
    for (final scores in charts.values)
      for (final (_, record) in scores) ?record,
  ]);
  final inB50 = {for (final r in b50.old.followedBy(b50.fresh)) r.chart.id};

  final plays = <(String, String), Map<String, DateTime>>{};
  for (final p in await db.playStatsDao.latestPlays(region)) {
    (plays[(p.songId, p.type)] ??= {})[p.difficulty] = p.playedAt;
  }
  final official = <(String, String), Map<String, DateTime>>{};
  for (final s in await db.playStatsDao.stats(region)) {
    (official[(s.songId, s.type)] ??= {})[s.difficulty] = s.lastPlayedAt;
  }
  final pages = {
    for (final p in await db.playStatsDao.pages(region)) (p.songId, p.type): p,
  };

  T highest<T extends num>(Iterable<T> xs) =>
      xs.reduce((a, b) => a > b ? a : b);
  return planPlayStats([
    for (final MapEntry(key: song, value: scores) in charts.entries)
      PlayStatsSong(
        songId: song.$1,
        type: song.$2,
        achievement: highest(scores.map((s) => s.$1.achievement)) / 10000,
        constant: highest(scores.map((s) => s.$2?.chart.ratingConstant ?? 0)),
        inB50: scores.any((s) => inB50.contains(s.$2?.chart.id)),
        latestPlays: plays[song] ?? const {},
        officialLastPlayed: official[song] ?? const {},
        fetchedAt: pages[song]?.fetchedAt,
        scoreChanged: pages[song]?.scoreChanged ?? false,
        skippedAt: pages[song]?.skippedAt,
      ),
  ], now: now);
}

/// 為什麼停下來。
enum PlayStatsStop {
  /// 全部抓完了
  finished,

  /// 到了時間上限
  timeUp,

  /// 使用者按了停止（或登入被清掉）
  stopped,

  /// 連續 [playStatsMaxUnreadable] 首讀不懂
  unreadable,

  /// 其他錯誤，見 [PlayStatsRunResult.error]
  error,
}

/// 抓到哪裡了。
@immutable
class PlayStatsProgress {
  const PlayStatsProgress({
    required this.total,
    this.done = 0,
    this.skipped = 0,
    this.loadingList = false,
  });

  /// 這次開始時要抓的首數。
  final int total;

  /// 抓好、存起來的首數。
  final int done;

  /// 讀不懂、或官方清單裡沒有，跳過的首數。
  final int skipped;

  /// 正在抓成績清單，不是單曲頁。
  final bool loadingList;

  int get remaining => total - done - skipped;
}

/// 一次抓取的結果。
@immutable
class PlayStatsRunResult {
  const PlayStatsRunResult(this.progress, this.stop, [this.error]);

  final PlayStatsProgress progress;
  final PlayStatsStop stop;

  /// [PlayStatsStop.error] 的原因：[NetFetchException] 或 [SyncWriteException]。
  final Exception? error;

  /// 停下來的原因，畫面上顯示用；不是錯誤是 null。
  String? get errorMessage => switch (stop) {
    PlayStatsStop.unreadable =>
      '連續 $playStatsMaxUnreadable 首讀不懂，官方網頁可能改版了，先停下來。',
    PlayStatsStop.error => playStatsErrorMessage(error),
    _ => null,
  };
}

/// [error] 是登入失效：要重新登入才能再抓。
bool isPlayStatsSessionExpired(Object? error) =>
    error is NetFetchException &&
    error.kind == NetFetchErrorKind.sessionExpired;

/// 抓遊玩次數的錯誤在畫面上顯示的訊息。
String playStatsErrorMessage(Object? error) => switch (error) {
  NetFetchException(:final message) => message,
  SyncWriteException(:final message) => message,
  PlayStatsNotListedException(:final message) => message,
  _ => const NetFetchException(NetFetchErrorKind.unexpected).message,
};

/// 存好一頁時呼叫：難度 → 遊玩次數，頁面上沒列的難度不在裡面。
typedef PlayStatsSaved = void Function(
  String songId,
  String type,
  Map<String, PlayStats> charts,
  DateTime fetchedAt,
);

/// 依 [loadPlayStatsPlan] 的順序抓單曲頁。不丟例外，錯誤放在結果裡。
///
/// [listed] 是同步剛抓到的成績清單，給了就只用它的 `idx`，不再抓清單；沒給就自己抓。
/// [timeLimit] 從呼叫時開始算。[stopRequested] 回 true 就停，已經送出的那一頁還是會存；
/// [isCancelled]（登入被清掉、換帳號）回 true 也停，但那一頁不存。
Future<PlayStatsRunResult> fetchPlayStats(
  AppDatabase db, {
  required NetRegion region,
  required Future<NetMusicDetailSource> Function() open,
  required DateTime Function() now,
  required Future<void> Function(Duration) wait,
  required bool Function() stopRequested,
  required bool Function() isCancelled,
  Iterable<NetRecord>? listed,
  Duration? timeLimit,
  void Function(PlayStatsProgress progress)? onProgress,
  PlayStatsSaved? onSaved,
}) async {
  final deadline = timeLimit == null ? null : now().add(timeLimit);
  var progress = const PlayStatsProgress(total: 0);
  void report({int done = 0, int skipped = 0, bool loadingList = false}) {
    progress = PlayStatsProgress(
      total: progress.total,
      done: progress.done + done,
      skipped: progress.skipped + skipped,
      loadingList: loadingList,
    );
    onProgress?.call(progress);
  }

  PlayStatsRunResult result(PlayStatsStop stop, [Exception? error]) {
    debugPrint(
      '[stats] ${stop.name}: ${progress.done} done, ${progress.skipped} '
      'skipped, ${progress.remaining} left${error == null ? '' : ' ($error)'}',
    );
    return PlayStatsRunResult(progress, stop, error);
  }

  // 同步剛抓完別的頁，所以第一頁之前也要等。
  final pace = _Pace(wait, waitFirst: listed != null);

  /// 等到可以送下一個請求；不能再送了就回原因。
  Future<PlayStatsStop?> next(Duration interval) async {
    await pace.next(interval);
    if (stopRequested() || isCancelled()) return PlayStatsStop.stopped;
    if (deadline != null && !now().isBefore(deadline)) {
      return PlayStatsStop.timeUp;
    }
    return null;
  }

  NetMusicDetailSource? source;
  try {
    final (plan, matcher) = await _database(
      () async => (
        await loadPlayStatsPlan(db, region, now: now()),
        await db.recordsDao.buildSongMatcher(),
      ),
    );
    final includeUtage =
        listed == null || listed.any((r) => r.type == ChartTypeCode.utage);
    final targets = plan.targets
        .where((t) => t.type != ChartTypeCode.utage || includeUtage)
        .toList();
    progress = PlayStatsProgress(total: targets.length);
    report();

    final synced = listed == null ? null : _listedSongs(listed, matcher);
    final lists = <NetRecordPageSpec, Map<(String, String), NetRecord>>{};
    final times = <NetRecordPageSpec, DateTime>{};
    var unreadable = 0;
    // 宴的清單讀不懂時只略過宴，一般歌曲照抓，最後才回報。
    NetFetchException? utageError;
    for (final target in targets) {
      if (stopRequested() || isCancelled()) {
        return result(PlayStatsStop.stopped);
      }
      final isUtage = target.type == ChartTypeCode.utage;
      if (isUtage && utageError != null) continue;
      final spec = isUtage ? netUtagePage : _masterList;
      final listedAt = times[spec];
      if (listed == null &&
          (listedAt == null ||
              now().difference(listedAt) >= playStatsListMaxAge)) {
        report(loadingList: true);
        if (await next(netRecordPageInterval) case final stop?) {
          return result(stop);
        }
        source ??= await open();
        try {
          lists[spec] = _listedSongs(await source.fetchList(spec), matcher);
          times[spec] = now();
        } on NetFetchException catch (e) {
          if (!isUtage || e.kind != NetFetchErrorKind.parse) rethrow;
          utageError = e;
        }
        if (isCancelled()) return result(PlayStatsStop.stopped);
        report();
        if (utageError != null && isUtage) continue;
      }
      final songs = synced ?? lists[spec]!;
      if (songs.isEmpty) {
        // 整頁都沒有 idx：頁面改了，不能當成每一首都不在清單裡。
        const error = NetFetchException(
          NetFetchErrorKind.parse,
          page: NetPageKind.records,
        );
        if (!isUtage || synced != null) throw error;
        utageError = error;
        continue;
      }

      Future<void> skip() async {
        await _database(
          () => db.playStatsDao.markSkipped(
            region: region,
            songId: target.songId,
            type: target.type,
            at: now(),
          ),
        );
        report(skipped: 1);
      }

      final song = songs[(target.songId, target.type)];
      if (song == null) {
        // 官方不再列出的歌（舊成績還留著），沒有 idx 就開不了單曲頁。
        await skip();
        continue;
      }
      if (await next(playStatsPageInterval) case final stop?) {
        return result(stop);
      }
      source ??= await open();
      final detail = await _fetchDetail(
        source,
        song,
        songId: target.songId,
        matcher: matcher,
        hasScore: true,
      );
      if (isCancelled()) return result(PlayStatsStop.stopped);
      if (detail == null) {
        await skip();
        if (++unreadable >= playStatsMaxUnreadable) {
          return result(PlayStatsStop.unreadable);
        }
        continue;
      }
      unreadable = 0;
      await _save(db, region, target.songId, detail, now(), onSaved);
      report(done: 1);
    }
    return utageError == null
        ? result(PlayStatsStop.finished)
        : result(PlayStatsStop.error, utageError);
  } on NetFetchException catch (e) {
    return result(PlayStatsStop.error, e);
  } on SyncWriteException catch (e) {
    return result(PlayStatsStop.error, e);
  } catch (e) {
    // 不讓沒料到的錯誤往外丟；log 只印型別。
    debugPrint('[stats] failed: ${e.runtimeType}');
    return result(
      PlayStatsStop.error,
      const NetFetchException(NetFetchErrorKind.unexpected),
    );
  } finally {
    source?.close();
  }
}

/// 官方清單裡找不到要更新的歌。
class PlayStatsNotListedException implements Exception {
  const PlayStatsNotListedException();

  String get message => '官方的成績清單裡找不到這首歌。';

  @override
  String toString() => 'PlayStatsNotListedException()';
}

/// 更新一首歌的進度。
enum PlayStatsRefreshStep {
  /// 抓成績清單，找出這首歌
  list('正在找這首歌…'),

  /// 抓單曲頁
  detail('正在抓遊玩次數…');

  const PlayStatsRefreshStep(this.label);
  final String label;
}

/// 只更新一首歌的一種譜面（單曲頁的「更新」）：宴直接抓宴清單。一般歌曲抓那個類別的清單，找不到就抓全部類別的，
/// 再抓單曲頁，所以是 2～3 個請求。沒玩過的歌也可以更新。
///
/// 失敗丟 [NetFetchException]、[SyncWriteException] 或 [PlayStatsNotListedException]。
/// [isCancelled] 回 true 就不再送請求、也不存，正常返回。
Future<void> refreshPlayStats(
  AppDatabase db, {
  required NetRegion region,
  required String songId,
  required String type,
  required Future<NetMusicDetailSource> Function() open,
  required DateTime Function() now,
  required Future<void> Function(Duration) wait,
  required bool Function() isCancelled,
  void Function(PlayStatsRefreshStep step)? onStep,
  PlayStatsSaved? onSaved,
}) async {
  final (category, matcher) = await _database(
    () async => (
      await db.catalogDao.songCategory(songId),
      await db.recordsDao.buildSongMatcher(),
    ),
  );
  final genre = category == null ? null : netGenreCode(category);
  final lists = type == ChartTypeCode.utage
      ? [netUtagePage]
      : [
          if (genre != null)
            NetRecordPageSpec(
              difficulty: _masterList.difficulty,
              diffParam: _masterList.diffParam,
              label: _masterList.label,
              genre: genre,
            ),
          _masterList,
        ];

  final pace = _Pace(wait);
  final source = await open();
  try {
    onStep?.call(PlayStatsRefreshStep.list);
    NetRecord? song;
    for (final spec in lists) {
      await pace.next(netRecordPageInterval);
      if (isCancelled()) return;
      try {
        final records = await source.fetchList(spec);
        song = _listedSongs(records, matcher)[(songId, type)];
      } on NetFetchException catch (e) {
        // 類別代碼大多沒確認過，用錯了可能是錯誤頁，跟登入失效分不出來。改抓全部類別，
        // 真的失效的話那一頁也會失敗。連不上就不用再試。
        final wrongGenre =
            spec != netUtagePage &&
            spec != _masterList &&
            e.kind != NetFetchErrorKind.network &&
            e.kind != NetFetchErrorKind.certificate;
        if (!wrongGenre) rethrow;
      }
      if (isCancelled()) return;
      if (song != null) break;
    }
    if (song == null) throw const PlayStatsNotListedException();

    onStep?.call(PlayStatsRefreshStep.detail);
    await pace.next(playStatsPageInterval);
    if (isCancelled()) return;
    final detail = await _fetchDetail(
      source,
      song,
      songId: songId,
      matcher: matcher,
      hasScore: false,
    );
    if (isCancelled()) return;
    if (detail == null) {
      await _database(
        () => db.playStatsDao.markSkipped(
          region: region,
          songId: songId,
          type: type,
          at: now(),
        ),
      );
      throw const NetFetchException(
        NetFetchErrorKind.parse,
        page: NetPageKind.musicDetail,
      );
    }
    await _save(db, region, songId, detail, now(), onSaved);
  } finally {
    source.close();
  }
}

/// 每個請求之前等一下，第一個之前不等（除非 [waitFirst]）。
class _Pace {
  _Pace(this._wait, {bool waitFirst = false}) : _needsWait = waitFirst;

  final Future<void> Function(Duration) _wait;
  bool _needsWait;

  Future<void> next(Duration interval) async {
    if (_needsWait) await _wait(interval);
    _needsWait = true;
  }
}

/// 清單上有 `idx` 的譜面，依（song_id, 類型）放。同一首歌列了好幾個難度時留最後一個：
/// 同步照難度順序抓，後面的頁比較新。
Map<(String, String), NetRecord> _listedSongs(
  Iterable<NetRecord> records,
  SongMatcher matcher,
) {
  final songs = <(String, String), NetRecord>{};
  for (final r in records) {
    if (r.idx == null) continue;
    final id = matcher.match(
      rawTitle: r.title,
      rawLevel: r.level,
      type: r.type,
      difficulty: r.difficulty,
      rawCategory: r.category,
    );
    if (id != null) songs[(id, r.type)] = r;
  }
  return songs;
}

/// 抓 [listed] 的單曲頁。讀不懂，或抓到的不是 [songId] 的這種譜面，回 null；其他錯誤往外丟。
///
/// [hasScore] 是 app 裡有這首的成績，頁面上卻一個難度都沒列就是讀錯了。
Future<NetMusicDetail?> _fetchDetail(
  NetMusicDetailSource source,
  NetRecord listed, {
  required String songId,
  required SongMatcher matcher,
  required bool hasScore,
}) async {
  final NetMusicDetail detail;
  try {
    detail = await source.fetchDetail(listed.idx!);
  } on NetFetchException catch (e) {
    if (e.kind == NetFetchErrorKind.parse) return null;
    rethrow;
  }
  final sameSong =
      detail.type == listed.type &&
      // 同名歌（Link）靠類別或封面區分。
      matcher.match(
            rawTitle: detail.title,
            rawLevel: detail.level,
            type: detail.type,
            difficulty: listed.difficulty,
            rawCategory: detail.category,
            imageName: catalogImageName(detail.imageName),
          ) ==
          songId;
  // 清單上有成績的難度，單曲頁一定要有；少了就是頁面結構變了，不能當成沒玩過。
  final complete = listed.played
      ? detail.charts.containsKey(listed.difficulty)
      : !hasScore || detail.charts.isNotEmpty;
  if (sameSong && complete) return detail;
  debugPrint(
    '[stats] detail: ${sameSong ? 'missing difficulty' : 'not the same song'}',
  );
  return null;
}

Future<void> _save(
  AppDatabase db,
  NetRegion region,
  String songId,
  NetMusicDetail detail,
  DateTime fetchedAt,
  PlayStatsSaved? onSaved,
) async {
  await _database(
    () => db.playStatsDao.savePage(
      region: region,
      songId: songId,
      type: detail.type,
      charts: <String, ChartPlayStatsInput>{
        for (final MapEntry(:key, :value) in detail.charts.entries)
          key: (playCount: value.playCount, lastPlayedAt: value.lastPlayedAt),
      },
      fetchedAt: fetchedAt,
    ),
  );
  onSaved?.call(songId, detail.type, {
    for (final MapEntry(:key, :value) in detail.charts.entries)
      key: PlayStats(
        playCount: value.playCount,
        lastPlayedAt: value.lastPlayedAt.toLocal(),
        fetchedAt: fetchedAt,
      ),
  }, fetchedAt);
}

/// 資料庫的例外會帶 SQL 參數（曲名、成績），換成不含內容的 [SyncWriteException]。
Future<T> _database<T>(Future<T> Function() body) async {
  try {
    return await body();
  } catch (e) {
    debugPrint('[stats] database failed: ${e.runtimeType}');
    throw const SyncWriteException(SyncWriteErrorKind.database);
  }
}
