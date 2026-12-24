import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/sync/play_stats_sync.dart';
import '../../domain/play_stats.dart';
import '../../providers/net_job_provider.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../widgets/widgets.dart';
import 'play_stats_status.dart';

/// 補抓遊玩次數（`/play-stats`，從設定頁開）：把還沒抓過的歌一次抓完，隨時可以停，下次
/// 從剩下的接著抓。抓正在看的那一區；離開這一頁也會繼續抓。
///
/// 平常同步最後會自己補一些，這一頁是給想一次補齊的人用的。
class PlayStatsScreen extends ConsumerWidget {
  const PlayStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final region = ref.watch(netRegionProvider);
    final loggedIn = ref.watch(netSessionProvider(region)) != null;
    final state = ref.watch(netPlayStatsProvider(region));
    final running = state?.running ?? false;
    final expired = isPlayStatsSessionExpired(state?.result?.error);
    final busy = ref.watch(netJobProvider) != null;
    final plan = ref.watch(playStatsPlanProvider(region));
    final note = AppText.small.copyWith(color: colors.textMuted);
    final remaining = plan.value?.targets.length;
    return Scaffold(
      appBar: AppBar(title: const Text('補抓遊玩次數')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            AppCard(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Pill(label: region.label),
                ),
                Text(
                  '遊玩次數和最後遊玩日期要一首一首抓（DX 和 STD 分開算）。'
                  '平常同步時會自動補一些，也可以在這裡一次抓完。',
                  style: AppText.small.copyWith(color: colors.textSecondary),
                ),
                if (!running) _Remaining(plan: plan),
                if (running)
                  PlayStatsProgressView(region: region, state: state!)
                else ...[
                  if (!loggedIn || expired) ...[
                    // 登入失效時，下面的結果會說明。
                    if (!expired)
                      Text(
                        '要先登入 maimai DX NET（${region.label}）才能抓。',
                        style: AppText.small.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: () =>
                          context.push(AppRoutes.syncLoginFor(region)),
                      icon: const Icon(Icons.open_in_browser),
                      label: Text(expired ? '重新登入' : '登入 maimai DX NET'),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: busy || (remaining ?? 0) == 0
                          ? null
                          : ref
                                .read(netPlayStatsProvider(region).notifier)
                                .fetchAll,
                      icon: const Icon(Icons.download),
                      label: const Text('開始'),
                    ),
                  if (busy)
                    const StatusLine.warning(
                      key: Key('play-stats-busy'),
                      message: '正在同步或抓別的資料，完成後才能開始。',
                    ),
                ],
                if (state?.result case final result?)
                  PlayStatsResultView(result: result, duringSync: false),
                Text(
                  '抓的時候請讓 app 留在畫面上，不要鎖手機。每抓完一首就會存，'
                  '停下來或關掉 app，下次會從剩下的接著抓。',
                  style: note,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 還剩幾首、要多久。
class _Remaining extends StatelessWidget {
  const _Remaining({required this.plan});

  final AsyncValue<PlayStatsPlan> plan;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textSecondary);
    return switch (plan) {
      AsyncError() => const StatusLine.error(
        message: '讀不到 app 裡的資料，請重新開啟 app。',
      ),
      AsyncValue(value: final plan?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          ValueRow(label: '還沒抓的', value: '${plan.targets.length} 首'),
          if (plan.targets.isNotEmpty)
            ValueRow(
              label: '預估時間',
              value: playStatsTimeLabel(plan.targets.length),
            )
          else if (plan.skippedCount == 0)
            Text('目前沒有要抓的歌。還沒同步過成績的話，請先同步。', style: style),
          if (plan.skippedCount > 0)
            Text(
              '另外有 ${plan.skippedCount} 首最近讀不懂或官方清單裡沒有，'
              '跳過 ${playStatsSkipFor.inDays} 天後再試。',
              style: style,
            ),
        ],
      ),
      _ => Text('正在算還剩幾首…', style: style),
    };
  }
}
