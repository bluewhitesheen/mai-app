import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../widgets/widgets.dart';

/// 單曲頁的難度切換：一格一個譜面，上面是難度縮寫、下面是等級，各格等寬。
class DifficultyTabs extends StatelessWidget {
  const DifficultyTabs({
    super.key,
    required this.charts,
    required this.selected,
    required this.onChanged,
  });

  /// 同一種類型（DX 或 STD）的譜面，BASIC 到 Re:MASTER。
  final List<Chart> charts;
  final Difficulty selected;
  final ValueChanged<Difficulty> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.xs,
    children: [
      for (final c in charts)
        Expanded(
          child: _DifficultyTab(
            chart: c,
            selected: c.difficulty == selected,
            onTap: () => onChanged(c.difficulty),
          ),
        ),
    ],
  );
}

class _DifficultyTab extends StatelessWidget {
  const _DifficultyTab({
    required this.chart,
    required this.selected,
    required this.onTap,
  });

  final Chart chart;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final color = colors.difficulty(chart.difficulty);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: '${chart.difficulty.label} ${chart.level}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.segmentSelected : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: selected ? color : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.sm,
            ),
            // 五格擠在窄螢幕、字又放大時縮小一點，不截斷。
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    difficultyShortLabel(chart.difficulty),
                    style: AppText.small.copyWith(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  Text(
                    chart.level,
                    style: AppText.body
                        .merge(AppText.number)
                        .copyWith(
                          fontWeight: FontWeight.w600,
                          color: selected ? colors.text : colors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
