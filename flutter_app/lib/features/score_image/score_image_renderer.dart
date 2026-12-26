import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/net/cover_store.dart';
import '../image_rendering/image_rendering.dart';
import 'score_image_data.dart';
import 'score_image_layout.dart';
import 'score_image_painter.dart';

/// 一次產圖的封面工作。略過下載後仍會檢查所有需要的本機封面。
class ScoreImageCoverLoader {
  final _stopWaiting = Completer<void>();
  CoverRequest? _request;
  bool _cancelled = false;

  void useCached() {
    if (_stopWaiting.isCompleted) return;
    _stopWaiting.complete();
    _request?.cancel();
  }

  void cancel() {
    _cancelled = true;
    useCached();
  }

  /// 回傳的圖由呼叫端 dispose。
  Future<Map<String, ui.Image>> load(
    Set<String> names,
    CoverStore store,
    double side, {
    required void Function(int done, bool cachedOnly) onProgress,
  }) async {
    final covers = <String, ui.Image>{};
    if (names.isEmpty) return covers;
    final triedFiles = <String, String>{};
    try {
      await store.cacheReady;
      for (final (index, name) in names.indexed) {
        if (_stopWaiting.isCompleted) break;
        onProgress(index, false);
        var file = store.cached(name);
        if (file == null) {
          final request = _request = store.request(name);
          file = await Future.any([
            request.file,
            _stopWaiting.future.then((_) => null),
          ]);
          _request = null;
        }
        if (_cancelled || file == null) continue;
        triedFiles[name] = file.path;
        final image = await decodeImageCover(file, side);
        if (image != null) covers[name] = image;
      }
      if (_stopWaiting.isCompleted && !_cancelled) {
        for (final (index, name) in names.indexed) {
          if (_cancelled) break;
          onProgress(index, true);
          final file = store.cached(name);
          if (file == null ||
              covers.containsKey(name) ||
              triedFiles[name] == file.path) {
            continue;
          }
          final image = await decodeImageCover(file, side);
          if (image != null) covers[name] = image;
        }
      }
      return covers;
    } catch (_) {
      for (final image in covers.values) {
        image.dispose();
      }
      rethrow;
    }
  }
}

typedef ScoreImageRenderer = Future<Uint8List> Function(
  ScoreImageData data,
  ScoreImageLayout layout,
  int pageIndex,
  Map<String, ui.Image> covers,
);

final scoreImageRendererProvider = Provider<ScoreImageRenderer>(
  (ref) => renderScoreImagePage,
);

Future<Uint8List> renderScoreImagePage(
  ScoreImageData data,
  ScoreImageLayout layout,
  int pageIndex,
  Map<String, ui.Image> covers,
) => renderCanvasPng(
  width: scoreImageWidth.toDouble(),
  height: layout.pages[pageIndex].height.toDouble(),
  scale: layout.scale,
  paint: (canvas) =>
      paintScoreImage(canvas, data, layout, pageIndex, covers: covers),
);

String scoreImageFileName(ScoreImageData data, int pageIndex, int pageCount) {
  String two(int value) => '$value'.padLeft(2, '0');
  final date = data.createdAt;
  final from = scoreConstantLabel(data.range.from);
  final to = scoreConstantLabel(data.range.to);
  final page = pageCount > 1 ? '_${pageIndex + 1}' : '';
  return 'mai-app_score_$from-${to}_${data.region.name}_'
      '${date.year}${two(date.month)}${two(date.day)}_'
      '${two(date.hour)}${two(date.minute)}${two(date.second)}$page.png';
}
