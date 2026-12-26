/// 把一次同步的結果寫進資料庫。
///
/// 只吃**解析完**的資料，不管資料怎麼來的：A 路線（app 內登入＋dio 抓取）
/// 和之後 B 路線的匯入檔（T14c）都呼叫這裡。寫完由呼叫端 invalidate
/// `regionUserDataProvider`。
library;

import '../../domain/rating.dart';
import '../db/app_database.dart';
import '../db/domain_mapping.dart';
import '../db/records_dao.dart';
import '../net/net_player_parser.dart';
import '../net/net_playlog_parser.dart';
import '../net/net_record_parser.dart';
import '../net/net_records_fetcher.dart';
import '../net/net_regions.dart';
import '../songs/song_matcher.dart';

enum SyncWriteErrorKind {
  /// 不是五個難度都有。
  incomplete,

  /// 資料庫裡沒有歌曲資料，沒辦法對曲名、算 Rating。
  noCatalog,

  /// 寫到一半被取消（清除登入、換帳號），已經復原。
  cancelled,

  /// 資料庫錯誤，已經復原。
  database,
}

/// 沒有寫入；資料庫維持原狀。
class SyncWriteException implements Exception {
  const SyncWriteException(this.kind);

  final SyncWriteErrorKind kind;

  /// 畫面上顯示的訊息。
  String get message => switch (kind) {
    SyncWriteErrorKind.incomplete => '成績沒有抓完整，請再試一次。',
    SyncWriteErrorKind.noCatalog => 'app 裡沒有歌曲資料，沒辦法儲存。請重新開啟 app 再試一次。',
    SyncWriteErrorKind.cancelled => '同步已取消。',
    SyncWriteErrorKind.database => '寫入資料庫失敗，請再試一次。',
  };

  @override
  String toString() => 'SyncWriteException(${kind.name})';
}

/// 寫入成功的結果。
class SyncWriteResult {
  const SyncWriteResult({
    required this.syncedAt,
    required this.savedCount,
    required this.unmatched,
    required this.b50,
  });

  /// 這次同步（抓取）的時間。
  final DateTime syncedAt;

  /// 寫入（新增或更新）的成績筆數，含對不到歌曲資料的。
  final int savedCount;

  /// 對不到歌曲資料的譜面，含沒玩過的。有成績的照樣存（未對應），
  /// 只是不算進 Rating。
  final List<NetRecord> unmatched;

  /// 寫入後用這一區全部成績算的 B50。
  final B50 b50;

  /// [unmatched] 裡有成績的筆數。
  int get unmatchedSavedCount => unmatched.where((r) => r.played).length;
}

/// 寫入一次完整的成績（一般五個難度必填，宴選填）和一筆 Rating 快照，全部在一個交易裡：
/// 任何一步失敗就整個復原，丟 [SyncWriteException]。跟原本不同的成績會記下來，之後
/// 重抓那首的遊玩次數（`PlayStatsDao.markChangedScores`）。
///
/// 呼叫前歌曲資料要已經匯入。[officialRating] 是同一次同步抓到的官方 Rating，
/// 沒抓就給 null。[isCancelled] 在交易開始和提交前各檢查一次。
Future<SyncWriteResult> writeSyncedRecords(
  AppDatabase db, {
  required NetRegion region,
  required List<NetRecordPageResult> pages,
  required DateTime syncedAt,
  int? officialRating,
  bool Function()? isCancelled,
}) async {
  final difficulties = {for (final p in pages) p.spec.difficulty};
  if (pages.length != difficulties.length ||
      !netAllRecordPages
          .map((p) => p.difficulty)
          .toSet()
          .containsAll(difficulties) ||
      !netRecordPages.every((s) => difficulties.contains(s.difficulty))) {
    throw const SyncWriteException(SyncWriteErrorKind.incomplete);
  }
  void checkCancelled() {
    if (isCancelled?.call() ?? false) {
      throw const SyncWriteException(SyncWriteErrorKind.cancelled);
    }
  }

  return _guard(
    () => db.transaction(() async {
      checkCancelled();
      final meta = await db.catalogDao.currentMeta();
      if (meta == null) {
        throw const SyncWriteException(SyncWriteErrorKind.noCatalog);
      }

      final matcher = await db.recordsDao.buildSongMatcher();
      final inputs = <BestRecordInput>[];
      for (final r in pages.expand((p) => p.records)) {
        final achievement = r.achievement;
        if (achievement == null) continue;
        inputs.add(
          BestRecordInput(
            songId: matcher.match(
              rawTitle: r.title,
              rawLevel: r.level,
              type: r.type,
              difficulty: r.difficulty,
              rawCategory: r.category,
            ),
            type: r.type,
            difficulty: r.difficulty,
            achievement: achievement,
            dxScore: r.dxScore,
            dxScoreMax: r.dxScoreMax,
            fc: r.fc,
            fs: r.fs,
            rawTitle: r.title,
            rawCategory: r.category,
            rawLevel: r.level,
          ),
        );
      }
      // 要在成績蓋過去之前比；這次來不及抓遊玩次數的，下次還記得。
      await db.playStatsDao.markChangedScores(inputs, region: region);
      await db.recordsDao.upsertBestRecords(
        inputs,
        region: region,
        now: syncedAt,
      );

      final rows = await db.recordsDao.bestRecordsWithCharts(region);
      final b50 = computeB50([for (final r in rows) ?bestRecordOf(r, region)]);
      await db.recordsDao.addRatingSnapshot(
        region: region,
        takenAt: syncedAt,
        total: b50.total,
        newTotal: b50.newTotal,
        oldTotal: b50.oldTotal,
        officialRating: officialRating,
        catalogDataVersion: meta.dataVersion,
      );
      checkCancelled();
      return SyncWriteResult(
        syncedAt: syncedAt,
        savedCount: inputs.length,
        unmatched: List.unmodifiable(unmatchedNetRecords(pages, matcher)),
        b50: b50,
      );
    }),
  );
}

