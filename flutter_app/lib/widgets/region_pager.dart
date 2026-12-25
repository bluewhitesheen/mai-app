import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/net/net_regions.dart';
import 'segmented.dart';

/// 首頁的玩家卡、同步頁的登入卡切換：每區一張卡，左右滑或點上面的切換鈕換區。
///
/// 正在看哪一區由呼叫端管（[region]），這裡只保證卡片跟它一致：
/// - 滑動：哪一張露出比較多就算哪一區，過半的那一刻就呼叫 [onChanged]，不等停下來，
///   所以下面的資料永遠跟露出比較多的那張卡同一區。
/// - 點切換鈕、或 [region] 從別的地方改了：直接跳到那一張，不做滑動動畫；動畫途中會有
///   一段時間卡片和下面的資料不同區。
///
/// [adaptiveHeight] 開啟時，外框高度依兩張卡片露出的比例調整。
class RegionPager extends StatefulWidget {
  const RegionPager({
    super.key,
    required this.region,
    required this.onChanged,
    required this.cardBuilder,
    this.adaptiveHeight = false,
  });

  final NetRegion region;
  final ValueChanged<NetRegion> onChanged;

  /// 卡片能自行決定高度時，外框才跟著滑動調整。
  final bool adaptiveHeight;

  /// 某一區的卡片。
  final Widget Function(BuildContext context, NetRegion region) cardBuilder;

  @override
  State<RegionPager> createState() => _RegionPagerState();
}

class _RegionPagerState extends State<RegionPager> {
  /// 捲出畫面後重建時，要從現在的區域開始，不要還原當時的位置（[keepPage]）。
  late final PageController _pages = PageController(
    initialPage: widget.region.index,
    keepPage: false,
  );

  /// 已經回報過的區域：同一個 frame 裡可能捲動好幾次，[RegionPager.region] 還沒更新。
  late NetRegion _reported = widget.region;

  @override
  void didUpdateWidget(RegionPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reported = widget.region;
    if (_pages.hasClients && _pages.page?.round() != widget.region.index) {
      _pages.jumpToPage(widget.region.index);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _report(NetRegion region) {
    if (region == _reported) return;
    _reported = region;
    widget.onChanged(region);
  }

  bool _onScroll(ScrollUpdateNotification notification) {
    if (notification.metrics case PageMetrics(:final page?)) {
      _report(NetRegion.values[page.round()]);
    }
    return false;
  }

  /// 點切換鈕。就算已經是那一區也要跳：卡片可能正往另一張滑過去。
  void _pick(NetRegion region) {
    _pages.jumpToPage(region.index);
    _report(region);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.lg,
    children: [
      Segmented<NetRegion>(
        value: widget.region,
        onChanged: _pick,
        options: [for (final r in NetRegion.values) SegmentOption(r, r.label)],
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          // 左右各多出頁面的邊距，卡片才會從螢幕邊緣滑出去，兩張之間也有間隔。
          final width = constraints.maxWidth + AppSpacing.xl * 2;
          final cards = [
            for (final region in NetRegion.values)
              Container(
                key: ValueKey(region),
                width: width,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: widget.cardBuilder(context, region),
              ),
          ];
          return OverflowBox(
            maxWidth: width,
            fit: OverflowBoxFit.deferToChild,
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: _onScroll,
              child: SingleChildScrollView(
                controller: _pages,
                scrollDirection: Axis.horizontal,
                physics: const PageScrollPhysics(),
                child: widget.adaptiveHeight
                    ? _CardStrip(
                        controller: _pages,
                        width: width,
                        children: cards,
                      )
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: cards,
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    ],
  );
}

class _CardStrip extends MultiChildRenderObjectWidget {
  const _CardStrip({
    required this.controller,
    required this.width,
    required super.children,
  });

  final PageController controller;
  final double width;

  @override
  _RenderCardStrip createRenderObject(BuildContext context) =>
      _RenderCardStrip(controller, width);

  @override
  void updateRenderObject(BuildContext context, _RenderCardStrip renderObject) {
    renderObject.width = width;
  }
}

class _CardPosition extends ContainerBoxParentData<RenderBox> {}

class _RenderCardStrip extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CardPosition>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CardPosition> {
  _RenderCardStrip(this._controller, this._width);

  final PageController _controller;
  double _width;

  set width(double value) {
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardPosition) {
      child.parentData = _CardPosition();
    }
  }

  @override
  void performLayout() {
    final cardConstraints = BoxConstraints.tightFor(width: _width);
    var x = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(cardConstraints, parentUsesSize: true);
      (child.parentData! as _CardPosition).offset = Offset(x, 0);
      x += _width;
    }
    // 第一次排版時，ScrollView 還沒設定 viewport 大小。
    final page =
        _controller.hasClients && _controller.position.hasContentDimensions
        ? _controller.page ?? _controller.initialPage.toDouble()
        : _controller.initialPage.toDouble();
    final height = lerpDouble(
      firstChild!.size.height,
      lastChild!.size.height,
      page.clamp(0.0, 1.0),
    )!;
    size = constraints.constrain(Size(x, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
