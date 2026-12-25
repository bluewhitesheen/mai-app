import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../widgets/widgets.dart';

/// 首頁「最近遊玩」卡
/// 整張卡可以點（[onTap]），進紀錄分頁。
class LatestPlayDayCard extends StatelessWidget {
  const LatestPlayDayCard({
    super.key,
    required this.day,
    this.startHour = 0,
    required this.now,
    required this.onTap,
  });

  final PlayDay day;
  final int startHour;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final newBest = day.newBestCount;
    return AppCard(
      onTap: onTap,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '最近遊玩',
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
            Text(
              relativeDayLabel(day.date, now: playDay(now, startHour)),
              style: AppText.small.copyWith(color: colors.textMuted),
            ),
          ],
        ),
        Text(
          playDayLabel(day.date),
          style: AppText.title
              .merge(AppText.number)
              .copyWith(color: colors.text),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${day.songCount} 首 · ${day.playCount} 次'),
            Pill(label: '${day.credits.length} 道'),
            if (newBest > 0)
              Pill(label: '新紀錄 $newBest', tone: PillTone.positive),
          ],
        ),
      ],
    );
  }
}
