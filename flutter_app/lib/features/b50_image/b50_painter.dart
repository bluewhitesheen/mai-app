/// B50 圖片的版面（T23）：固定尺寸，直接畫在 [Canvas] 上。
///
/// 不用 widget：這樣沒有 `MediaQuery`、`Theme`、粗體文字之類的東西會影響結果，
/// 螢幕寬度、字級都無關，封面也是解碼好才傳進來的，不會畫出空白。
library;

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../domain/rating_view.dart';
import '../../widgets/chart_row.dart';
import '../../widgets/rating_plate.dart';
import '../image_rendering/image_canvas.dart';

/// 圖片上的內容。
class B50ImageData {
  const B50ImageData({
    required this.playerName,
    required this.regionLabel,
    required this.b50,
    required this.createdAt,
    this.icon,
    this.courseRank,
    this.ratingBase,
  });

  /// null 就不顯示名稱（使用者選擇隱藏，或沒有玩家資料）
  final String? playerName;

  /// 例如「國際版」
  final String regionLabel;
  final B50 b50;

  /// 產生日期
  final DateTime createdAt;

  /// 官方的大頭貼、段位、Rating 框，解碼好的；null 就不畫。由呼叫端 dispose。
  final ui.Image? icon;
  final ui.Image? courseRank;
  final ui.Image? ratingBase;

  /// 圖上會用到的封面檔名
  Set<String> get imageNames => {
    for (final r in [...b50.old, ...b50.fresh]) ?r.chart.imageName,
  };
}

/// 圖片上的一段文字，測試用。[truncated] 是放不下、結尾變成「…」。
typedef B50ImageText = CanvasImageText;

const _columns = 5;
const _oldRows = 7;
const _freshRows = 3;

const _margin = 30.0;
const _gap = 10.0;
const _headerHeight = 150.0;
const _sectionHeight = 56.0;
const _cellHeight = 150.0;
const _cellWidth =
    (b50ImageWidth - _margin * 2 - _gap * (_columns - 1)) / _columns;

/// 封面的邊長
const b50CoverSize = 80.0;

double _gridHeight(int rows) => rows * (_cellHeight + _gap) - _gap;

/// 圖片的邏輯尺寸。輸出時放大 [b50ImageScale] 倍。
const b50ImageWidth = 1200.0;
final double b50ImageHeight =
    _margin +
    _headerHeight +
    _sectionHeight +
    _gridHeight(_oldRows) +
    _sectionHeight +
    _gridHeight(_freshRows) +
    _margin;

/// 輸出 2400 像素寬，在手機上放大看還是清楚。高度不能超過 4096：有些手機的
/// GPU 畫不出更大的圖。
const b50ImageScale = 2.0;

/// 把整張圖畫在 (0, 0) 到 ([b50ImageWidth], [b50ImageHeight])。
///
/// [covers] 是封面檔名 → 解碼好的圖，沒有的畫色塊。[onText] 會收到畫上去的每段文字。
void paintB50Image(
  Canvas canvas,
  B50ImageData data, {
  Map<String, ui.Image> covers = const {},
  void Function(B50ImageText)? onText,
}) => _B50Painter(canvas, data, covers, onText).paint();

class _B50Painter extends ImageCanvas {
  _B50Painter(
    Canvas canvas,
    this._data,
    this._covers,
    void Function(B50ImageText)? onText,
  ) : super(canvas, onText);

  final B50ImageData _data;
  final Map<String, ui.Image> _covers;

  static const _colors = MaiColors.dark;

