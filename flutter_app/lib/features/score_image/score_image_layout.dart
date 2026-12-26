import 'dart:math' as math;

import 'score_image_data.dart';

const scoreImageWidth = 1200;
const scoreImagePixelLimit = 4096;
const scoreImageMaxPages = 3;
const scoreImageMargin = 28;
const scoreImageHeaderHeight = 158;
const scoreImageSectionHeight = 66;
const scoreImageGap = 8;
const scoreImageCoverInset = 6.0;

typedef ScoreImageSlice = ({
  ScoreImageSection section,
  int start,
  int end,
  int top,
});

typedef ScoreImagePage = ({int height, List<ScoreImageSlice> slices});

typedef ScoreImageLayout = ({
  int columns,
  double scale,
  int cellSize,
  List<ScoreImagePage> pages,
});

/// 每個切片包含區標題和至少一列。start 大於零表示續頁。
///
/// 先用高度上限決定欄數、倍率和張數，再找同樣張數排得下的最低高度，讓各張長度接近。
ScoreImageLayout? paginateScoreImage(List<ScoreImageSection> sections) {
  if (sections.isEmpty) return null;
  for (final (columns, scale) in [
    (10, 2.0),
    (10, 1.5),
    (10, 1.0),
    (12, 1.0),
    (14, 1.0),
  ]) {
    final cellSize =
        (scoreImageWidth -
            2 * scoreImageMargin -
            (columns - 1) * scoreImageGap) ~/
        columns;
    final limit = (scoreImagePixelLimit / scale).floor();
    var pages = _fillPages(
      sections,
      columns,
      cellSize,
      limit,
      scoreImageMaxPages,
    );
    if (pages == null) continue;
    if (pages.length > 1) {
      final count = pages.length;
      // 最低要放得下一列。續頁會多一個標題，高度和張數不保證單調，所以逐一試。
      final lowest =
          scoreImageHeaderHeight +
          scoreImageSectionHeight +
          cellSize +
          scoreImageGap +
          scoreImageMargin;
      for (var height = lowest; height < limit; height++) {
        final balanced = _fillPages(sections, columns, cellSize, height, count);
        if (balanced == null) continue;
        pages = balanced;
        break;
      }
    }
    return (columns: columns, scale: scale, cellSize: cellSize, pages: pages!);
  }
  return null;
}

/// 由上往下排，每張不超過 [maxHeight]；超過 [maxPages] 張是 null。
List<ScoreImagePage>? _fillPages(
  List<ScoreImageSection> sections,
  int columns,
  int cellSize,
  int maxHeight,
  int maxPages,
) {
  final rowHeight = cellSize + scoreImageGap;
  final pages = <ScoreImagePage>[];
  var slices = <ScoreImageSlice>[];
  var top = scoreImageHeaderHeight;
  for (final section in sections) {
    for (var start = 0; start < section.entries.length;) {
      final rows =
          (maxHeight - scoreImageMargin - top - scoreImageSectionHeight) ~/
          rowHeight;
      if (rows < 1) {
        pages.add((height: top + scoreImageMargin, slices: slices));
        if (pages.length == maxPages) return null;
        slices = [];
        top = scoreImageHeaderHeight;
        continue;
      }
      final end = math.min(start + rows * columns, section.entries.length);
      slices.add((section: section, start: start, end: end, top: top));
      top +=
          scoreImageSectionHeight +
          ((end - start + columns - 1) ~/ columns) * rowHeight;
      start = end;
    }
  }
  return pages..add((height: top + scoreImageMargin, slices: slices));
}
