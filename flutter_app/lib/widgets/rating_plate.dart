import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 官方 Rating 框圖片（296×86）裡的位置：右邊深灰區分成 5 格，一格放一個數字。
abstract final class RatingPlateLayout {
  static const size = Size(296, 86);
  static const digitCount = 5;

  static const _left = 125.0;
  static const _cellWidth = 31.3;
  static const _centerY = 43.5;

  /// 數字的字級。
  static const digitSize = 38.0;
  static const digitColor = Color(0xFFFFFFFF);

  /// [rating] 每個數字和它那一格的中心，靠右排。放不下（超過 5 位）是 null。
  static List<(String, Offset)>? digits(int rating) {
    final text = '$rating';
    if (rating < 0 || text.length > digitCount) return null;
    final first = digitCount - text.length;
    return [
      for (var i = 0; i < text.length; i++)
        (text[i], Offset(_left + (first + i + 0.5) * _cellWidth, _centerY)),
    ];
  }
}

/// 官方 Rating 框加上數字。[fallback] 是圖片不能用時顯示的。
class RatingPlate extends StatelessWidget {
  const RatingPlate({
    super.key,
    required this.image,
    required this.rating,
    required this.width,
    required this.fallback,
  });

  final Uint8List image;
  final int rating;
  final double width;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    const size = RatingPlateLayout.size;
    final digits = RatingPlateLayout.digits(rating);
    if (digits == null) return fallback;
    final scale = width / size.width;
    return Image.memory(
      image,
      width: width,
      height: size.height * scale,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
      // 圖片解碼好才疊數字，解碼前或失敗時不會只剩一排數字。
      frameBuilder: (_, child, frame, _) => frame == null
          ? child
          : Semantics(
              label: 'DX Rating $rating',
              excludeSemantics: true,
              child: Stack(
                children: [
                  child,
                  for (final (digit, center) in digits)
                    Positioned(
                      left: (center.dx - 20) * scale,
                      top: (center.dy - 30) * scale,
                      width: 40 * scale,
                      height: 60 * scale,
                      child: Center(
                        child: Text(
                          digit,
                          // 框的大小固定，數字不能跟著系統字級變大。
                          textScaler: TextScaler.noScaling,
                          style: AppText.number.copyWith(
                            fontSize: RatingPlateLayout.digitSize * scale,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: RatingPlateLayout.digitColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
