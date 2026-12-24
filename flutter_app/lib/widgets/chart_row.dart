import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../domain/rating.dart';
import 'jacket.dart';
import 'mai_badge.dart';
import 'tappable_row.dart';

/// 譜面清單的一列（原型 `ChartRow.tsx`），歌曲頁和 Rating 頁的 B50 都用這個。
///
/// 版面：`[名次] 曲繪 | 曲名 / [DX][MAS 13.9] detail | value / sub`。
/// 沒有定數的譜面是 `[DX][MAS 13+] 暫定 detail`。
/// [detail] 在徽章右邊放不下時換到徽章下面一行；曲名和換行後的 [detail]
/// 還是太長才以「…」截斷，窄螢幕不會溢出。
class ChartRow extends StatelessWidget {
  const ChartRow({
    super.key,
    required this.chart,
    this.index,
    required this.detail,
    required this.value,
    this.sub,
    this.onTap,
  });

  final Chart chart;

  /// 名次（B50 清單用），null 就不顯示那一欄。
  final int? index;

  /// 徽章右邊的說明，例如 `100.5113%` 或 `未遊玩`。
  final String detail;

  /// 右側的大數字，例如單曲 rating 或定數。
  final String value;

  /// [value] 下方的小字，例如 `FC`、`SSS+`、`SSS+ · FC`。
  final String? sub;

  /// 點整列時呼叫；null 表示不能點。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final numberSmall = AppText.small.merge(AppText.number);
    final row = DecoratedBox(
      decoration: BoxDecoration(
        // width 0 = 1 個實體像素的細線（同原型的 hairlineWidth）
        border: Border(bottom: BorderSide(color: colors.border, width: 0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            if (index != null)
              SizedBox(
                width: index! >= 100 ? 40 : 22,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$index',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: numberSmall.copyWith(color: colors.textMuted),
                  ),
                ),
              ),
            Jacket(title: chart.title, imageName: chart.imageName),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    chart.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                  _MetaLine(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      if (!chart.isUtage)
                        MaiBadge(
                          label: chart.type.label,
                          color: colors.chartType(chart.type),
                        ),
                      MaiBadge(
                        label:
                            '${difficultyShortLabel(chart.difficulty)} '
                            '${chart.constantLabel}',
                        color: colors.difficulty(chart.difficulty),
                      ),
                      // 沒有定數：徽章顯示等級，rating 用等級換算
                      if (chart.isBuddy)
                        MaiBadge(label: 'Buddy', color: colors.utage),
                      if (chart.isConstantEstimated)
                        Text(
                          estimatedConstantMark,
                          maxLines: 1,
                          style: AppText.small.copyWith(
                            fontSize: 11,
                            color: colors.textMuted,
                          ),
                        ),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: numberSmall.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: AppText.number.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.text,
                  ),
                ),
                if (sub != null)
                  Text(
                    sub!,
                    maxLines: 1,
                    style: AppText.small.copyWith(color: colors.textMuted),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    return TappableRow(onTap: onTap, child: row);
  }
}

/// 沒有定數的譜面在徽章旁邊標的字（見 [Chart.isConstantEstimated]）。
const estimatedConstantMark = '暫定';

/// 徽章用的難度縮寫：BAS / ADV / EXP / MAS / ReM。
String difficultyShortLabel(Difficulty d) => switch (d) {
  Difficulty.basic => 'BAS',
  Difficulty.advanced => 'ADV',
  Difficulty.expert => 'EXP',
  Difficulty.master => 'MAS',
  Difficulty.reMaster => 'ReM',
  Difficulty.utage => '宴',
};

/// 徽章那一行：子元件由左到右照自己的寬度排，每個最多拿「剩下的寬度」。
///
/// 平常和 `Row` 一樣（最後的說明文字用剩下的寬度）。最後一個子元件（說明
/// 文字）在徽章右邊放不下完整寬度時，改放到下一行、從最左邊開始，所以
/// 窄螢幕或大字級下達成率也看得到；下一行還是放不下才顯示「…」。
/// 連徽章都放不下時，徽章會被裁掉而不是溢出（`Row` 做不到：徽章不 flex
/// 會溢出，flex 又會和說明文字平分寬度）。
class _MetaLine extends MultiChildRenderObjectWidget {
  const _MetaLine({
    required this.spacing,
    required this.runSpacing,
    required super.children,
  });

