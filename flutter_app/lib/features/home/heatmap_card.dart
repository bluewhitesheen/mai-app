import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../domain/heatmap.dart';
import '../../widgets/widgets.dart';

/// 首頁「每日遊玩」卡：標題（今日／累計次數、看紀錄）、兩個月的月曆。
class HeatmapCard extends StatelessWidget {
  const HeatmapCard({
    super.key,
    required this.heatmap,
    required this.todayCount,
    required this.totalCount,
    required this.onOpenHistory,
  });

  final Heatmap heatmap;
  final int todayCount;
  final int totalCount;
  final VoidCallback? onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      spacing: AppSpacing.xs,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '每日遊玩',
                      style: AppText.heading.copyWith(color: colors.text),
                    ),
                    TextSpan(
                      text: '　今日 $todayCount 次 · 累計 $totalCount 次',
                      style: AppText.small
                          .merge(AppText.number)
                          .copyWith(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
            if (onOpenHistory != null)
              Transform.translate(
                offset: const Offset(AppSpacing.sm, 0),
                child: TextButton(
                  onPressed: onOpenHistory,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accent,
                    textStyle: AppText.small.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('看紀錄'),
                ),
              ),
          ],
        ),
        if (totalCount == 0)
          Text(
            '還沒有遊玩紀錄。同步時會一起抓，官方只提供最近 $netPlaylogLimit 筆，'
            '要定期同步才會完整。',
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        Semantics(
          container: true,
          label:
              '${heatmap.months.map((m) => '${m.month} 月').join('、')}的每日遊玩月曆',
          child: HeatmapGrid(heatmap: heatmap),
        ),
      ],
    );
  }
}

const double _gap = 2;

const _weekdays = ['日', '一', '二', '三', '四', '五', '六'];

/// 左右兩個月曆：左邊上個月、右邊這個月。顏色越亮玩越多。
class HeatmapGrid extends StatelessWidget {
  const HeatmapGrid({super.key, required this.heatmap});

  final Heatmap heatmap;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.lg,
      children: [
        for (final month in heatmap.months)
          Expanded(child: _MonthCalendar(month: month)),
      ],
    ),
  );
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({required this.month});

  final HeatmapMonth month;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.caption
        .merge(AppText.number)
        .copyWith(color: colors.textMuted, letterSpacing: 0);
    final blanks = month.leadingBlanks;
    final rows = ((blanks + month.levels.length) / 7).ceil();
    return Column(
      spacing: _gap,
      children: [
        Text(
          '${month.month}月',
          style: style.copyWith(color: colors.textSecondary),
        ),
        Row(
          spacing: _gap,
          children: [
            for (final day in _weekdays)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(day, style: style),
                ),
              ),
          ],
        ),
        for (var row = 0; row < rows; row++)
          Row(
            spacing: _gap,
            children: [
              for (var d = row * 7 - blanks; d < (row + 1) * 7 - blanks; d++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: d < 0 || d >= month.levels.length
                        ? null
                        : _DayCell(day: d + 1, level: month.levels[d]),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.level});

  final int day;

  /// 還沒到的日子是 -1，只畫框。
  final int level;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: level < 0 ? null : colors.heatLevel(level),
        border: level < 0 ? Border.all(color: colors.heatLevel(0)) : null,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$day',
            style: AppText.caption
                .merge(AppText.number)
                .copyWith(
                  // 亮綠底用深色字才看得清楚。
                  color: switch (level) {
                    >= 3 => colors.bg,
                    > 0 => colors.text,
                    _ => colors.textMuted,
                  },
                  fontSize: 10,
                  height: 1,
                  letterSpacing: 0,
                ),
          ),
        ),
      ),
    );
  }
}
