import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/player_images.dart';
import '../../domain/completion.dart';
import '../../domain/heatmap.dart';
import '../../domain/play_settings.dart';
import '../../domain/rating.dart';
import '../../domain/sessions.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_sync_provider.dart';
import '../../providers/play_settings_provider.dart';
import '../../providers/player_images_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'heatmap_card.dart';
import 'latest_session_card.dart';
import 'player_card.dart';

/// 首頁分頁（原型 `app/src/app/(tabs)/index.tsx`）：每區一張玩家卡（[RegionPager]，
/// 可以左右滑），下面是正在看的那一區的每日遊玩熱力圖和最近一次遊玩。資料從
/// [regionUserDataProvider] 讀；沒同步過成績的那一區顯示 [SyncPrompt]，引導去同步。
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.now});

  /// 「今天」的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void openSync() => context.push(AppRoutes.sync);
    void openHistory() => context.go(AppRoutes.history);
    final trailing = _SyncIconButton(onPressed: openSync);

    final region = ref.watch(viewedRegionProvider);
    final settings = ref.watch(playSettingsProvider).value;
    if (region == null || settings == null) {
      return AppScreen(
        title: 'mai-app',
        trailing: trailing,
        children: const [LoadingHint(loading: true, text: '載入中…')],
      );
    }

    final async = ref.watch(regionUserDataProvider(region));
    final d = async.value;
    // 同步途中回到首頁：標明正在同步哪一區，跟正在看哪一區無關。
    final syncing = NetRegion.values
        .where((r) => ref.watch(netSyncProvider(r)))
        .firstOrNull;
    final now = this.now ?? DateTime.now();
    return AppScreen(
      title: 'mai-app',
      trailing: trailing,
      children: [
        _PlayerCards(
          region: region,
          loading: async.isLoading,
          now: now,
          onSync: openSync,
        ),
        if (syncing != null)
          Text(
            '正在同步${syncing.label}…',
            key: const Key('home-syncing'),
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(
              color: MaiColors.of(context).textSecondary,
            ),
          ),
        if (d != null) ..._activity(d, now, settings, openSync, openHistory),
      ],
    );
  }

  /// 玩家卡下面，[d] 那一區的內容。
  List<Widget> _activity(
    UserData d,
    DateTime now,
    PlaySettings settings,
    VoidCallback onSync,
    VoidCallback onOpenHistory,
  ) {
    final sessions = splitSessions(d.plays, gapMinutes: settings.gapMinutes);
    final heatmap = buildHeatmap(
      d.plays,
      today: now,
      startHour: settings.startHour,
    );
    return [
      // 只有玩家資料、沒有成績：卡片上是官方 Rating，這裡再引導去同步。
      if (d.player != null && !d.hasRecords) _syncPrompt(d.region, onSync),
      HeatmapCard(
        heatmap: heatmap,
        todayCount: heatmap.todayCount,
        totalCount: d.plays.length,
        onOpenHistory: onOpenHistory,
      ),
      if (sessions.isNotEmpty)
        LatestSessionCard(
          session: sessions.first,
          startHour: settings.startHour,
          now: now,
          onTap: onOpenHistory,
        ),
    ];
  }
}

SyncPrompt _syncPrompt(NetRegion region, VoidCallback onSync) => SyncPrompt(
  regionLabel: region.label,
  message: '登入 maimai DX NET 抓取成績後，這裡會顯示 Rating 和完成度。',
  onSync: onSync,
);

/// 兩區的玩家卡。正在看的那一區先讀，讀完才讀另一區，啟動時才不會被拖慢。
class _PlayerCards extends ConsumerStatefulWidget {
  const _PlayerCards({
    required this.region,
    required this.loading,
    required this.now,
    required this.onSync,
  });

  final NetRegion region;

  /// [region] 的資料還在讀。
  final bool loading;
  final DateTime now;
  final VoidCallback onSync;

  @override
  ConsumerState<_PlayerCards> createState() => _PlayerCardsState();
}

class _PlayerCardsState extends ConsumerState<_PlayerCards> {
  /// 可以讀另一區了；之後就一直是 true。
  bool _loadAll = false;

  @override
  Widget build(BuildContext context) {
    _loadAll = _loadAll || !widget.loading;
    return RegionPager(
      region: widget.region,
      onChanged: ref.read(netRegionProvider.notifier).select,
      cardBuilder: (context, region) => _RegionCard(
        region: region,
        load: _loadAll || region == widget.region,
        now: widget.now,
        onSync: widget.onSync,
      ),
    );
  }
}

/// 一區的卡片：有資料是 [PlayerCard]，沒同步過是 [SyncPrompt]。
class _RegionCard extends ConsumerStatefulWidget {
  const _RegionCard({
    required this.region,
    required this.load,
    required this.now,
    required this.onSync,
  });

  final NetRegion region;

  /// false 就先不讀資料，顯示載入中。
  final bool load;
  final DateTime now;
  final VoidCallback onSync;

  @override
  ConsumerState<_RegionCard> createState() => _RegionCardState();
}

class _RegionCardState extends ConsumerState<_RegionCard> {
  /// 上次計算用的資料（換了才重算，滑動切換時不重算）。
  UserData? _data;
  PlayerStats? _stats;

  PlayerStats? _statsOf(UserData d) {
    if (identical(d, _data)) return _stats;
    _data = d;
    return _stats = d.hasRecords
        ? PlayerStats(
            b50: computeB50(d.bestRecords),
            ap: apCompletion(d.bestRecords),
            sss: sssCompletion(d.charts, d.bestRecords),
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final region = widget.region;
    final async = widget.load
        ? ref.watch(regionUserDataProvider(region))
        : const AsyncLoading<UserData>();
    final d = async.value;
    if (d == null) {
      final failed = async.hasError;
      return AppCard(
        children: [
          LoadingHint(
            loading: !failed,
            text: failed
                ? '讀取${region.label}的資料失敗，請重新開啟 app 再試一次'
                : '載入${region.label}的資料…',
          ),
        ],
      );
    }
    if (d.player == null && !d.hasRecords) {
      return _syncPrompt(region, widget.onSync);
    }
    return PlayerCard(
      region: region,
      player: d.player,
      stats: _statsOf(d),
      images:
          ref.watch(playerImagesProvider(region)).value ?? PlayerImages.none,
      lastSync: d.lastSync,
      now: widget.now,
      onSync: widget.onSync,
    );
  }
}

/// 標題列右邊的圓形同步按鈕。
class _SyncIconButton extends StatelessWidget {
  const _SyncIconButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: '同步成績',
      icon: const Icon(Icons.sync, size: 20),
      style: IconButton.styleFrom(
        foregroundColor: colors.text,
        backgroundColor: colors.surfaceAlt,
        side: BorderSide(color: colors.border),
        fixedSize: const Size.square(44),
        minimumSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