  /// 同一行子元件的水平間隔
  final double spacing;

  /// 說明文字換到下一行時，兩行之間的間隔
  final double runSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMetaLine(spacing, runSpacing);

  @override
  void updateRenderObject(BuildContext context, _RenderMetaLine renderObject) {
    renderObject
      ..spacing = spacing
      ..runSpacing = runSpacing;
  }
}

class _MetaLineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMetaLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MetaLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MetaLineParentData> {
  _RenderMetaLine(this._spacing, this._runSpacing);

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double _runSpacing;
  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  bool _clipped = false;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MetaLineParentData) {
      child.parentData = _MetaLineParentData();
    }
  }

  /// 依序量出每個子元件的大小；[place] 為 true 時順便擺位置。
  Size _run(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints c) measure, {
    bool place = false,
  }) {
    final maxWidth = constraints.maxWidth;
    var x = 0.0;
    var line = 0;
    var widest = 0.0;
    final lineHeights = [0.0, 0.0];
    final entries = <(RenderBox, Size, double, int)>[];
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child != firstChild) {
        x += _spacing;
        // 說明文字（最後一個）在這一行放不下完整寬度 → 換到下一行。
        if (child == lastChild &&
            maxWidth.isFinite &&
            x + child.getMaxIntrinsicWidth(double.infinity) > maxWidth + 0.01) {
          widest = math.max(widest, x - _spacing);
          x = 0;
          line = 1;
        }
      }
      final remaining = math.max(0.0, maxWidth - x);
      final size = measure(
        child,
        BoxConstraints(maxWidth: remaining, maxHeight: constraints.maxHeight),
      );
      entries.add((child, size, x, line));
      x += size.width;
      lineHeights[line] = math.max(lineHeights[line], size.height);
    }
    widest = math.max(widest, x);
    final height = line == 0
        ? lineHeights[0]
        : lineHeights[0] + _runSpacing + lineHeights[1];
    final result = constraints.constrain(
      Size(maxWidth.isFinite ? maxWidth : widest, height),
    );
    if (place) {
      // 每行各自垂直置中
      for (final (child, size, dx, l) in entries) {
        final top = l == 0 ? 0.0 : lineHeights[0] + _runSpacing;
        (child.parentData! as _MetaLineParentData).offset = Offset(
          dx,
          top + (lineHeights[l] - size.height) / 2,
        );
      }
      _clipped = widest > result.width + 0.01 || height > result.height + 0.01;
    }
    return result;
  }

  @override
  void performLayout() {
    size = _run(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _run(constraints, (child, c) => child.getDryLayout(c));

  double _sumWidth(double Function(RenderBox) f) {
    var sum = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child != firstChild) sum += _spacing;
      sum += f(child);
    }
    return sum;
  }

  double _maxHeight(double Function(RenderBox) f) {
    var h = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      h = math.max(h, f(child));
    }
    return h;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sumWidth((c) => c.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (c) => c.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (c) => c.getMaxIntrinsicHeight(double.infinity));

  /// 寬度有限時可能換行，用 dry layout 量；寬度無限就是單行。
  double _intrinsicHeight(double width, double Function(RenderBox) f) =>
      width.isFinite
      ? computeDryLayout(BoxConstraints(maxWidth: width)).height
      : _maxHeight(f);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  final _clipLayer = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_clipped) {
      _clipLayer.layer = null;
      defaultPaint(context, offset);
      return;
    }
    _clipLayer.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      defaultPaint,
      oldLayer: _clipLayer.layer,
    );
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
