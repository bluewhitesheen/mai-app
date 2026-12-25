import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../domain/play.dart';
import '../../widgets/widgets.dart';

class PlayDayCard extends StatelessWidget {
  const PlayDayCard({
    super.key,
    required this.day,
    this.region,
    this.expanded = false,
    this.onToggle,
  });

  static const _previewCount = 3;

  final PlayDay day;
  final NetRegion? region;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final count = day.playCount;
    final newBest = day.newBestCount;
    var remaining = expanded ? count : _previewCount;
    final sections = <Widget>[];
    for (final credit in day.credits) {
      if (remaining <= 0) break;
      final plays = credit.plays;
      final skip = (plays.length - remaining).clamp(0, plays.length);
      remaining -= plays.length - skip;
      sections.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: colors.surfaceAlt,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  plays.length == 1
                      ? hhmm(credit.start)
                      : '${hhmm(credit.start)} – ${hhmm(credit.end)}',
                  style: AppText.small
                      .merge(AppText.number)
                      .copyWith(color: colors.textSecondary),
                ),
              ),
            ),
            for (final play in plays.skip(skip))
              _PlayRow(play: play, region: region),
          ],
        ),
      );
    }

    return AppCard(
      children: [
        Text(
          playDayLabel(day.date),
          style: AppText.heading
              .merge(AppText.number)
              .copyWith(color: colors.text),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Pill(label: '${day.songCount} 首 · $count 次'),
            Pill(label: '${day.credits.length} 道'),
            if (newBest > 0)
              Pill(label: '新紀錄 $newBest', tone: PillTone.positive),
          ],
        ),
        Column(
          spacing: AppSpacing.xs,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: sections,
        ),
        if (count > _previewCount && onToggle != null)
          TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onToggle,
            icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(expanded ? '收起' : '顯示全部 $count 次'),
          ),
      ],
    );
  }
}

class _PlayRow extends StatelessWidget {
  const _PlayRow({required this.play, required this.region});

  final Play play;
  final NetRegion? region;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final small = AppText.small.merge(AppText.number);
    final chart = play.chart;
    final marked = play.isNewBest;
    final id = play.id;
    final playRegion = region;
    return TappableRow(
      onTap: id == null || playRegion == null
          ? null
          : () => context.push(AppRoutes.playFor(playRegion, id)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          spacing: AppSpacing.xs,
          children: [
            Visibility(
              visible: play.track != 0,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(
                play.track.toString().padLeft(2, '0'),
                style: small.copyWith(color: colors.textMuted),
              ),
            ),
            Jacket(title: play.title, imageName: play.imageName, size: 40),
            if (chart != null && !chart.isUtage)
              MaiBadge(
                label: difficultyShortLabel(chart.difficulty),
                color: colors.difficulty(chart.difficulty),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    play.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small.copyWith(color: colors.textSecondary),
                  ),
                  if (chart != null && chart.isUtage)
                    MaiBadge(label: '宴 ${chart.level}', color: colors.utage),
                ],
              ),
            ),
            if (marked)
              Icon(
                Icons.arrow_upward,
                size: AppSpacing.md,
                color: colors.positive,
                semanticLabel: '新紀錄',
              ),
            Text(
              '${play.achievement.toStringAsFixed(4)}%',
              maxLines: 1,
              style: small.copyWith(
                color: marked ? colors.positive : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