/// 最近遊玩紀錄頁的內容，用來判斷上次完整同步後有沒有再玩；沒有任何遊玩是 null
/// （沒辦法判斷）。
///
/// 開頭是版本：改了成績的解析或曲名比對規則就加 1，讓大家下次同步重抓全部成績。
String? playlogFingerprint(List<NetPlay> plays) => plays.isEmpty
    ? null
    : [
        'v1',
        for (final p in plays)
          '${p.playedAt.millisecondsSinceEpoch ~/ 1000}'
              '/${p.track}/${p.achievement}',
      ].join(',');

/// 寫入遊玩紀錄成功的結果。
class SyncPlaysResult {
  const SyncPlaysResult({
    required this.total,
    required this.inserted,
    required this.unmatchedCount,
  });

  /// 頁面上有幾筆。
  final int total;

  /// 其中幾筆是新的（之前沒存過）。
  final int inserted;

  /// [total] 裡對不到歌曲資料的筆數。照樣存，換歌曲資料後會再對一次。
  final int unmatchedCount;
}

/// 寫入最近遊玩紀錄頁上的 [plays]，全部在一個交易裡，失敗就整個復原，丟
/// [SyncWriteException]。已經存過的略過（鍵見 `Plays`），所以可以一直重複同步。
///
/// 呼叫前歌曲資料要已經匯入。[isCancelled] 在交易開始和提交前各檢查一次。
Future<SyncPlaysResult> writeSyncedPlays(
  AppDatabase db, {
  required NetRegion region,
  required List<NetPlay> plays,
  required DateTime syncedAt,
  bool Function()? isCancelled,
}) {
  void checkCancelled() {
    if (isCancelled?.call() ?? false) {
      throw const SyncWriteException(SyncWriteErrorKind.cancelled);
    }
  }

  return _guard(
    () => db.transaction(() async {
      checkCancelled();
      if (await db.catalogDao.currentMeta() == null) {
        throw const SyncWriteException(SyncWriteErrorKind.noCatalog);
      }
      final matcher = await db.recordsDao.buildSongMatcher();
      final inputs = [
        for (final p in plays)
          PlayInput(
            playedAt: p.playedAt,
            track: p.track,
            songId: matcher.match(
              rawTitle: p.title,
              rawLevel: p.level,
              type: p.type,
              difficulty: p.difficulty,
              // 這一頁沒有類別，同名歌比封面，宴再比等級。
              imageName: catalogImageName(p.imageName),
            ),
            type: p.type,
            difficulty: p.difficulty,
            achievement: p.achievement,
            dxScore: p.dxScore,
            dxScoreMax: p.dxScoreMax,
            fc: p.fc,
            fs: p.fs,
            isNewBest: p.isNewBest,
            rawTitle: p.title,
            rawLevel: p.level,
            rawImageName: p.imageName,
          ),
      ];
      final inserted = await db.recordsDao.insertPlays(
        inputs,
        region: region,
        now: syncedAt,
      );
      checkCancelled();

      return SyncPlaysResult(
        total: inputs.length,
        inserted: inserted,
        unmatchedCount: inputs.where((p) => p.songId == null).length,
      );
    }),
  );
}

/// 寫入玩家卡要用的玩家資料。失敗丟 [SyncWriteException]。
Future<void> writeSyncedPlayer(
  AppDatabase db, {
  required NetRegion region,
  required NetPlayer player,
  required DateTime fetchedAt,
}) => _guard(
  () => db.userDao.savePlayerProfile(
    region: region,
    name: player.name,
    title: player.title,
    officialRating: player.rating,
    fetchedAt: fetchedAt,
  ),
);

/// 資料庫的例外會帶 SQL 參數（曲名、成績、玩家名稱），所以換成不含內容的
/// [SyncWriteException] 再往外丟。
Future<T> _guard<T>(Future<T> Function() write) async {
  try {
    return await write();
  } on SyncWriteException {
    rethrow;
  } catch (_) {
    throw const SyncWriteException(SyncWriteErrorKind.database);
  }
}
