/// 使用者資料（最佳成績、遊玩紀錄、Rating 快照）的讀寫。
library;

import 'package:drift/drift.dart';

import '../../domain/play_detail.dart';
import '../net/net_regions.dart';
import '../songs/song_matcher.dart';
import '../songs/catalog.dart';
import 'app_database.dart';
import 'catalog_dao.dart';

part 'records_dao.g.dart';

/// 要寫進 best_records 的一筆成績（T14 的 parser + 對應結果）
class BestRecordInput {
  const BestRecordInput({
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.achievement,
    required this.rawTitle,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    this.rawCategory,
    this.rawLevel,
    this.rawImageName,
  });

  /// null 表示未對應
  final String? songId;
  final String type;
  final String difficulty;

  /// 達成率 ×10000
  final int achievement;
  final int? dxScore;
  final int? dxScoreMax;
  final String? fc;
  final String? fs;
  final String rawTitle;
  final String? rawCategory;
  final String? rawLevel;
  final String? rawImageName;
}

/// 要寫進 plays 的一筆遊玩紀錄（T18）
class PlayInput {
  const PlayInput({
    required this.playedAt,
    required this.track,
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.achievement,
    required this.rawTitle,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    this.isNewBest = false,
    this.constantAtPlay,
    this.rawCategory,
    this.rawLevel,
    this.rawImageName,
  });

  final DateTime playedAt;

  /// TRACK 01～04，拿不到時傳 0
  final int track;
  final String? songId;
  final String type;
  final String difficulty;
  final int achievement;
  final String rawTitle;
  final int? dxScore;
  final int? dxScoreMax;
  final String? fc;
  final String? fs;

  /// 這次刷新了最佳達成率（官方頁面的 NEW RECORD）
  final bool isNewBest;
  final double? constantAtPlay;
  final String? rawCategory;
  final String? rawLevel;

  /// 官方封面檔名（不是目錄的 sha256 檔名）
  final String? rawImageName;
}

/// 一筆遊玩：`(unix 秒, track, raw_title, type, difficulty)`，跟 `plays_dedup` 一樣
typedef PlayKey = (int, int, String, String, String);

/// `(song_id, type, difficulty)`
typedef _ChartKey = (String, String, String);

/// `(raw_title, raw_category, type, difficulty)`
typedef _RawKey = (String, String?, String, String, String?);

/// 最佳成績 join 譜面與歌曲。未對應、或目錄裡找不到譜面時 [chart]／[song] 是 null
class BestRecordWithChart {
  const BestRecordWithChart({required this.record, this.chart, this.song});

  final DbBestRecord record;
  final DbChart? chart;
  final DbSong? song;

  /// 依地區取等級、定數、新曲旗標；對不到譜面時是 null
  RegionChart? forRegion(NetRegion region) => chart == null || song == null
      ? null
      : RegionChart(song: song!, chart: chart!, region: region);
}

@DriftAccessor(
  tables: [BestRecords, Plays, PlayDetails, RatingSnapshots, Songs, Charts],
)
class RecordsDao extends DatabaseAccessor<AppDatabase> with _$RecordsDaoMixin {
  RecordsDao(super.attachedDatabase);

  // ------------------------------------------------------------ 最佳成績

