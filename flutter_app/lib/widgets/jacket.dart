import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/songs/bundled_covers.dart';

/// 曲繪。封面還沒顯示、沒有圖或圖壞掉時，是同樣大小的色塊 + 首字。
/// 色塊顏色依曲名固定（[MaiColors.jacketFor]），同一首歌每次都一樣。
class Jacket extends StatelessWidget {
  const Jacket({
    super.key,
    required this.title,
    this.imageName,
    this.size = 48,
  });

  final String title;

  /// 封面檔名（`Chart.imageName`）
  final String? imageName;

  /// 邊長（正方形）
  final double size;

  @override
  Widget build(BuildContext context) {
    final imageName = this.imageName;
    final block = _TitleBlock(title: title, size: size);
    // 純裝飾，曲名已經在旁邊的文字裡，不給讀螢幕軟體重複念。
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: imageName == null
            ? block
            : Image(
                key: ValueKey(imageName),
                image: ResizeImage(
                  ExactAssetImage(coverAsset(imageName)),
                  // 用顯示的大小解碼，省記憶體。
                  width: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
                ),
                fit: BoxFit.cover,
                frameBuilder: (_, image, frame, _) => frame == null
                    ? block
                    : ClipRRect(borderRadius: _radius, child: image),
                errorBuilder: (_, _, _) => block,
              ),
      ),
    );
  }
}

const _radius = BorderRadius.all(Radius.circular(10));

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.title, required this.size});

  final String title;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final initial = title.characters.isEmpty ? '' : title.characters.first;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.jacketFor(title),
        borderRadius: _radius,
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
    );
  }
}
