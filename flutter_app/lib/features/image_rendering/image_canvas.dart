import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// 圖片上的一段文字，測試用。
typedef CanvasImageText = ({String text, Rect rect, bool truncated});

/// B50 圖片與成績圖共用的深色 Canvas 繪圖方法。
class ImageCanvas {
  ImageCanvas(this.canvas, this.onText, {this.fontFamilyFallback});

  final Canvas canvas;
  final void Function(CanvasImageText)? onText;
  final List<String>? fontFamilyFallback;
  static const colors = MaiColors.dark;

  void image(ui.Image image, Rect rect) => canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    rect,
    Paint()..filterQuality = FilterQuality.medium,
  );

  void cover(
    Rect rect,
    String title,
    ui.Image? image, {
    Radius radius = const Radius.circular(8),
    ColorFilter? filter,
  }) {
    if (filter != null) {
      canvas.saveLayer(rect, Paint()..colorFilter = filter);
    }
    try {
      _cover(rect, title, image, radius);
    } finally {
      if (filter != null) canvas.restore();
    }
  }

  void _cover(Rect rect, String title, ui.Image? image, Radius radius) {
    if (image == null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, radius),
        Paint()..color = colors.jacketFor(title),
      );
      if (title.characters.isNotEmpty) {
        text(
          title.characters.first,
          x: rect.center.dx,
          baseline: rect.center.dy + 11,
          size: 31,
          weight: FontWeight.w700,
          color: colors.jacketText,
          align: CanvasTextAlign.center,
        );
      }
      return;
    }
    // 不是正方形就取中間
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final source = Alignment.center.inscribe(
      Size.square(size.shortestSide),
      Offset.zero & size,
    );
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(rect, radius))
      ..drawImageRect(
        image,
        source,
        rect,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  /// 實心小標籤，回傳佔的範圍。
  Rect badge(
    String label, {
    required double left,
    required double centerY,
    required double size,
    required Color background,
    Color? foreground,
    bool pill = false,
  }) {
    final color = foreground ?? colors.onBadge;
    final padding = size * 0.4;
    final labelLayout = _layout(label, size, FontWeight.w700, color);
    final rect = Rect.fromLTWH(
      left,
      centerY - size * 0.71,
      labelLayout.width + padding * 2,
      size * 1.42,
    );
    labelLayout.dispose();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(size * (pill ? 0.71 : 0.3)),
      ),
      Paint()..color = background,
    );
    text(
      label,
      x: left + padding,
      // 大寫字母和數字的高度約 0.71em，這樣垂直置中
      baseline: centerY + size * 0.355,
      size: size,
      weight: FontWeight.w700,
      color: color,
    );
    return rect;
  }

  /// 畫一行字，回傳佔的範圍。用 baseline 對齊，中日文換到別的字型也不會上下跑。
  ///
  /// 超過 [maxWidth] 時，[ellipsis] 是結尾變「…」，否則縮小到放得下（數字不能截斷）。
  Rect text(
    String text, {
    required double x,
    required double baseline,
    required double size,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double maxWidth = double.infinity,
    bool ellipsis = false,
    CanvasTextAlign align = CanvasTextAlign.left,
  }) {
    final c = color ?? colors.text;
    var painter = _layout(text, size, weight, c, ellipsis ? maxWidth : null);
    if (painter.width > maxWidth) {
      final smaller = size * maxWidth / painter.width * 0.99;
      painter.dispose();
      painter = _layout(text, smaller, weight, c);
    }
    final offset = Offset(
      switch (align) {
        CanvasTextAlign.left => x,
        CanvasTextAlign.center => x - painter.width / 2,
        CanvasTextAlign.right => x - painter.width,
      },
      baseline -
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
    );
    painter.paint(canvas, offset);
    final rect = offset & painter.size;
    onText?.call((
      text: text,
      rect: rect,
      truncated: painter.didExceedMaxLines,
    ));
    painter.dispose();
    return rect;
  }

  TextPainter _layout(
    String text,
    double size,
    FontWeight weight,
    Color color, [
    double? ellipsisWidth,
  ]) => TextPainter(
    text: TextSpan(
      text: text,
      style: AppText.number.copyWith(
        // Android 的預設字型；沒有的字（中日文）由系統補
        fontFamily: 'Roboto',
        fontFamilyFallback: fontFamilyFallback,
        fontSize: size,
        fontWeight: weight,
        color: color,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    locale: maiLocale,
    maxLines: 1,
    ellipsis: ellipsisWidth == null ? null : '…',
  )..layout(maxWidth: ellipsisWidth ?? double.infinity);
}

enum CanvasTextAlign { left, center, right }
