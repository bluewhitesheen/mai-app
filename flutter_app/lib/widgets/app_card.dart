import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 卡片：surface 底、1px 外框、大圓角（原型 `ui.tsx` 的 `Card`）。
///
/// 子元件直向排列，彼此間隔 [spacing]；要橫排就只放一個 `Row`。
/// 給了 [onTap] 就整張卡可以點（有水波紋，語意上是按鈕）。
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.children,
    this.spacing = AppSpacing.md,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
  });

  final List<Widget> children;
  final double spacing;
  final CrossAxisAlignment crossAxisAlignment;
  final EdgeInsetsGeometry padding;

  /// 點整張卡時呼叫；null 表示不能點。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final content = Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        spacing: spacing,
        children: children,
      ),
    );
    final radius = BorderRadius.circular(AppRadius.lg);
    if (onTap case final onTap?) {
      // 可點的卡：底色畫在 Material 上，水波紋才不會被蓋住。
      return Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: content),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: radius,
      ),
      child: content,
    );
  }
}