  void paint() {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, b50ImageWidth, b50ImageHeight),
      Paint()..color = _colors.bg,
    );
    var top = _margin;
    _header(top);
    top += _headerHeight;
    final b50 = _data.b50;
    for (final (title, records, rows, total) in [
      ('新曲 B15', b50.fresh, _freshRows, b50.newTotal),
      ('舊曲 B35', b50.old, _oldRows, b50.oldTotal),
    ]) {
      _section(top, title, formatB50Subtotal(total, records.length));
      top += _sectionHeight;
      for (var i = 0; i < rows * _columns; i++) {
        final rect = Rect.fromLTWH(
          _margin + i % _columns * (_cellWidth + _gap),
          top + i ~/ _columns * (_cellHeight + _gap),
          _cellWidth,
          _cellHeight,
        );
        if (i < records.length) {
          _cell(rect, i + 1, records[i]);
        } else {
          _emptyCell(rect);
        }
      }
      top += _gridHeight(rows);
    }
  }

  void _header(double top) {
    final panel = Rect.fromLTWH(
      _margin,
      top,
      b50ImageWidth - _margin * 2,
      _headerHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(panel, const Radius.circular(18)),
      Paint()..color = _colors.surface,
    );
    var left = panel.left + 28;
    if (_data.icon case final icon?) {
      const side = 114.0;
      final rect = Rect.fromLTWH(panel.left + 18, top + 18, side, side);
      canvas
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(14)));
      image(icon, rect);
      canvas.restore();
      left = rect.right + 22;
    }
    text(
      _data.playerName ?? 'B50',
      x: left,
      baseline: top + 70,
      size: 46,
      weight: FontWeight.w800,
      maxWidth: 600,
    );
    final region = badge(
      _data.regionLabel,
      left: left,
      centerY: top + 111,
      size: 20,
      background: _colors.segmentSelected,
      foreground: _colors.text,
    );
    final d = _data.createdAt;
    final date = text(
      '${d.year}/${_two(d.month)}/${_two(d.day)} 產生',
      x: region.right + 14,
      baseline: top + 118,
      size: 20,
      color: _colors.textSecondary,
    );

    if (_data.courseRank case final course?) {
      const height = 44.0;
      image(
        course,
        Rect.fromLTWH(
          date.right + 16,
          top + 111 - height / 2,
          height * course.width / course.height,
          height,
        ),
      );
    }

    _total(top, panel.right - 28);
  }

  /// 總分：有官方的框就放進框裡，沒有就是大數字。
  void _total(double top, double right) {
    final plate = _data.ratingBase;
    final digits = RatingPlateLayout.digits(_data.b50.total);
    if (plate != null && digits != null) {
      const height = 84.0;
      final scale = height / RatingPlateLayout.size.height;
      final width = RatingPlateLayout.size.width * scale;
      final rect = Rect.fromLTWH(
        right - width,
        top + (_headerHeight - height) / 2,
        width,
        height,
      );
      image(plate, rect);
      final size = RatingPlateLayout.digitSize * scale;
      for (final (digit, center) in digits) {
        text(
          digit,
          x: rect.left + center.dx * scale,
          baseline: rect.top + center.dy * scale + size * 0.355,
          size: size,
          weight: FontWeight.w800,
          color: RatingPlateLayout.digitColor,
          align: CanvasTextAlign.center,
        );
      }
      return;
    }
    final total = text(
      '${_data.b50.total}',
      x: right,
      baseline: top + 101,
      size: 72,
      weight: FontWeight.w800,
      color: _colors.accent,
      align: CanvasTextAlign.right,
    );
    text(
      'Rating',
      x: total.left - 16,
      baseline: top + 101,
      size: 24,
      color: _colors.textSecondary,
      align: CanvasTextAlign.right,
    );
  }

  void _section(double top, String title, String subtotal) {
    final baseline = top + 39;
    text(
      title,
      x: _margin + 4,
      baseline: baseline,
      size: 24,
      weight: FontWeight.w700,
    );
    text(
      subtotal,
      x: b50ImageWidth - _margin - 4,
      baseline: baseline,
      size: 18,
      color: _colors.textSecondary,
      align: CanvasTextAlign.right,
    );
  }

  void _cell(Rect cell, int position, RatedRecord record) {
    final chart = record.chart;
    final difficulty = _colors.difficulty(chart.difficulty);
    final shape = RRect.fromRectAndRadius(cell, const Radius.circular(12));
    canvas
      ..save()
      ..clipRRect(shape)
      ..drawRect(cell, Paint()..color = _colors.surface)
      ..drawRect(
        Rect.fromLTWH(cell.left, cell.top, 5, cell.height),
        Paint()..color = difficulty,
      )
      ..restore();

    final left = cell.left + 14;
    final right = cell.right - 10;
    text(
      chart.title,
      x: left,
      baseline: cell.top + 25,
      size: 17,
      weight: FontWeight.w700,
      maxWidth: right - left,
      ellipsis: true,
    );

    final jacket = Rect.fromLTWH(
      left,
      cell.top + 36,
      b50CoverSize,
      b50CoverSize,
    );
    cover(jacket, chart.title, _covers[chart.imageName]);

    final x = jacket.right + 11;
    text(
      '${record.rating}',
      x: x,
      baseline: cell.top + 65,
      size: 36,
      weight: FontWeight.w800,
      maxWidth: right - x,
    );
    text(
      '${record.achievement.toStringAsFixed(4)}%',
      x: x,
      baseline: cell.top + 90,
      size: 19,
      weight: FontWeight.w600,
      maxWidth: right - x,
    );
    final rank = text(
      record.rank,
      x: x,
      baseline: cell.top + 114,
      size: 18,
      weight: FontWeight.w800,
      color: _colors.accent,
    );
    if (record.combo != ComboMark.none) {
      badge(
        record.combo.label,
        left: rank.right + 7,
        centerY: cell.top + 107.5,
        size: 14,
        background: switch (record.combo) {
          ComboMark.ap || ComboMark.apPlus => _colors.advanced,
          _ => _colors.positive,
        },
      );
    }

    final bottom = cell.bottom - 17;
    final type = badge(
      chart.type.label,
      left: left,
      centerY: bottom,
      size: 14,
      background: _colors.chartType(chart.type),
    );
    final constant = badge(
      '${difficultyShortLabel(chart.difficulty)} ${chart.constantLabel}',
      left: type.right + 5,
      centerY: bottom,
      size: 14,
      background: difficulty,
    );
    if (chart.isConstantEstimated) {
      text(
        estimatedConstantMark,
        x: constant.right + 5,
        baseline: bottom + 5,
        size: 14,
        color: _colors.textSecondary,
      );
    }
    text(
      '#$position',
      x: right,
      baseline: bottom + 5,
      size: 15,
      weight: FontWeight.w600,
      color: _colors.textMuted,
      align: CanvasTextAlign.right,
    );
  }

  void _emptyCell(Rect cell) => canvas.drawRRect(
    RRect.fromRectAndRadius(cell.deflate(1), const Radius.circular(12)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = _colors.border,
  );
}

String _two(int n) => '$n'.padLeft(2, '0');
