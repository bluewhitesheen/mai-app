import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 曲繪先用色塊 + 首字代替（官方曲繪有版權，之後再決定怎麼處理）。
/// 色塊顏色依曲名固定（[MaiColors.jacketFor]），同一首歌每次都一樣。
class Jacket extends StatelessWidget {
  const Jacket({super.key, required this.title, this.size = 48});

  final String title;

  /// 邊長（正方形）
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final initial = title.characters.isEmpty ? '' : title.characters.first;
    // 純裝飾，曲名已經在旁邊的文字裡，不給讀螢幕軟體重複念。
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.jacketFor(title),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          initial,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: colors.jacketText,
            fontSize: size * 0.38,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
