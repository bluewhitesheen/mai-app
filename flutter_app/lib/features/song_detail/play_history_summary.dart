import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/song_detail.dart';
import '../../providers/import_provider.dart';
import '../../providers/net_job_provider.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../providers/play_stats_provider.dart';
import '../../widgets/widgets.dart';

/// 成績卡內的遊玩次數、最後遊玩時間與更新狀態。
class PlayHistorySummary extends ConsumerWidget {
  const PlayHistorySummary({
    super.key,
    required this.region,
    required this.songId,
    required this.detail,
  });

  final NetRegion region;

  /// `songs.id`
  final String songId;
  final ChartDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final chart = detail.chart;
    final type = chart.type.name;
    // 別首歌更新時不用重建。
    final (stats, fetchedAt, loaded) = ref.watch(
      playStatsProvider(region).select((s) {
        final all = s.value;
        return (
          all?.charts[chart.id],
          all?.fetchedAtOf(songId, type),
          !s.isLoading,
        );
      }),
    );
    final lastSynced = detail.plays.firstOrNull?.playedAt;
    final official = stats?.lastPlayedAt.toLocal();
    // 官方在整道結束時才記，比遊玩紀錄晚幾分鐘；查詢之後又玩過就是遊玩紀錄比較晚。
    final playedAfterFetch =
        fetchedAt != null &&
        lastSynced != null &&
        (official == null || lastSynced.difference(official).inMinutes > 0);
    final lastPlayed = playedAfterFetch ? lastSynced : official ?? lastSynced;
    final muted = AppText.small.copyWith(color: colors.textMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        ValueRow(
          label: '遊玩次數',
          value: switch (stats) {
            final s? => '${s.playCount} 次',
            null when !loaded => '…',
            null when fetchedAt == null => '還沒查詢',
            // 有成績或紀錄，官方頁面卻沒列：那次查詢之後才玩的。
            null when playedAfterFetch || detail.record != null => '待更新',
            null => '沒玩過',
          },
        ),
        if (lastPlayed != null)
          ValueRow(label: '最後遊玩', value: dateTimeLabel(lastPlayed)),
        _RefreshSection(region: region, songId: songId, type: type),
        if (fetchedAt != null)
          Text(
            '遊玩次數查詢於 ${dateTimeLabel(fetchedAt.toLocal())}'
            '${playedAfterFetch ? '，之後又玩過' : ''}',
            style: muted,
          ),
        Text(
          '同步到的紀錄 ${detail.plays.length} 筆，官方只提供最近 $netPlaylogLimit 筆。',
          style: muted,
        ),
      ],
    );
  }
}

/// 「更新」和它的進度、錯誤。沒登入時換成登入。
class _RefreshSection extends ConsumerWidget {
  const _RefreshSection({
    required this.region,
    required this.songId,
    required this.type,
  });

  final NetRegion region;
  final String songId;
  final String type;

  Widget _login(BuildContext context, String label) => OutlinedButton.icon(
    onPressed: () => context.push(AppRoutes.syncLoginFor(region)),
    icon: const Icon(Icons.open_in_browser),
    label: Text(label),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(netSessionProvider(region)) == null) {
      return _login(context, '登入後更新遊玩次數');
    }
    final mine = ref.watch(
      playStatsRefreshProvider(region).select(
        (state) => state != null && state.isFor(songId, type) ? state : null,
      ),
    );
    final running = mine?.running ?? false;
    if (mine != null && mine.sessionExpired) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          StatusLine.error(message: mine.error!),
          _login(context, '重新登入'),
        ],
      );
    }
    final busy =
        ref.watch(netJobProvider.select((job) => job != null)) ||
        ref.watch(importWritingProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => ref
                    .read(playStatsRefreshProvider(region).notifier)
                    .refreshSong(songId, type),
          icon: const Icon(Icons.refresh),
          label: Text(mine?.step?.label ?? '更新遊玩次數'),
        ),
        if (busy && !running)
          const StatusLine.warning(message: '正在同步或抓別的資料，完成後才能更新。'),
        if (mine?.error case final message?) StatusLine.error(message: message),
      ],
    );
  }
}
