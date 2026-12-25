import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 分頁畫面的外框（原型 `ui.tsx` 的 `Screen`）：沒有 AppBar，
/// 大標題和內容一起捲動，[children] 之間間隔 [AppSpacing.lg]。
///
/// 長清單（例如上千個譜面）用 [itemCount] + [itemBuilder]：這些列接在
/// [children] 後面、彼此不加間隔，而且只建畫面上看得到的（lazy）。
///
/// 用 [CustomScrollView]，所以切分頁時 StatefulShellRoute 會保留捲動位置。
class AppScreen extends StatelessWidget {
  const AppScreen({
    super.key,
    required this.title,
    this.tag,
    this.trailing,
    required this.children,
    this.itemCount = 0,
    this.itemBuilder,
    this.footer = const [],
  }) : assert(itemCount == 0 || itemBuilder != null);

  final String title;

  /// 緊接在標題右邊的小標籤（例如目前區域的 `Pill`）。
  final Widget? tag;

  /// 標題列右側（例如首頁的同步按鈕）。
  final Widget? trailing;

  /// 標題下面的內容，一次全部建好；放卡片、篩選列這類數量固定的東西。
  final List<Widget> children;

  /// [itemBuilder] 的列數。
  final int itemCount;

  /// 接在 [children] 後面的 lazy 清單，列與列之間不加間隔。
  final NullableIndexedWidgetBuilder? itemBuilder;

  /// 接在清單（沒有清單就是 [children]）後面的內容，例如 Rating 頁的推薦卡；
  /// 彼此間隔 [AppSpacing.lg]，和上方也隔 [AppSpacing.lg]。
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final header = ConstrainedBox(
      constraints: BoxConstraints(minHeight: trailing == null ? 36 : 44),
      child: Row(
        children: [
          Expanded(
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: AppText.title.copyWith(color: colors.text),
                    ),
                  ),
                ),
                ?tag,
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    final items = [header, ...children];
    const side = AppSpacing.xl;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          // 有搜尋框的頁面：往下滑就收鍵盤。
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(side, side, side, 0),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (context, i) =>
                    const SizedBox(height: AppSpacing.lg),
                itemBuilder: (context, i) => items[i],
              ),
            ),
            if (itemBuilder case final builder? when itemCount > 0)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  side,
                  AppSpacing.lg,
                  side,
                  0,
                ),
                sliver: SliverList.builder(
                  itemCount: itemCount,
                  itemBuilder: builder,
                ),
              ),
            if (footer.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  side,
                  AppSpacing.lg,
                  side,
                  0,
                ),
                sliver: SliverList.separated(
                  itemCount: footer.length,
                  separatorBuilder: (context, i) =>
                      const SizedBox(height: AppSpacing.lg),
                  itemBuilder: (context, i) => footer[i],
                ),
              ),
            const SliverPadding(
              padding: EdgeInsets.only(bottom: AppSpacing.xxl * 2),
            ),
          ],
        ),
      ),
    );
  }
}
