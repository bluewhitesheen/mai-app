import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/sync/play_stats_sync.dart';
import '../../domain/play_stats.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../widgets/widgets.dart';

/// 正在抓遊玩次數：進度條、第幾首／共幾首、「停止」。同步頁和補抓遊玩次數頁共用。
class PlayStatsProgressView extends ConsumerWidget {
  const PlayStatsProgressView({
    super.key,
    required this.region,
    required this.state,
  });

  final NetRegion region;
  final NetPlayStatsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final style = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textSecondary);
    final p = state.progress;
    final counted = p != null && p.total > 0;
    final finished = counted ? p.done + p.skipped : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        LinearProgressIndicator(value: counted ? finished / p.total : null),
        Text(
          key: const Key('play-stats-progress'),
          !counted
              ? '正在找還沒抓遊玩次數的歌…'
              : p.loadingList
              ? '正在抓成績清單（遊玩次數 $finished／${p.total} 首）'
              : '遊玩次數：已抓 $finished／${p.total} 首',
          style: style,
        ),
        Text(
          state.duringSync
              ? '最多抓 ${playStatsSyncLimit.inMinutes} 分鐘，沒抓完的下次同步接著抓。'
              : '預估還要${playStatsTimeLabel(p?.remaining ?? 0)}。',
          style: style,
        ),
        OutlinedButton.icon(
          onPressed: state.stopping
              ? null
              : ref.read(netPlayStatsProvider(region).notifier).stop,
          icon: const Icon(Icons.stop),
          label: Text(state.stopping ? '停止中…' : '停止'),
        ),
      ],
    );
  }
}

/// 抓遊玩次數的結果：抓了幾首、還剩幾首、為什麼停。
class PlayStatsResultView extends StatelessWidget {
  const PlayStatsResultView({
    super.key,
    required this.result,
    required this.duringSync,
  });

  final PlayStatsRunResult result;
  final bool duringSync;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textSecondary);
    final p = result.progress;
    final next = duringSync ? '下次同步接著抓' : '下次從剩下的接著抓';
    return Column(
      key: const Key('play-stats-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (result.errorMessage case final message?) ...[
          StatusLine.error(
            key: const Key('play-stats-error'),
            message: '遊玩次數：$message',
          ),
          if (duringSync) Text('成績已經存好了，不受影響。', style: style),
        ],
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Text(
                p.total == 0 && result.stop == PlayStatsStop.finished
                    ? '遊玩次數都是最新的'
                    : '遊玩次數：抓了 ${p.done} 首',
                style: style.copyWith(color: colors.positive),
              ),
              if (p.skipped > 0)
                Text(
                  '跳過 ${p.skipped} 首（讀不懂，或官方清單裡沒有），'
                  '${playStatsSkipFor.inDays} 天後再試。',
                  style: style,
                ),
              if (p.remaining > 0)
                Text(
                  '${switch (result.stop) {
                    PlayStatsStop.timeUp => '時間到了，',
                    PlayStatsStop.stopped => '已停止，',
                    _ => '',
                  }}還剩 ${p.remaining} 首，$next。',
                  style: style,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 抓 [songs] 首的預估時間：「不到 1 分鐘」、「約 62 分鐘」。
String playStatsTimeLabel(int songs) {
  final time = estimatePlayStatsTime(songs);
  return time < const Duration(minutes: 1)
      ? '不到 1 分鐘'
      : '約 ${(time.inSeconds / 60).ceil()} 分鐘';
}
