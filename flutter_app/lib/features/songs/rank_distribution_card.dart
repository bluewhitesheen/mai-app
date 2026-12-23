import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/song_list.dart';
import '../../widgets/widgets.dart';

/// 評價分布卡：標題（例如 `Lv.13+ · MASTER`）、`遊玩 N / M`、
/// 各評價的堆疊條和圖例。
class RankDistributionCard extends StatelessWidget {
  const RankDistributionCard({
    super.key,
    required this.title,
    required this.distribution,
  });

  final String title;
  final RankDistribution distribution;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final d = distribution;
    return AppCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.heading.copyWith(color: colors.text),
              ),
            ),
            Text(
              '遊玩 ${d.played} / ${d.total}',
              maxLines: 1,
              style: AppText.small
                  .merge(AppText.number)
                  .copyWith(color: colors.textSecondary),
            ),
          ],
        ),
        _StackedBar(distribution: d),
        _Legend(distribution: d),
      ],
    );
  }
}

/// 高 12 的堆疊條，各組寬度和譜面數成正比，0 的組不畫。
class _StackedBar extends StatelessWidget {
  const _StackedBar({required this.distribution});

  final RankDistribution distribution;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final segments = [
      for (final b in RankBucket.values)
        if (distribution.count(b) > 0) b,
    ];
    return Semantics(
      label: [for (final b in segments) '${b.label} ${distribution.count(b)}']
          .join('，'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 12,
          child: segments.isEmpty
              ? ColoredBox(color: colors.surfaceAlt)
              : Row(
                  // 沒有 stretch 的話 ColoredBox 高度會是 0
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    for (final b in segments)
                      Expanded(
                        flex: distribution.count(b),
                        child: ColoredBox(color: colors.rankBucket(b)),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 圖例：色塊 + `SSS+ 26`。預設 4 欄；字放大或螢幕太窄放不下時減到 3 欄或 2 欄。
class _Legend extends StatelessWidget {
  const _Legend({required this.distribution});

  final RankDistribution distribution;

  static const double _dot = 8;
  static const double _dotGap = 5;
  static const double _colGap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.small
        .merge(AppText.number)
        .copyWith(fontSize: 12, color: colors.textSecondary);
    final countStyle = style.copyWith(color: colors.textMuted);
    TextSpan span(RankBucket b) => TextSpan(
      children: [
        TextSpan(text: '${b.label} ', style: style),
        TextSpan(text: '${distribution.count(b)}', style: countStyle),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 量最寬的一項，決定一列放得下幾欄。
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        var widest = 0.0;
        for (final b in RankBucket.values) {
          final painter = TextPainter(
            text: span(b),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        final need = _dot + _dotGap + widest;
        final width = constraints.maxWidth;
        var columns = 4;
        while (columns > 2 &&
            need * columns + _colGap * (columns - 1) > width) {
          columns--;
        }
        // 取整，避免浮點誤差讓最後一欄被擠到下一行。
        final itemWidth = ((width - _colGap * (columns - 1)) / columns)
            .floorToDouble();

        return Wrap(
          spacing: _colGap,
          runSpacing: 6,
          children: [
            for (final b in RankBucket.values)
              SizedBox(
                width: itemWidth,
                child: Row(
                  spacing: _dotGap,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.rankBucket(b),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: const SizedBox.square(dimension: _dot),
                    ),
                    Flexible(
                      child: Text.rich(
                        span(b),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
