/// 遊玩次數（`chart_play_stats`）和單曲頁抓取狀態（`music_detail_pages`）的讀寫。
library;

import 'package:drift/drift.dart';

import '../net/net_regions.dart';
import 'app_database.dart';
import 'records_dao.dart';

part 'play_stats_dao.g.dart';

/// 單曲頁上一個難度的遊玩次數和最後遊玩時間。
typedef ChartPlayStatsInput = ({int playCount, DateTime lastPlayedAt});

/// 一個譜面最近一次遊玩紀錄的時間。
typedef LatestPlay = ({
  String songId,
  String type,
  String difficulty,
  DateTime playedAt,
});

/// 比對成績有沒有變用：`(達成率, DX Score, FC, FS)`
typedef _Score = (int, int?, String?, String?);

@DriftAccessor(tables: [ChartPlayStats, MusicDetailPages, BestRecords, Plays])
class PlayStatsDao extends DatabaseAccessor<AppDatabase>
    with _$PlayStatsDaoMixin {
  PlayStatsDao(super.attachedDatabase);

  /// [region] 全部譜面的遊玩次數
  Future<List<DbChartPlayStats>> stats(NetRegion region) => (select(
    chartPlayStats,
  )..where((s) => s.region.equals(region.name))).get();

  /// [region] 全部單曲頁的抓取狀態
  Future<List<DbMusicDetailPage>> pages(NetRegion region) => (select(
    musicDetailPages,
  )..where((p) => p.region.equals(region.name))).get();

  /// [region] 每個譜面最近一次的遊玩時間（對不到歌曲資料的不算）
  Future<List<LatestPlay>> latestPlays(NetRegion region) {
    final latest = plays.playedAt.max();
    final q = selectOnly(plays)
      ..addColumns([plays.songId, plays.type, plays.difficulty, latest])
      ..where(plays.region.equals(region.name) & plays.songId.isNotNull())
      ..groupBy([plays.songId, plays.type, plays.difficulty]);
    return q
        .map(
          (r) => (
            songId: r.read(plays.songId)!,
            type: r.read(plays.type)!,
            difficulty: r.read(plays.difficulty)!,
            playedAt: r.read(latest)!,
          ),
        )
        .get();
  }

  /// 存一頁：[charts] 是難度 → 遊玩次數，頁面上沒列的難度不要放。這首歌這種譜面原本的
  /// 整個換掉，「成績變過」和跳過的紀錄也清掉。
  Future<void> savePage({
    required NetRegion region,
    required String songId,
    required String type,
    required Map<String, ChartPlayStatsInput> charts,
    required DateTime fetchedAt,
  }) => transaction(() async {
    await (delete(chartPlayStats)..where(
          (s) =>
              s.region.equals(region.name) &
              s.songId.equals(songId) &
              s.type.equals(type),
        ))
        .go();
    await batch(
      (b) => b.insertAll(chartPlayStats, [
        for (final MapEntry(key: difficulty, value: s) in charts.entries)
          ChartPlayStatsCompanion.insert(
            region: region.name,
            songId: songId,
            type: type,
            difficulty: difficulty,
            playCount: s.playCount,
            lastPlayedAt: s.lastPlayedAt,
            fetchedAt: fetchedAt,
          ),
      ]),
    );
    await into(musicDetailPages).insertOnConflictUpdate(
      MusicDetailPagesCompanion.insert(
        region: region.name,
        songId: songId,
        type: type,
        fetchedAt: Value(fetchedAt),
        scoreChanged: const Value(false),
        skippedAt: const Value(null),
      ),
    );
  });

  /// 記下這一頁這次跳過了。已經存著的遊玩次數不動。
  Future<void> markSkipped({
    required NetRegion region,
    required String songId,
    required String type,
    required DateTime at,
  }) => into(musicDetailPages).insertOnConflictUpdate(
    // 沒給的欄位不會被蓋掉。
    MusicDetailPagesCompanion.insert(
      region: region.name,
      songId: songId,
      type: type,
      skippedAt: Value(at),
    ),
  );

  /// 把 [inputs] 裡跟資料庫現有的成績不同的（達成率、DX Score、FC、FS 任一個），記成
  /// 「成績變過」。要在成績寫進去**之前**、同一個交易裡呼叫。
  ///
  /// 官方只留最近 50 筆遊玩紀錄，漏掉的靠這個補。只記抓過單曲頁的：沒抓過的本來就要抓。
  Future<void> markChangedScores(
    Iterable<BestRecordInput> inputs, {
    required NetRegion region,
  }) async {
    final fetched = {
      for (final p in await pages(region))
        if (p.fetchedAt != null && !p.scoreChanged) (p.songId, p.type),
    };
    if (fetched.isEmpty) return;
    final rows = await (select(
      bestRecords,
    )..where((b) => b.region.equals(region.name) & b.songId.isNotNull())).get();
    final before = <(String, String, String), _Score>{
      for (final b in rows)
        (b.songId!, b.type, b.difficulty): (
          b.achievement,
          b.dxScore,
          b.fc,
          b.fs,
        ),
    };
    final changed = <(String, String)>{
      for (final r in inputs)
        if (r.songId case final songId?
            when fetched.contains((songId, r.type)) &&
                before[(songId, r.type, r.difficulty)] !=
                    (r.achievement, r.dxScore, r.fc, r.fs))
          (songId, r.type),
    };
    await batch((b) {
      for (final (songId, type) in changed) {
        b.update(
          musicDetailPages,
          const MusicDetailPagesCompanion(scoreChanged: Value(true)),
          where: (p) =>
              p.region.equals(region.name) &
              p.songId.equals(songId) &
              p.type.equals(type),
        );
      }
    });
  }
}
