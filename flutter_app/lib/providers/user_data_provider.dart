import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/domain_mapping.dart';
import '../data/net/net_regions.dart';
import '../domain/player.dart';
import '../domain/rating.dart';
import '../domain/rating_snapshot.dart';
import '../domain/play.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_region_provider.dart';

/// 首頁、Rating、紀錄、歌曲頁用的使用者資料：某一區的玩家資料、最佳成績、
/// 遊玩紀錄、rating snapshot。
class UserData {
  UserData({
    required this.region,
    required this.hasRecords,
    required this.player,
    required this.charts,
    required List<BestRecord> bestRecords,
    required this.plays,
    required this.ratingSnapshots,
  }) : bestRecords = List.unmodifiable(bestRecords),
       recordByChartId = Map.unmodifiable({
         for (final r in bestRecords) r.chart.id: r,
       });

  /// 這份資料是哪一區的帳號。
  final NetRegion region;

  /// 這一區有沒有同步過的成績（含對不到歌曲資料的）。false 時畫面顯示
  /// 空狀態，引導去同步。
  final bool hasRecords;

  /// 玩家卡的資料；這一區還沒抓過玩家資料是 null。
  final Player? player;

  /// 算「SSS 以上 · MAS」分母用的全部譜面：這一區的目錄（[regionChartsProvider]）。
  final List<Chart> charts;

  /// 能算 rating 的最佳成績（未對應的不在這裡）。
  final List<BestRecord> bestRecords;

  /// 譜面 id → 最佳成績。
  final Map<String, BestRecord> recordByChartId;

  /// 遊玩紀錄（順序不拘；紀錄頁會依遊玩時間排序）。
  final List<Play> plays;

  /// 全部 rating snapshot，舊的在前。
  final List<RatingSnapshot> ratingSnapshots;

  /// 上次同步成績的時間（每次同步成績都會存一筆 snapshot）；沒同步過是 null。
  DateTime? get lastSync =>
      ratingSnapshots.isEmpty ? null : ratingSnapshots.last.takenAt;
}

/// 從資料庫讀某一區的使用者資料。沒同步過就是空的（[UserData.hasRecords] 是
/// false）。
///
/// 寫進資料庫之後，要 invalidate 寫入的那一區（不一定是正在看的那一區）。
final regionUserDataProvider = FutureProvider.family<UserData, NetRegion>((
  ref,
  region,
) async {
  final db = ref.watch(appDatabaseProvider);
  // 成績要 join 目錄才知道定數，等啟動匯入做完（regionChartsProvider 會等）再讀。
  final charts = await ref.watch(regionChartsProvider(region).future);
  final byKey = {for (final c in charts) c.id: c};
  final profile = await db.userDao.playerProfile(region);
  final rows = await db.recordsDao.bestRecordsWithCharts(region);
  final plays = await db.recordsDao.recentPlays(region);
  final missingSongIds = {
    for (final p in plays)
      if (p.songId != null &&
          !byKey.containsKey(chartKey(p.songId!, p.type, p.difficulty)))
        p.songId!,
  };
  final songs = {
    if (missingSongIds.isNotEmpty)
      for (final song in await db.catalogDao.songsByIds(missingSongIds))
        song.id: song,
  };
  final snapshots = await db.recordsDao.allSnapshots(region);
  return UserData(
    region: region,
    hasRecords: rows.isNotEmpty,
    player: profile == null ? null : playerOf(profile),
    charts: charts,
    bestRecords: [for (final r in rows) ?bestRecordOf(r, region)],
    plays: List.unmodifiable([
      for (final p in plays) playOf(p, byKey, song: songs[p.songId]),
    ]),
    ratingSnapshots: List.unmodifiable(snapshots.map(ratingSnapshotOf)),
  );
}, retry: (_, _) => null);

/// 正在看的那一區（[viewedRegionProvider]）的使用者資料。
///
/// 不是 `FutureProvider`：那樣換區時 `value` 會先留著前一區的資料。這裡換區就馬上
/// 換成那一區的狀態，沒讀過就是載入中，不會拿到另一區的。
final userDataProvider = Provider<AsyncValue<UserData>>((ref) {
  final region = ref.watch(viewedRegionProvider);
  return region == null
      ? const AsyncLoading()
      : ref.watch(regionUserDataProvider(region));
});
