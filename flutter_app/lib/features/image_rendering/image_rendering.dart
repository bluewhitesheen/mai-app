import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// 依封面格子的像素大小縮圖。回傳的圖由呼叫端 dispose。
Future<ui.Image?> decodeImageCover(File file, double side) async {
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try {
    buffer = await ui.ImmutableBuffer.fromUint8List(file.readAsBytesSync());
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    final scale = side / math.min(descriptor.width, descriptor.height);
    codec = await descriptor.instantiateCodec(
      targetWidth: scale < 1 ? (descriptor.width * scale).round() : null,
      targetHeight: scale < 1 ? (descriptor.height * scale).round() : null,
    );
    return (await codec.getNextFrame()).image;
  } catch (e) {
    debugPrint('[image] cannot decode cover: ${e.runtimeType}');
    return null;
  } finally {
    codec?.dispose();
    descriptor?.dispose();
    buffer?.dispose();
  }
}

/// 把邏輯尺寸放大後離屏畫成 PNG。
Future<Uint8List> renderCanvasPng({
  required double width,
  required double height,
  required double scale,
  required void Function(ui.Canvas) paint,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(scale);
  try {
    paint(canvas);
  } catch (_) {
    recorder.endRecording().dispose();
    rethrow;
  }
  final picture = recorder.endRecording();
  final ui.Image image;
  try {
    image = await picture.toImage(
      (width * scale).round(),
      (height * scale).round(),
    );
  } finally {
    picture.dispose();
  }
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) throw StateError('PNG encoding failed');
    return Uint8List.sublistView(png);
  } finally {
    image.dispose();
  }
}
