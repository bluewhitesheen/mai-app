import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/sessions.dart';
import '../../widgets/widgets.dart';

/// 首頁「最近一次遊玩」卡：哪天、幾點到幾點、幾分鐘、幾首、幾個新紀錄。
/// 整張卡可以點（[onTap]），進紀錄分頁。
class LatestSessionCard extends StatelessWidget {
  const LatestSessionCard({
    super.key,
    required this.session,
    this.startHour = 0,
    required this.now,
    required this.onTap,
  });

  final Session session;
  final int startHour;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final newBest = session.plays.where((p) => p.isNewBest).length;
    return AppCard(
      onTap: onTap,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '最近一次遊玩',
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
            Text(
              relativeDayLabel(
                playDay(session.start, startHour),
                now: playDay(now, startHour),
              ),
              style: AppText.small.copyWith(color: colors.textMuted),
            ),
          ],
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${hhmm(session.start)} – ${hhmm(session.end)}',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: colors.text,
                ),
              ),
              TextSpan(
                text: '  ${session.durationMinutes} 分',
                style: AppText.small.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
          style: AppText.number,
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${session.plays.length} 首'),
            Pill(label: '新紀錄 $newBest', tone: PillTone.positive),
          ],
        ),
      ],
    );
  }
}
