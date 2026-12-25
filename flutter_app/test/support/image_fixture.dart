import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// 1x1 的 PNG
Uint8List samplePng() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

/// 1x1 的 WebP
Uint8List sampleWebp() =>
    base64Decode('UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA');

class TestImageBundle extends CachingAssetBundle {
  TestImageBundle(this.read);

  final Future<ByteData> Function(String key) read;

  @override
  Future<ByteData> load(String key) async => read(key);
}

Future<ByteData> largeTestImage({int side = 300}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xff336699), ui.BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  picture.dispose();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!;
  } finally {
    image.dispose();
  }
}
