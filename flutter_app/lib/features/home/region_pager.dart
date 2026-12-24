import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../widgets/widgets.dart';

/// 首頁上面的玩家卡切換：每區一張卡，左右滑或點上面的切換鈕換區。
///
/// 正在看哪一區由呼叫端管（[region]），這裡只保證卡片跟它一致：
/// - 滑動：哪一張露出比較多就算哪一區，過半的那一刻就呼叫 [onChanged]，不等停下來，
///   所以下面的資料永遠跟露出比較多的那張卡同一區。
/// - 點切換鈕、或 [region] 從別的地方改了：直接跳到那一張，不做滑動動畫；動畫途中會有
///   一段時間卡片和下面的資料不同區。
///
/// 兩張卡一次都建好、拉成一樣高（比較高的那張），所以不會截斷，滑動時下面也不會跳動。
class RegionPager extends StatefulWidget {
  const RegionPager({
    super.key,
    required this.region,
    required this.onChanged,
    required this.cardBuilder,
  });

  final NetRegion region;
  final ValueChanged<NetRegion> onChanged;

  /// 某一區的卡片；會被拉高，不能用 `LayoutBuilder`（算高度時不支援）。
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
          return OverflowBox(
            maxWidth: width,
            fit: OverflowBoxFit.deferToChild,
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: _onScroll,
              child: SingleChildScrollView(
                controller: _pages,
                scrollDirection: Axis.horizontal,
                physics: const PageScrollPhysics(),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final r in NetRegion.values)
                        Container(
                          key: ValueKey(r),
                          width: width,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xl,
                          ),
                          child: widget.cardBuilder(context, r),
                        ),
                    ],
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
