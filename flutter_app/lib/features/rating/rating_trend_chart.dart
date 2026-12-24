import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/rating_trend.dart';
import '../../widgets/widgets.dart';

/// 總分卡下半部的「Rating 走勢」：標題列（近 90 天 +N）＋階梯線＋月份。
///
/// 照設計稿放在總分卡裡面，自己不畫卡片外框；要獨立成一張卡就包一層
/// `AppCard`。[trend] 是 null（快照少於 2 筆）時顯示空狀態文字。
class RatingTrendSection extends StatelessWidget {
  const RatingTrendSection({
    super.key,
    required this.trend,
    required this.snapshotCount,
    required this.period,
    required this.onPeriodChanged,
  });

  final RatingTrend? trend;
  final TrendPeriod period;
  final ValueChanged<TrendPeriod> onPeriodChanged;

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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: AppSpacing.sm,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Rating 走勢',
                  style: AppText.small.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
            ),
            if (trend != null)
              Expanded(
                flex: 2,
                child: OptionPicker<TrendPeriod>(
                  title: '走勢期間',
                  value: period,
                  onChanged: onPeriodChanged,
                  minOptionWidth: double.infinity,
                  options: [
                    for (final p in TrendPeriod.values)
                      PickerOption(
                        p,
                        p.label,
                        buttonLabel:
                            '${p.label} ${formatSignedDelta(trend.change)}',
                      ),
                  ],
                ),
              ),
          ],
        ),
        if (trend == null)
          Text(
            snapshotCount == 0
                ? '同步後會開始記錄 Rating，記錄兩次以上就能看到走勢'
                : '目前只有 1 筆紀錄，再同步一次就能看到走勢',
            style: AppText.small.copyWith(color: colors.textMuted),
          )
        else
          RatingTrendChart(key: ObjectKey(trend), trend: trend, period: period),
      ],
    );
  }
}

/// 走勢的線圖本身（fl_chart 的 [LineChart]）：沒有格線、沒有 y 軸，
/// 只有一條強調色的階梯線、最新一筆的圓點、底下月份。
class RatingTrendChart extends StatefulWidget {
  const RatingTrendChart({
    super.key,
    required this.trend,
    required this.period,
  });
  final TrendPeriod period;

  final RatingTrend trend;

  /// 線的區域高度（設計稿 64）。
  static const double plotHeight = 64;

  @override
  State<RatingTrendChart> createState() => _RatingTrendChartState();
}

class _RatingTrendChartState extends State<RatingTrendChart> {
  TrendSample? _selected;

  void _select(TrendSample? sample) {
    if (sample != _selected) setState(() => _selected = sample);
  }

  @override
  Widget build(BuildContext context) {
    final trend = widget.trend;
    final selected = _selected;
    final colors = MaiColors.of(context);
    final labelStyle = AppText.number.copyWith(
      fontSize: 11,
      color: colors.textMuted,
    );
    // 月份那一列的高度跟著字級放大，1.3 倍時才不會被切掉。
    final labelHeight =
        MediaQuery.textScalerOf(context).scale(labelStyle.fontSize!) * 1.4;
    final accent = colors.accent;
    final chart = LineChart(
      LineChartData(
        minX: trend.minX,
        maxX: trend.maxX == 0 ? 1 : trend.maxX,
        minY: trend.minY,
        maxY: trend.maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        titlesData: const FlTitlesData(show: false),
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
          if (selected != null)
            LineChartBarData(
              spots: [FlSpot(selected.x, selected.snapshot.total.toDouble())],
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 5,
                  color: colors.surface,
                  strokeWidth: 3,
                  strokeColor: accent,
                ),
              ),
            ),
        ],
      ),
      duration: Duration.zero,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label:
              '${widget.period.label} Rating 由 ${trend.startTotal} '
              '到 ${trend.endTotal}（${formatSignedDelta(trend.change)}）',
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final size = MediaQuery.textScalerOf(context)
                    .scale(trend.start.year == trend.end.year ? 32 : 60)
                    .clamp(0.0, width)
                    .toDouble();
                TrendSample? hit(Offset at) => trend.nearest(at.dx / width);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (event) {
                    final sample = hit(event.localPosition);
                    _select(sample == selected ? null : sample);
                  },
                  onHorizontalDragStart: (event) =>
                      _select(hit(event.localPosition)),
                  onHorizontalDragUpdate: (event) =>
                      _select(hit(event.localPosition)),
                  child: Column(
                    children: [
                      SizedBox(
                        height: RatingTrendChart.plotHeight,
                        child: IgnorePointer(child: chart),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: labelHeight,
                        width: width,
                        child: Stack(
                          children: [
                            for (final tick in trend.labels(width, size))
                              Positioned(
                                left: tick.left,
                                width: size,
                                height: labelHeight,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(tick.label, style: labelStyle),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        if (selected != null)
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '${dateTimeLabel(selected.snapshot.takenAt)}\n'
                    '總分 ${selected.snapshot.total}（${selected.delta == null ? '首筆' : formatSignedDelta(selected.delta!)}）\n'
                    'B35 ${selected.snapshot.oldTotal} · B15 ${selected.snapshot.newTotal}',
                    style: AppText.small.copyWith(color: colors.textSecondary),
                  ),
                ),
              ),
              IconButton(
                tooltip: '取消選取',
                onPressed: () => _select(null),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
      ],
    );
  }
}
