import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/net/net_regions.dart';
import '../../domain/rating.dart';
import '../../widgets/chart_row.dart';
import '../image_rendering/image_canvas.dart';
import 'score_image_data.dart';
import 'score_image_layout.dart';

const scoreComboFrameColors = {
  ComboMark.fc: Color(0xff9bf6b1),
  ComboMark.fcPlus: Color(0xff1ba660),
  ComboMark.ap: Color(0xffffa4aa),
  ComboMark.apPlus: Color(0xffd7354b),
};

const scoreImageCjkFont = 'Noto Sans TC';

typedef ScoreImageData = ({
  ScoreImageRange range,
  Set<Difficulty> difficulties,
  NetRegion region,
  DateTime createdAt,
});

void paintScoreImage(
  Canvas canvas,
  ScoreImageData data,
  ScoreImageLayout layout,
  int pageIndex, {
  Map<String, ui.Image> covers = const {},
  void Function(CanvasImageText)? onText,
}) => _ScorePainter(canvas, onText).paint(data, layout, pageIndex, covers);

class _ScorePainter extends ImageCanvas {
  _ScorePainter(super.canvas, super.onText)
    : super(fontFamilyFallback: const [scoreImageCjkFont]);

  static const _colors = ImageCanvas.colors;
  static const _legendLeft = 638.0;
  static const _unplayedFrameOpacity = 0.5;
  static const _unplayedCover = ColorFilter.matrix([
    0.15,
    0.38,
    0.07,
    0,
    0,
    0.15,
    0.38,
    0.07,
    0,
    0,
    0.15,
    0.38,
    0.07,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  void paint(
    ScoreImageData data,
    ScoreImageLayout layout,
    int pageIndex,
    Map<String, ui.Image> covers,
  ) {
    final page = layout.pages[pageIndex];
    canvas.drawRect(
      Rect.fromLTWH(0, 0, scoreImageWidth.toDouble(), page.height.toDouble()),
      Paint()..color = _colors.bg,
    );
    final shownDifficulties = {
      for (final imagePage in layout.pages)
        for (final slice in imagePage.slices)
          for (var i = slice.start; i < slice.end; i++)
            slice.section.entries[i].chart.difficulty,
    };
    _header(data, pageIndex, layout.pages.length, shownDifficulties);
    for (final slice in page.slices) {
      _section(slice);
      for (var i = slice.start; i < slice.end; i++) {
        final position = i - slice.start;
        final step = layout.cellSize + scoreImageGap;
        final rect = Rect.fromLTWH(
          (scoreImageMargin + position % layout.columns * step).toDouble(),
          (slice.top +
                  scoreImageSectionHeight +
                  position ~/ layout.columns * step)
              .toDouble(),
          layout.cellSize.toDouble(),
          layout.cellSize.toDouble(),
        );
        final entry = slice.section.entries[i];
        _cell(rect, entry, covers[entry.chart.imageName]);
      }
    }
  }

  void _header(
    ScoreImageData data,
    int pageIndex,
    int count,
    Set<Difficulty> shownDifficulties,
  ) {
    const margin = scoreImageMargin * 1.0;
    const right = scoreImageWidth - margin;
    const left = margin + 22;
    const detailWidth = _legendLeft - left - 20;
    _panel(
      const Rect.fromLTRB(margin, margin, right, 146),
      _colors.surface,
      18,
    );
    // 沒有難度那一行時，標題垂直置中。
    final titleCenter = data.difficulties.isEmpty ? 87.0 : 68.0;
    final title = text(
      '成績圖',
      x: left,
      baseline: titleCenter + 13,
      size: 37,
      weight: FontWeight.w800,
    );
    final region = badge(
      data.region.label,
      left: title.right + 18,
      centerY: titleCenter,
      size: 25,
      background: _colors.accent,
      pill: true,
    );
    badge(
      '${scoreConstantLabel(data.range.from)}～${scoreConstantLabel(data.range.to)}',
      left: region.right + 10,
      centerY: titleCenter,
      size: 25,
      background: _colors.segmentSelected,
      foreground: _colors.text,
      pill: true,
    );
    if (count > 1) {
      text(
        '${pageIndex + 1}/$count',
        x: right - 22,
        baseline: 58,
        size: 20,
        color: _colors.textSecondary,
        align: CanvasTextAlign.right,
      );
    }
    if (data.difficulties.isNotEmpty) {
      text(
        scoreImageDifficulties
            .where(data.difficulties.contains)
            .map(difficultyShortLabel)
            .join('、'),
        x: left,
        baseline: 122,
        size: 18,
        maxWidth: detailWidth,
        color: _colors.textSecondary,
      );
    }
    _legendGroup(
      '難度（左框）',
      [
        for (final d in scoreImageDifficulties)
          if (shownDifficulties.contains(d))
            (difficultyShortLabel(d), _colors.difficulty(d)),
      ],
      left: _legendLeft,
      leftFrame: true,
    );
    _legendGroup(
      '狀態（右框）',
      [for (final e in scoreComboFrameColors.entries) (e.key.label, e.value)],
      left: 930,
      leftFrame: false,
    );
  }

  void _legendGroup(
    String title,
    List<(String, Color)> items, {
    required double left,
    required bool leftFrame,
  }) {
    const itemWidth = 54.0;
    const swatchSize = 26.0;
    text(
      title,
      x: left,
      baseline: 58,
      size: 18,
      weight: FontWeight.w700,
      color: _colors.textSecondary,
    );
    for (final (i, (label, color)) in items.indexed) {
      final x = left + (i + 0.5) * itemWidth;
      _frame(
        Rect.fromLTWH(x - swatchSize / 2, 69, swatchSize, swatchSize),
        left: leftFrame ? color : null,
        right: leftFrame ? null : color,
        radius: 6,
        stroke: 3,
      );
      text(
        label,
        x: x,
        baseline: 119,
        size: 18,
        weight: FontWeight.w700,
        maxWidth: itemWidth - 4,
        align: CanvasTextAlign.center,
      );
    }
  }

  void _section(ScoreImageSlice slice) {
    final section = slice.section;
    const left = scoreImageMargin * 1.0;
    const right = scoreImageWidth - left;
    final label = badge(
      '${scoreConstantLabel(section.constant)}${slice.start > 0 ? '（續）' : ''}',
      left: left,
      centerY: slice.top + 23,
      size: 25,
      background: _colors.accent,
      pill: true,
    );
    text(
      'SSS ${section.sss} · 遊玩 ${section.played} / ${section.total}',
      x: label.right + 16,
      baseline: slice.top + 31,
      size: 24,
      color: _colors.textSecondary,
      weight: FontWeight.w700,
    );
    final bar = Rect.fromLTRB(left, slice.top + 48, right, slice.top + 54);
    _panel(bar, _colors.border, 3);
    if (section.sss > 0) {
      _panel(
        Rect.fromLTWH(
          left,
          bar.top,
          bar.width * section.sss / section.total,
          bar.height,
        ),
        _colors.accent,
        3,
      );
    }
  }

  void _cell(Rect rect, ScoreImageEntry entry, ui.Image? jacket) {
    final record = entry.record;
    final difficulty = _colors.difficulty(entry.chart.difficulty);
    _frame(
      rect,
      left: record == null
          ? difficulty.withValues(alpha: _unplayedFrameOpacity)
          : difficulty,
      right: scoreComboFrameColors[record?.combo],
    );
    final inner = rect.deflate(scoreImageCoverInset);
    const coverRadius = Radius.circular(8);
    cover(
      inner,
      entry.chart.title,
      jacket,
      radius: coverRadius,
      filter: record == null ? _unplayedCover : null,
    );
    badge(
      entry.chart.type.label,
      left: inner.left + 3,
      centerY: inner.top + 13,
      size: 16,
      background: _colors.chartType(entry.chart.type),
    );
    if (record != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(inner, coverRadius),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(inner.center.dx, inner.bottom - 40),
            inner.bottomCenter,
            const [Colors.transparent, Color(0xad000000), Color(0xe6000000)],
            const [0, 0.4, 1],
          ),
      );
      text(
        scoreAchievementLabel(record.achievement),
        x: inner.center.dx,
        baseline: inner.bottom - 6,
        size: 22,
        weight: FontWeight.w800,
        maxWidth: inner.width - 4,
        align: CanvasTextAlign.center,
        color: Colors.white,
      );
    }
  }

  /// 沿同一個圓角外框畫兩半，切線落在上下邊的正中間。
  void _frame(
    Rect rect, {
    Color? left,
    Color? right,
    double radius = 12,
    double stroke = 4.5,
  }) {
    final outer = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final inner = RRect.fromRectAndRadius(
      rect.deflate(stroke),
      Radius.circular(radius - stroke),
    );
    final mid = rect.center.dx;
    for (final (color, clip) in [
      (left, Rect.fromLTRB(rect.left, rect.top, mid, rect.bottom)),
      (right, Rect.fromLTRB(mid, rect.top, rect.right, rect.bottom)),
    ]) {
      if (color == null) continue;
      canvas
        ..save()
        ..clipRect(clip, doAntiAlias: false)
        ..drawDRRect(outer, inner, Paint()..color = color)
        ..restore();
    }
  }

  void _panel(Rect rect, Color color, double radius) => canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(radius)),
    Paint()..color = color,
  );
}
