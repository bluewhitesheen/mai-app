import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../domain/heatmap.dart';
import '../../widgets/widgets.dart';

/// 首頁「每日遊玩」卡：標題（今日／累計次數、看紀錄）、熱力圖、月份標籤。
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
          label: '近 ${heatmap.weeks} 週遊玩熱力圖',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              HeatmapGrid(heatmap: heatmap),
              _MonthLabels(heatmap: heatmap),
            ],
          ),
        ),
      ],
    );
  }
}

const double _gap = 2;

/// 熱力圖本體：每欄一週（週日在上），格子是正方形，寬度平分。
class HeatmapGrid extends StatelessWidget {
  const HeatmapGrid({super.key, required this.heatmap});

  final Heatmap heatmap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final radius = BorderRadius.circular(2);
    return Column(
      spacing: _gap,
      children: [
        for (var d = 0; d < 7; d++)
          Row(
            spacing: _gap,
            children: [
              for (final week in heatmap.levels)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: week[d] < 0
                        ? const SizedBox.shrink()
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.heatLevel(week[d]),
                              borderRadius: radius,
                            ),
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// 熱力圖下方的月份（標在含該月 1 號的那一欄）。
class _MonthLabels extends StatelessWidget {
  const _MonthLabels({required this.heatmap});

  final Heatmap heatmap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    // 量高度要用跟 Text 一樣的樣式（含繼承的行高），不然字的下緣會被切掉。
    final style = DefaultTextStyle.of(context).style
        .merge(AppText.caption)
        .merge(AppText.number)
        .copyWith(color: colors.textMuted, letterSpacing: 0);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final step = (width + _gap) / heatmap.weeks;
        final labels = <Widget>[];
        var height = 0.0;
        var prevEnd = double.negativeInfinity;
        for (final m in heatmap.monthStarts) {
          final text = '${m.month}月';
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final w = painter.width;
          height = painter.height > height ? painter.height : height;
          painter.dispose();
          // 太靠右就往左推，避免超出卡片；和前一個重疊就不標。
          var x = m.week * step;
          if (x + w > width) x = width - w;
          if (x < prevEnd + AppSpacing.xs || x < 0) continue;
          prevEnd = x + w;
          labels.add(
            Positioned(
              left: x,
              top: 0,
              child: Text(text, style: style, maxLines: 1, softWrap: false),
            ),
          );
        }
        if (labels.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: height,
          child: ExcludeSemantics(child: Stack(children: labels)),
        );
      },
    );
  }
}