  /// 寫入（或更新）[region] 的最佳成績，全部在一個交易裡。別區的不動；
  /// [inputs] 裡沒有的舊成績也不動。
  ///
  /// - 已對應（songId 不是 null）：用 `(song_id, type, difficulty)` 找舊資料，
  ///   有就更新；同一首的「未對應」舊資料（原始曲名、類別、類型、難度都一樣）會刪掉。
  /// - 未對應：用 `(raw_title, raw_category, type, difficulty)` 找未對應的舊資料。宴另比對等級。
  ///
  /// 一次同步有幾千筆，所以先把這一區讀進來比對，再用一個 batch 寫，不逐筆查詢。
  Future<void> upsertBestRecords(
    Iterable<BestRecordInput> inputs, {
    required NetRegion region,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    return transaction(() async {
      final matchedIds = <_ChartKey, int>{};
      final unmatchedIds = <_RawKey, List<int>>{};
      final rows = await (select(
        bestRecords,
      )..where((b) => b.region.equals(region.name))).get();
      for (final b in rows) {
        if (b.songId case final songId?) {
          matchedIds[(songId, b.type, b.difficulty)] = b.id;
        } else {
          final key = (
            b.rawTitle,
            b.rawCategory,
            b.type,
            b.difficulty,
            b.type == ChartTypeCode.utage ? b.rawLevel : null,
          );
          (unmatchedIds[key] ??= []).add(b.id);
        }
      }

      // 用 map 收集：同一批裡同一個鍵出現兩次時，後面的蓋掉前面的。
      final updates = <int, BestRecordsCompanion>{};
      final newMatched = <_ChartKey, BestRecordsCompanion>{};
      final newUnmatched = <_RawKey, BestRecordsCompanion>{};
      final deletes = <int>{};
      for (final r in inputs) {
        final row = _bestCompanion(r, region, at);
        final raw = (
          r.rawTitle,
          r.rawCategory,
          r.type,
          r.difficulty,
          r.type == ChartTypeCode.utage ? r.rawLevel : null,
        );
        if (r.songId case final songId?) {
          final key = (songId, r.type, r.difficulty);
          if (matchedIds[key] case final id?) {
            updates[id] = row;
          } else {
            newMatched[key] = row;
          }
          deletes.addAll(unmatchedIds[raw] ?? const []);
          newUnmatched.remove(raw);
        } else if (unmatchedIds[raw]?.first case final id?) {
          updates[id] = row;
        } else {
          newUnmatched[raw] = row;
        }
      }

      await batch((b) {
        for (final MapEntry(key: id, value: row) in updates.entries) {
          if (deletes.contains(id)) continue;
          b.update(bestRecords, row, where: (t) => t.id.equals(id));
        }
        for (final id in deletes) {
          b.deleteWhere(bestRecords, (t) => t.id.equals(id));
        }
        b.insertAll(bestRecords, [
          ...newMatched.values,
          ...newUnmatched.values,
        ]);
      });
    });
  }

  BestRecordsCompanion _bestCompanion(
    BestRecordInput r,
    NetRegion region,
    DateTime at,
  ) => BestRecordsCompanion(
    region: Value(region.name),
    songId: Value(r.songId),
    type: Value(r.type),
    difficulty: Value(r.difficulty),
    achievement: Value(r.achievement),
    dxScore: Value(r.dxScore),
    dxScoreMax: Value(r.dxScoreMax),
    fc: Value(r.fc),
    fs: Value(r.fs),
    rawTitle: Value(r.rawTitle),
    rawCategory: Value(r.rawCategory),
    rawLevel: Value(r.rawLevel),
    rawImageName: Value(r.rawImageName),
    updatedAt: Value(at),
  );

  /// [region] 的全部最佳成績 join 譜面與歌曲（left join，未對應的也會出現）
  Future<List<BestRecordWithChart>> bestRecordsWithCharts(
    NetRegion region,
  ) async {
    final q =
        select(bestRecords).join([
            leftOuterJoin(
              charts,
              charts.songId.equalsExp(bestRecords.songId) &
                  charts.type.equalsExp(bestRecords.type) &
                  charts.difficulty.equalsExp(bestRecords.difficulty),
            ),
            leftOuterJoin(songs, songs.id.equalsExp(bestRecords.songId)),
          ])
          ..where(bestRecords.region.equals(region.name))
          ..orderBy([OrderingTerm.asc(bestRecords.id)]);
    return [
      for (final r in await q.get())
        BestRecordWithChart(
          record: r.readTable(bestRecords),
          chart: r.readTableOrNull(charts),
          song: r.readTableOrNull(songs),
        ),
    ];
  }

  /// 兩區有成績的歌的封面檔名（目錄的 `imageName`），不重複。
  Future<List<String>> playedImageNames() {
    final query = selectOnly(songs, distinct: true)
      ..addColumns([songs.imageName])
      ..join([
        innerJoin(
          bestRecords,
          bestRecords.songId.equalsExp(songs.id),
          useColumns: false,
        ),
      ]);
    return query.map((row) => row.read(songs.imageName)!).get();
  }

  /// [region] 有沒有任何最佳成績（含未對應的）
  Future<bool> hasBestRecords(NetRegion region) async =>
      (await (select(bestRecords)
            ..where((b) => b.region.equals(region.name))
            ..limit(1))
          .getSingleOrNull()) !=
      null;

  /// [region] 未對應（song_id 是 null）的最佳成績
  Future<List<DbBestRecord>> unmatchedBestRecords(NetRegion region) => (select(
    bestRecords,
  )..where((b) => b.region.equals(region.name) & b.songId.isNull())).get();

  // ------------------------------------------------------------ 遊玩紀錄

  /// 寫入遊玩紀錄，已經有的（`plays_dedup` 鍵相同）略過。回傳實際新增的筆數。
  Future<int> insertPlays(
    Iterable<PlayInput> inputs, {
    required NetRegion region,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    return transaction(() async {
      var inserted = 0;
      for (final p in inputs) {
        final row = await into(plays).insertReturningOrNull(
          PlaysCompanion.insert(
            region: region.name,
            playedAt: p.playedAt,
            track: Value(p.track),
            songId: Value(p.songId),
            type: p.type,
            difficulty: p.difficulty,
            achievement: p.achievement,
            dxScore: Value(p.dxScore),
            dxScoreMax: Value(p.dxScoreMax),
            fc: Value(p.fc),
            fs: Value(p.fs),
            isNewBest: Value(p.isNewBest),
            constantAtPlay: Value(p.constantAtPlay),
            rawTitle: p.rawTitle,
            rawCategory: Value(p.rawCategory),
            rawLevel: Value(p.rawLevel),
            rawImageName: Value(p.rawImageName),
            importedAt: at,
          ),
          onConflict: DoNothing(
            target: [
              plays.region,
              plays.playedAt,
              plays.track,
              plays.rawTitle,
              plays.type,
              plays.difficulty,
            ],
          ),
        );
        if (row != null) inserted++;
      }
      return inserted;
    });
  }

  /// [region] 的遊玩紀錄，新的在前
  Future<List<DbPlay>> recentPlays(NetRegion region, {int? limit}) {
    final q = select(plays)
      ..where((p) => p.region.equals(region.name))
      ..orderBy([
        (p) => OrderingTerm.desc(p.playedAt),
        (p) => OrderingTerm.desc(p.track),
      ]);
    if (limit != null) q.limit(limit);
    return q.get();
  }

  // ------------------------------------------------------------ 單次遊玩的明細

  /// [region] 還沒有明細的遊玩：[PlayKey] → `plays.id`
  Future<Map<PlayKey, int>> playIdsWithoutDetail(NetRegion region) async {
    final q = select(plays).join([
      leftOuterJoin(playDetails, playDetails.playId.equalsExp(plays.id)),
    ])..where(plays.region.equals(region.name) & playDetails.playId.isNull());
    return {
      for (final row in await q.get())
        if (row.readTable(plays) case final p)
          (
            p.playedAt.millisecondsSinceEpoch ~/ 1000,
            p.track,
            p.rawTitle,
            p.type,
            p.difficulty,
          ): p.id,
    };
  }

  Future<void> savePlayDetail(
    int playId,
    PlayDetail detail, {
    required DateTime fetchedAt,
  }) => into(playDetails).insertOnConflictUpdate(
    PlayDetailsCompanion.insert(
      playId: Value(playId),
      tap: Value(_judgementsText(detail.tap)),
      hold: Value(_judgementsText(detail.hold)),
      slide: Value(_judgementsText(detail.slide)),
      touch: Value(_judgementsText(detail.touch)),
      breaks: Value(_judgementsText(detail.breaks)),
      fast: Value(detail.fast),
      late: Value(detail.late),
      maxCombo: Value(detail.maxCombo),
      maxComboTotal: Value(detail.maxComboTotal),
      maxSync: Value(detail.maxSync),
      maxSyncTotal: Value(detail.maxSyncTotal),
      fetchedAt: fetchedAt,
    ),
  );

  /// 沒抓到過是 null
  Future<PlayDetail?> playDetail(int playId) async {
    final row = await (select(
      playDetails,
    )..where((d) => d.playId.equals(playId))).getSingleOrNull();
    return row == null
        ? null
        : PlayDetail(
            tap: _judgementsOf(row.tap),
            hold: _judgementsOf(row.hold),
            slide: _judgementsOf(row.slide),
            touch: _judgementsOf(row.touch),
            breaks: _judgementsOf(row.breaks),
            fast: row.fast,
            late: row.late,
            maxCombo: row.maxCombo,
            maxComboTotal: row.maxComboTotal,
            maxSync: row.maxSync,
            maxSyncTotal: row.maxSyncTotal,
          );
  }

  static String? _judgementsText(NoteJudgements? n) => n == null
      ? null
      : [n.criticalPerfect, n.perfect, n.great, n.good, n.miss].join(',');

  static NoteJudgements? _judgementsOf(String? text) {
    if (text == null) return null;
    final n = [for (final part in text.split(',')) int.parse(part)];
    return NoteJudgements(
      criticalPerfect: n[0],
      perfect: n[1],
      great: n[2],
      good: n[3],
      miss: n[4],
    );
  }

  // ------------------------------------------------------------ Rating 快照

  Future<int> addRatingSnapshot({
    required NetRegion region,
    required DateTime takenAt,
    required int total,
    required int newTotal,
    required int oldTotal,
    int? officialRating,
    String? catalogDataVersion,
  }) => into(ratingSnapshots).insert(
    RatingSnapshotsCompanion.insert(
      region: region.name,
      takenAt: takenAt,
      total: total,
      newTotal: newTotal,
      oldTotal: oldTotal,
      officialRating: Value(officialRating),
      catalogDataVersion: Value(catalogDataVersion),
    ),
  );

  /// [region] 的全部快照，舊的在前
  Future<List<DbRatingSnapshot>> allSnapshots(NetRegion region) =>
      (select(ratingSnapshots)
            ..where((s) => s.region.equals(region.name))
            ..orderBy([
              (s) => OrderingTerm.asc(s.takenAt),
              (s) => OrderingTerm.asc(s.id),
            ]))
          .get();

  /// [region] 最近 [limit] 筆快照，新的在前
  Future<List<DbRatingSnapshot>> latestSnapshots(NetRegion region, int limit) =>
      (select(ratingSnapshots)
            ..where((s) => s.region.equals(region.name))
            ..orderBy([
              (s) => OrderingTerm.desc(s.takenAt),
              (s) => OrderingTerm.desc(s.id),
            ])
            ..limit(limit))
          .get();

  // ------------------------------------------------------------ 重新對應

  /// 用原始曲名重新對應成績的 song_id，回傳 song_id 有變的筆數。
  ///
  /// 對象：未對應的、指到目錄裡不存在的譜面、或指到已移除譜面的成績。
  /// 指到已移除譜面、而且找不到新對應的，維持原狀（舊成績還看得到）。
  /// 同一區的兩筆最佳成績對到同一個譜面時，留達成率高的（一樣就留比較新的）。
  Future<int> rematchRecords() {
    return transaction(() async {
      final matcher = await buildSongMatcher();
      var changed = 0;

      final bestTargets =
          await (select(bestRecords).join([
                leftOuterJoin(
                  charts,
                  charts.songId.equalsExp(bestRecords.songId) &
                      charts.type.equalsExp(bestRecords.type) &
                      charts.difficulty.equalsExp(bestRecords.difficulty),
                ),
              ])..where(
                bestRecords.songId.isNull() |
                    charts.songId.isNull() |
                    charts.removed,
              ))
              .map((r) => r.readTable(bestRecords))
              .get();
      for (final b in bestTargets) {
        final id = matcher.match(
          rawTitle: b.rawTitle,
          rawLevel: b.rawLevel,
          type: b.type,
          difficulty: b.difficulty,
          rawCategory: b.rawCategory,
        );
        if (id == null || id == b.songId) continue;
        final clash =
            await (select(bestRecords)..where(
                  (x) =>
                      x.region.equals(b.region) &
                      x.songId.equals(id) &
                      x.type.equals(b.type) &
                      x.difficulty.equals(b.difficulty),
                ))
                .getSingleOrNull();
        if (clash != null) {
          final keepClash =
              clash.achievement > b.achievement ||
              (clash.achievement == b.achievement &&
                  !clash.updatedAt.isBefore(b.updatedAt));
          if (keepClash) {
            await (delete(bestRecords)..where((x) => x.id.equals(b.id))).go();
            changed++;
            continue;
          }
          await (delete(bestRecords)..where((x) => x.id.equals(clash.id))).go();
        }
        await (update(bestRecords)..where((x) => x.id.equals(b.id))).write(
          BestRecordsCompanion(songId: Value(id)),
        );
        changed++;
      }

      final playTargets =
          await (select(plays).join([
                leftOuterJoin(
                  charts,
                  charts.songId.equalsExp(plays.songId) &
                      charts.type.equalsExp(plays.type) &
                      charts.difficulty.equalsExp(plays.difficulty),
                ),
              ])..where(
                plays.songId.isNull() | charts.songId.isNull() | charts.removed,
              ))
              .map((r) => r.readTable(plays))
              .get();
      for (final p in playTargets) {
        final id = matcher.match(
          rawTitle: p.rawTitle,
          rawLevel: p.rawLevel,
          type: p.type,
          difficulty: p.difficulty,
          rawCategory: p.rawCategory,
          imageName: catalogImageName(p.rawImageName),
        );
        if (id == null || id == p.songId) continue;
        await (update(plays)..where((x) => x.id.equals(p.id))).write(
          PlaysCompanion(songId: Value(id)),
        );
        changed++;
      }
      return changed;
    });
  }

  /// 用目前目錄建立 [SongMatcher]（重新對應成績、同步頁對曲名用）
  Future<SongMatcher> buildSongMatcher() async {
    final songRows = await select(songs).get();
    final levels = <String, Set<String>>{};
    final keys = <String, Set<(String, String)>>{};
    final chartRows = await select(charts).get();
    for (final c in chartRows) {
      if (c.type == ChartTypeCode.utage) {
        levels[c.songId] = {c.levelJp, c.levelIntl};
      }
      (keys[c.songId] ??= {}).add((c.type, c.difficulty));
    }
    return SongMatcher([
      for (final s in songRows)
        MatchableSong(
          id: s.id,
          title: s.title,
          category: s.category,
          imageName: s.imageName,
          removed: s.removed,
          levels: levels[s.id] ?? const {},
          charts: keys[s.id] ?? const {},
        ),
    ]);
  }
}
