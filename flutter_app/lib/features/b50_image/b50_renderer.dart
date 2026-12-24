/// 產生 B50 圖片：等封面、離屏畫圖、轉成 PNG（T23）。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/net/net_regions.dart';
import '../../data/ota/cover_store.dart';
import 'b50_painter.dart';

/// 最多等封面多久
const b50CoverTimeout = Duration(seconds: 10);

/// 拿 [imageNames] 的封面並解碼，最多等 [timeout]。拿不到、壞掉或來不及的不在
/// 回傳的 Map 裡，由呼叫端畫色塊。不丟例外。
///
/// 封面停用時 [CoverStore] 會馬上回答沒有，不會等。[isWanted] 變成 false（頁面
/// 關掉了）之後，還沒開始下載的就不下載。
///
/// 回傳的圖由呼叫端 dispose。
Future<Map<String, ui.Image>> loadB50Covers(
  CoverStore store,
  Set<String> imageNames, {
  Duration timeout = b50CoverTimeout,
  bool Function()? isWanted,
}) async {
  final covers = <String, ui.Image>{};
  var waiting = true;
  Future<void> load(String name) async {
    final file = await store.fileOf(
      name,
      isWanted: () => waiting && (isWanted?.call() ?? true),
    );
    if (file == null || !waiting) return;
    final image = await _decode(file);
    if (image == null) return;
    if (waiting) {
      covers[name] = image;
    } else {
      image.dispose();
    }
  }

  await Future.wait(imageNames.map(load)).timeout(timeout, onTimeout: () => []);
  waiting = false;
  return covers;
}

/// 解碼成圖上實際的大小，壞掉的檔案是 null。
Future<ui.Image?> _decode(File file) async {
  const side = b50CoverSize * b50ImageScale;
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      await file.readAsBytes(),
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
