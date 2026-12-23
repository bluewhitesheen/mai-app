import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating_trend.dart';

/// 總分卡下半部的「Rating 走勢」：標題列（近 90 天 +N）＋階梯線＋月份。
///
/// 照設計稿放在總分卡裡面，自己不畫卡片外框；要獨立成一張卡就包一層
/// `AppCard`。[trend] 是 null（快照少於 2 筆）時顯示空狀態文字。
class RatingTrendSection extends StatelessWidget {
  const RatingTrendSection({
    super.key,
    required this.trend,
    required this.snapshotCount,
  });

  final RatingTrend? trend;

  /// 全部快照的數量，空狀態用來分「還沒有」和「只有 1 筆」。
  final int snapshotCount;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final trend = this.trend;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: AppSpacing.sm,
            children: [
              Flexible(
                child: Text(
                  'Rating 走勢',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.small.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
              if (trend != null)
                Flexible(
                  child: Text(
                    '近 ${trend.days} 天 ${formatSignedDelta(trend.change)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.number.copyWith(
                      fontSize: 12,
                      color: colors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (trend == null)
          Text(
            snapshotCount == 0
                ? '同步後會開始記錄 Rating，記錄兩次以上就能看到走勢'
                : '目前只有 1 筆紀錄，再同步一次就能看到走勢',
            style: AppText.small.copyWith(color: colors.textMuted),
          )
        else
          RatingTrendChart(trend: trend),
      ],
    );
  }
}

/// 走勢的線圖本身（fl_chart 的 [LineChart]）：沒有格線、沒有 y 軸，
/// 只有一條強調色的階梯線、最新一筆的圓點、底下月份。不能點。
class RatingTrendChart extends StatelessWidget {
  const RatingTrendChart({super.key, required this.trend});

  final RatingTrend trend;

  /// 線的區域高度（設計稿 64）。
  static const double plotHeight = 64;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final labelStyle = AppText.number.copyWith(
      fontSize: 11,
      color: colors.textMuted,
    );
    // 月份那一列的高度跟著字級放大，1.3 倍時才不會被切掉。
    final labelHeight =
        MediaQuery.textScalerOf(context).scale(labelStyle.fontSize!) * 1.4;
    const labelGap = 4.0;
    final ticks = {for (final t in trend.ticks) t.x.round(): t.label};

    Widget bottomTitle(double value, TitleMeta meta) {
      final day = value.round();
      final label = (value - day).abs() < 1e-6 ? ticks[day] : null;
      if (label == null) return const SizedBox.shrink();
      return SideTitleWidget(
        meta: meta,
        space: labelGap,
        fitInside: SideTitleFitInsideData.fromTitleMeta(
          meta,
          distanceFromEdge: 0,
        ),
        child: Text(label, maxLines: 1, style: labelStyle),
      );
    }

    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    final accent = colors.accent;
    final chart = LineChart(
      LineChartData(
        minX: trend.minX,
        maxX: trend.maxX,
        minY: trend.minY,
        maxY: trend.maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        titlesData: FlTitlesData(
          leftTitles: hidden,
          rightTitles: hidden,
          topTitles: hidden,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              minIncluded: false,
              maxIncluded: false,
              reservedSize: labelHeight + labelGap,
              getTitlesWidget: bottomTitle,
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final p in trend.points) FlSpot(p.x, p.total.toDouble()),
            ],
            isStepLineChart: true,
            lineChartStepData: const LineChartStepData(
              stepDirection: LineChartStepData.stepDirectionForward,
            ),
            color: accent,
            barWidth: 2.5,
            isStrokeJoinRound: true,
            isStrokeCapRound: true,
            belowBarData: BarAreaData(show: false),
            dotData: FlDotData(
              checkToShowDot: (spot, _) => spot.x == trend.lastSnapshotX,
              getDotPainter: (_, _, _, _) =>
                  FlDotCirclePainter(radius: 4, color: accent, strokeWidth: 0),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      label:
          '近 ${trend.days} 天 Rating 由 ${trend.startTotal} '
          '到 ${trend.endTotal}（${formatSignedDelta(trend.change)}）',
      child: ExcludeSemantics(
        child: SizedBox(
          height: plotHeight + labelHeight + labelGap,
          child: chart,
        ),
      ),
    );
  }
}
