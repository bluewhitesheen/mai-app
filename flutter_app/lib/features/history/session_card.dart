import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../domain/sessions.dart';
import '../../widgets/widgets.dart';

/// 紀錄頁的一場：日期、時間與長度、首數和新紀錄數，
/// 以及前 [maxNewBests] 個新紀錄的曲名和達成率（照原型，不能展開）。
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.session, this.maxNewBests = 3});

  final Session session;
  final int maxNewBests;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final best = newBestPlays(session);
    final small = AppText.small.merge(AppText.number);
    return AppCard(
      children: [
        // 日期靠左、時間靠右；字放大放不下時，時間整段換到下一行。
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              sessionDateLabel(session.start),
              style: AppText.heading
                  .merge(AppText.number)
                  .copyWith(color: colors.text),
            ),
            Text(
              '${hhmm(session.start)} – ${hhmm(session.end)}'
              ' · ${session.durationMinutes} 分',
              style: small.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${session.plays.length} 首'),
            if (best.isNotEmpty)
              Pill(label: '新紀錄 ${best.length}', tone: PillTone.positive),
          ],
        ),
        for (final p in best.take(maxNewBests))
          Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Text(
                  p.chart.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small.copyWith(color: colors.textSecondary),
                ),
              ),
              Text(
                '${p.achievement.toStringAsFixed(4)}%',
                maxLines: 1,
                style: small.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
      ],
    );
  }
}
