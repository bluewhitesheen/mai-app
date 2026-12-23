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
        // 標題和「遊玩 N / M」放得下就同一行、貼齊兩側；放不下（字放大、
        // 數字很大）就把「遊玩」換到下一行，兩邊都不截斷。
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: 2,
          children: [
            Text(title, style: AppText.heading.copyWith(color: colors.text)),
            Text(
              '遊玩 ${d.played} / ${d.total}',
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

/// 圖例：色塊 + `SSS+ 26`。預設 4 欄；字放大、數字很大或螢幕太窄放不下時
/// 減欄（最少 1 欄），數字不截斷。
class _Legend extends StatelessWidget {
  const _Legend({required this.distribution});

  final RankDistribution distribution;

  static const double _dot = 8;
  static const double _dotGap = 5;
  static const double _colGap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    // 量寬度要用跟 Text.rich 實際排版一樣的樣式：theme 的預設字樣式
    // （M3 bodyMedium 有 letterSpacing、字型）merge 上來，加上 locale
    // （中文字的備援字型看 locale）。只用自己的 TextStyle 量會比實際窄，
    // 數字大一點就被截成「未遊玩 3…」。
    final base = DefaultTextStyle.of(context).style;
    final style = base.merge(
      AppText.small
          .merge(AppText.number)
          .copyWith(fontSize: 12, color: colors.textSecondary),
    );
    final countStyle = style.copyWith(color: colors.textMuted);
    TextSpan span(RankBucket b) => TextSpan(
      style: style,
      children: [
        TextSpan(text: '${b.label} '),
        TextSpan(text: '${distribution.count(b)}', style: countStyle),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 量最寬的一項，決定一列放得下幾欄。
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        final locale = Localizations.maybeLocaleOf(context);
        var widest = 0.0;
        for (final b in RankBucket.values) {
          final painter = TextPainter(
            text: span(b),
            textDirection: direction,
            textScaler: scaler,
            locale: locale,
            maxLines: 1,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        // +1：取整和浮點誤差的餘裕。
        final need = _dot + _dotGap + widest.ceilToDouble() + 1;
        final width = constraints.maxWidth;
        var columns = 4;
        while (columns > 1 &&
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
                    // 量得準的話一定放得下；萬一手機字型比量的寬，縮小一點
                    // 也不要截斷數字。
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text.rich(span(b), maxLines: 1, softWrap: false),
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
