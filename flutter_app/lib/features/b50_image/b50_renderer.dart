/// 產生 B50 圖片：等封面、離屏畫圖、轉成 PNG（T23）。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/net/cover_store.dart';
import '../../data/net/net_regions.dart';
import 'b50_painter.dart';

/// 沒下載過的封面會先下載（一次一張）。缺少或無法解碼的不列入結果，由呼叫端畫色塊。
/// 回傳的圖由呼叫端 dispose。
///
/// 每張開始前呼叫 [onProgress]（從 0 起算）；[isCancelled] 回 true 就不再往下。
Future<Map<String, ui.Image>> loadB50Covers(
  Set<String> imageNames,
  CoverStore store, {
  void Function(int index)? onProgress,
  bool Function()? isCancelled,
}) async {
  final covers = <String, ui.Image>{};
  // 避免同時解碼多張原圖，拉高記憶體尖峰。
  for (final (i, name) in imageNames.indexed) {
    if (isCancelled?.call() ?? false) break;
    onProgress?.call(i);
    final file = store.cached(name) ?? await store.request(name).file;
    final image = file == null ? null : await _decodeCover(file);
    if (image != null) covers[name] = image;
  }
  return covers;
}

Future<ui.Image?> _decodeCover(File file) async {
  const side = b50CoverSize * b50ImageScale;
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      file.readAsBytesSync(),
    );
    // buffer 由它 dispose
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = side / (width < height ? width : height);
        return scale >= 1
            ? const ui.TargetImageSize()
            : ui.TargetImageSize(
                width: (width * scale).round(),
                height: (height * scale).round(),
              );
      },
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } catch (e) {
    debugPrint('[b50] cannot decode cover: ${e.runtimeType}');
    return null;
  }
}

/// 解碼存在本機的官方圖片；沒有或不能解碼是 null。由呼叫端 dispose。
Future<ui.Image?> decodePlayerImage(Uint8List? png) async {
  if (png == null) return null;
  try {
    final codec = await ui.instantiateImageCodec(png);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } catch (e) {
    debugPrint('[b50] cannot decode player image: ${e.runtimeType}');
    return null;
  }
}

/// 產生 PNG 的函式（[renderB50Png]）。測試會換成假的。
final b50RendererProvider =
    Provider<Future<Uint8List> Function(B50ImageData, Map<String, ui.Image>)>(
      (ref) => renderB50Png,
    );

/// 畫好並轉成 PNG。[covers] 在這個函式回傳 Future 之後就可以 dispose。
Future<Uint8List> renderB50Png(
  B50ImageData data,
  Map<String, ui.Image> covers,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(b50ImageScale);
  paintB50Image(canvas, data, covers: covers);
  final picture = recorder.endRecording();
  final ui.Image image;
  try {
    image = await picture.toImage(
      (b50ImageWidth * b50ImageScale).round(),
      (b50ImageHeight * b50ImageScale).round(),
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

/// 例如 `mai-app_B50_intl_20261224_153045.png`。不放玩家名稱：分享出去時對方看得到檔名。
String b50ImageFileName(NetRegion region, DateTime createdAt) {
  String two(int n) => '$n'.padLeft(2, '0');
  final t = createdAt;
  return 'mai-app_B50_${region.name}_'
      '${t.year}${two(t.month)}${two(t.day)}_'
      '${two(t.hour)}${two(t.minute)}${two(t.second)}.png';
}
