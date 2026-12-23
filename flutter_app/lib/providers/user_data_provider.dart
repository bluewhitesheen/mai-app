import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/domain_mapping.dart';
import '../data/mock.dart' as mock;
import '../domain/player.dart';
import '../domain/rating.dart';
import '../domain/rating_trend.dart';
import '../domain/sessions.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_region_provider.dart';

/// 首頁、Rating、紀錄、歌曲頁用的玩家資料：最佳成績、遊玩紀錄、rating snapshot。
class UserData {
  UserData({
    required this.isSample,
    required this.player,
    required this.charts,
    required List<BestRecord> bestRecords,
    required this.plays,
    required this.ratingSnapshots,
  }) : bestRecords = List.unmodifiable(bestRecords),
       recordByChartId = Map.unmodifiable({
         for (final r in bestRecords) r.chart.id: r,
       });

  /// 假資料（`mock.dart`）。資料庫裡還沒有任何最佳成績時用這份。
  factory UserData.sample() => UserData(
    isSample: true,
    player: mock.player,
    charts: mock.charts,
    bestRecords: mock.bestRecords,
    plays: mock.plays,
    ratingSnapshots: mock.ratingSnapshots,
  );

  /// true 是假資料：還沒同步過，畫面先用 `mock.dart` 撐著。
  /// 假資料的譜面 id（`c0`…）對不上資料庫的目錄，所以歌曲頁會全部是「未遊玩」。
  final bool isSample;

  /// 玩家卡的資料。資料庫還沒有玩家資料表，目前一律是假資料（T17 第二部分接
  /// 同步抓到的玩家資料）。
  final Player player;

  /// 算「SSS 以上 · MAS」分母用的全部譜面：假資料是 `mock.charts`，
  /// 真資料是目前地區的目錄（[regionChartsProvider]）。
  final List<Chart> charts;

  /// 能算 rating 的最佳成績（未對應的不在這裡）。
  final List<BestRecord> bestRecords;

  /// 譜面 id → 最佳成績。
  final Map<String, BestRecord> recordByChartId;

  /// 遊玩紀錄（順序不拘；畫面用 `splitSessions` 排）。
  final List<Play> plays;

  /// 全部 rating snapshot，舊的在前。
  final List<RatingSnapshot> ratingSnapshots;
}

/// 從資料庫讀玩家資料；**資料庫裡一筆最佳成績都沒有時整份用假資料**
/// （[UserData.sample]），有成績之後全部改讀資料庫（遊玩紀錄、snapshot 是空的
/// 就是空的，不混假資料）。
///
/// 同步寫完資料庫之後要 `ref.invalidate(userDataProvider)`。
final userDataProvider = FutureProvider<UserData>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final region = ref.watch(activeNetRegionProvider);
  if (!await db.recordsDao.hasBestRecords()) return UserData.sample();

  // 成績要 join 目錄才知道定數，等啟動匯入做完（regionChartsProvider 會等）再讀。
  final charts = await ref.watch(regionChartsProvider.future);
  final rows = await db.recordsDao.bestRecordsWithCharts();
  final byKey = {for (final c in charts) c.id: c};
  final plays = await db.recordsDao.recentPlays();
  final snapshots = await db.recordsDao.allSnapshots();
  return UserData(
    isSample: false,
    player: mock.player,
    charts: charts,
    bestRecords: [for (final r in rows) ?bestRecordOf(r, region)],
    plays: List.unmodifiable([for (final p in plays) ?playOf(p, byKey)]),
    ratingSnapshots: List.unmodifiable(snapshots.map(ratingSnapshotOf)),
  );
}, retry: (_, _) => null);
