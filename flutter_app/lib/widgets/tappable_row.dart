import 'package:material_ui/material_ui.dart';

/// 清單裡可以點的一列：有水波紋，讀螢幕軟體把整列唸成一個按鈕。
///
/// 自己帶一層透明的 [Material]，放在卡片裡水波紋也不會被卡片底色蓋住。
/// [onTap] 是 null 時就是原本的 [child]，不能點。
class TappableRow extends StatelessWidget {
  const TappableRow({super.key, required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}
