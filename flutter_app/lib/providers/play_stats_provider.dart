import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/domain_mapping.dart';
import '../data/net/net_regions.dart';
import '../data/songs/catalog.dart';
import '../domain/play_stats.dart';
import 'database_provider.dart';

/// 某一區查到的遊玩次數（不可變，更新時換一個新的）。
class RegionPlayStats {
  const RegionPlayStats({required this.charts, required this.fetchedAt});

  /// [chartKey]（也就是 domain 的 `Chart.id`）→ 遊玩次數
  final Map<String, PlayStats> charts;

  /// `(song_id, 類型)` → 上次查詢成功的時間
  final Map<(String, String), DateTime> fetchedAt;

  /// 一個譜面的遊玩次數。null 是沒玩過或還沒查詢，用 [fetchedAtOf] 區分。
  PlayStats? of(String songId, String type, String difficulty) =>
      charts[chartKey(songId, type, difficulty)];

  /// 這首歌的這種譜面（`dx`／`std`）上次查詢成功的時間；null 是「還沒查詢」。
  DateTime? fetchedAtOf(String songId, String type) =>
      fetchedAt[(songId, type)];
}

/// 某一區的遊玩次數，單曲頁用。
///
/// 跟 `regionUserDataProvider` 分開：抓遊玩次數時不到 1 秒就存一頁，不能每頁都重讀全部成績。
/// 第一次讀整區，之後存好一頁就用 [PlayStatsNotifier.pageSaved] 直接換掉那一首，不重讀
/// 資料庫。只看一個譜面時用 `select`，別首更新才不會重建畫面。
final playStatsProvider =
    AsyncNotifierProvider.family<PlayStatsNotifier, RegionPlayStats, NetRegion>(
      PlayStatsNotifier.new,
      retry: (_, _) => null,
    );

class PlayStatsNotifier extends AsyncNotifier<RegionPlayStats> {
  PlayStatsNotifier(this.region);

  final NetRegion region;

  @override
  Future<RegionPlayStats> build() async {
    final dao = ref.watch(appDatabaseProvider).playStatsDao;
    final stats = await dao.stats(region);
    final pages = await dao.pages(region);
    return RegionPlayStats(
      charts: {
        for (final s in stats)
          chartKey(s.songId, s.type, s.difficulty): PlayStats(
            playCount: s.playCount,
            lastPlayedAt: s.lastPlayedAt,
            fetchedAt: s.fetchedAt,
          ),
      },
      fetchedAt: {for (final p in pages) (p.songId, p.type): ?p.fetchedAt},
    );
  }

  /// 剛存進資料庫的一頁：[charts] 是難度 → 遊玩次數。
  void pageSaved(
    String songId,
    String type,
    Map<String, PlayStats> charts,
    DateTime fetchedAt,
  ) {
    final current = state;
    if (current is! AsyncData<RegionPlayStats>) {
      // 正在讀，可能讀到存之前的，重讀一次。
      ref.invalidateSelf();
      return;
    }
    final value = current.value;
    state = AsyncData(
      RegionPlayStats(
        charts: {...value.charts}
          ..removeWhere(
            (key, _) => const [
              ...DifficultyCode.all,
              DifficultyCode.utage,
            ].any((d) => key == chartKey(songId, type, d)),
          )
          ..addAll({
            for (final MapEntry(key: d, value: s) in charts.entries)
              chartKey(songId, type, d): s,
          }),
        fetchedAt: {...value.fetchedAt, (songId, type): fetchedAt},
      ),
    );
  }
}
