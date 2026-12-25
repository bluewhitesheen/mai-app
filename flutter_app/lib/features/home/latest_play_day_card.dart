import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../widgets/widgets.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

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
    final date = day.date;
    final relative = relativeDayLabel(date, now: playDay(now, startHour));
    final month = date.month.toString().padLeft(2, '0');
    final dayOfMonth = date.day.toString().padLeft(2, '0');
    final weekday = _weekdays[date.weekday - 1];
    final start = hhmm(day.credits.last.start);
    final time = day.playCount == 1
        ? start
        : '$start – ${hhmm(day.credits.first.end)}';
    final songs = day.firstPlaysBySong.toList();
    return AppCard(
      onTap: onTap,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Text(
              '最近遊玩',
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
            Expanded(
              child: Text(
                '$relative．${date.year}/$month/$dayOfMonth $weekday',
                textAlign: TextAlign.right,
                style: AppText.small.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ),
        Text(
          time,
          style: AppText.title
              .merge(AppText.number)
              .copyWith(color: colors.text),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${songs.length} 首 · ${day.playCount} 次'),
            Pill(label: '${day.credits.length} 道'),
            if (newBest > 0)
              Pill(label: '新紀錄 $newBest', tone: PillTone.positive),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: AppSpacing.xs,
            children: [
              for (final song in songs)
                Semantics(
                  label: song.title,
                  child: Jacket(
                    title: song.title,
                    imageName: song.imageName,
                    size: 30,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
