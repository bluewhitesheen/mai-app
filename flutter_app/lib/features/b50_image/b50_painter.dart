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

/// 圖片上的內容。
class B50ImageData {
  const B50ImageData({
    required this.playerName,
    required this.regionLabel,
    required this.b50,
    required this.createdAt,
    this.versionsByChartId = const {},
    this.icon,
    this.courseRank,
    this.ratingBase,
  });

  /// null 就不顯示名稱（使用者選擇隱藏，或沒有玩家資料）
  final String? playerName;

  /// 例如「國際版」
  final String regionLabel;
  final B50 b50;

  /// 目錄裡屬於新曲枠的譜面 id → 收錄版本。
  final Map<String, ChartVersion> versionsByChartId;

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
typedef B50ImageText = ({String text, Rect rect, bool truncated});

const _columns = 5;
const _oldRows = 7;
const _freshRows = 3;

const _margin = AppSpacing.xxl + AppSpacing.xl;
const _gap = AppSpacing.lg;
const _headerHeight = 104.0;
const _sectionHeight = 48.0;
const _cellHeight = 156.0;
const _versionHeight = AppSpacing.xxl;
const _versionGap = AppSpacing.xs;
const _versionSpace = _versionHeight + _versionGap;
const _cellWidth =
    (b50ImageWidth - _margin * 2 - _gap * (_columns - 1)) / _columns;

/// 封面解碼以鋪滿整格的寬度為準。
const b50CoverSize = _cellWidth;

const b50ImageGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomRight,
  colors: [Color(0xFFF4F0FC), Color(0xFFEBF3FD)],
);

const _ink = Color(0xFF201B2B);
const _secondary = Color(0xFF585465);
const _white = Color(0xFFFFFFFF);

double _gridHeight(int rows, double versionSpace) =>
    rows * (_cellHeight + versionSpace + _gap) - _gap;

/// 圖片的邏輯尺寸。輸出時放大 [b50ImageScale] 倍。
const b50ImageWidth = 1200.0;
final double b50ImageHeight =
    _margin * 2 +
    _headerHeight +
    _sectionHeight * 2 +
    _gridHeight(_freshRows, _versionSpace) +
    _gap +
    _gridHeight(_oldRows, 0);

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

class _B50Painter {
  _B50Painter(this._canvas, this._data, this._covers, this._onText);

  final Canvas _canvas;
  final B50ImageData _data;
  final Map<String, ui.Image> _covers;
  final void Function(B50ImageText)? _onText;

  static const _colors = MaiColors.dark;

  late final _freshVersions = {
    for (final version in _data.versionsByChartId.values)
      version.id: version.name,
  };
  late final _versionIds = _freshVersions.keys.toList()
    ..sort((a, b) => b.compareTo(a));

  void paint() {
    final bounds = Rect.fromLTWH(0, 0, b50ImageWidth, b50ImageHeight);
    _canvas.drawRect(
      bounds,
      Paint()..shader = b50ImageGradient.createShader(bounds),
    );
    _header(_margin);
    var top = _margin + _headerHeight;
    final b50 = _data.b50;
    for (final (title, records, rows, total, fresh) in [
      ('新曲 B15', b50.fresh, _freshRows, b50.newTotal, true),
      ('舊曲 B35', b50.old, _oldRows, b50.oldTotal, false),
    ]) {
      final versionSpace = fresh ? _versionSpace : 0.0;
      _section(top, title, formatB50Subtotal(total, records.length));
      top += _sectionHeight;
      for (var i = 0; i < rows * _columns; i++) {
        final rect = Rect.fromLTWH(
          _margin + i % _columns * (_cellWidth + _gap),
          top + i ~/ _columns * (_cellHeight + _gap + versionSpace),
          _cellWidth,
          _cellHeight,
        );
        if (i >= records.length) {
          _emptyCell(rect);
          continue;
        }
        final record = records[i];
        _cell(rect, i + 1, record);
        if ((fresh ? _data.versionsByChartId[record.chart.id] : null)
            case final version?) {
          _versionStrip(rect, version);
        }
      }
      top += _gridHeight(rows, versionSpace) + _gap;
    }
  }

  void _header(double top) {
    const right = b50ImageWidth - _margin;
    const textRight = right - 304;
    var left = _margin;
    if (_data.icon case final icon?) {
      const side = 68.0;
      final rect = Rect.fromLTWH(left, top + 4, side, side);
      _canvas
        ..save()
        ..clipRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(AppRadius.md)),
        );
      _image(icon, rect);
      _canvas.restore();
      left = rect.right + AppSpacing.xl;
    }
    final d = _data.createdAt;
    final date =
        '${d.year}/${_two(d.month)}/${_two(d.day)} '
        '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
    final versions = _versionIds
        .take(2)
        .toList()
        .reversed
        .map((id) => _freshVersions[id]!)
        .join(' / ');
    _text(
      '$date · ${_data.regionLabel}${versions.isEmpty ? '' : ' · 新曲 $versions'}',
      x: left,
      baseline: top + 18,
      size: 16,
      color: _secondary,
      maxWidth: textRight - left,
      ellipsis: true,
    );
    final course = _data.courseRank;
    final courseSize = course == null
        ? Size.zero
        : applyBoxFit(
            BoxFit.contain,
            Size(course.width.toDouble(), course.height.toDouble()),
            const Size(112, 34),
          ).destination;
    final name = _text(
      _data.playerName ?? 'B50',
      x: left,
      baseline: top + 70,
      size: 46,
      weight: FontWeight.w800,
      maxWidth: textRight - left - courseSize.width - AppSpacing.lg,
    );
    if (course != null) {
      _image(
        course,
        Offset(name.right + AppSpacing.lg, top + 54 - courseSize.height / 2) &
            courseSize,
      );
    }
    _total(top, right);
  }

  /// 總分：有官方的框就放進框裡，沒有就是大數字。
  void _total(double top, double right) {
    final plate = _data.ratingBase;
    final digits = RatingPlateLayout.digits(_data.b50.total);
    if (plate != null && digits != null) {
      const height = 78.0;
      final scale = height / RatingPlateLayout.size.height;
      final width = RatingPlateLayout.size.width * scale;
      final rect = Rect.fromLTWH(right - width, top + 7, width, height);
      _image(plate, rect);
      final size = RatingPlateLayout.digitSize * scale;
      for (final (digit, center) in digits) {
        _text(
          digit,
          x: rect.left + center.dx * scale,
          baseline: rect.top + center.dy * scale + size * 0.355,
          size: size,
          weight: FontWeight.w800,
          color: RatingPlateLayout.digitColor,
          align: _Align.center,
        );
      }
      return;
    }
    final total = _text(
      '${_data.b50.total}',
      x: right,
      baseline: top + 72,
      size: 59,
      weight: FontWeight.w800,
      color: _ink,
      align: _Align.right,
    );
    _text(
      'Rating',
      x: total.left - 16,
      baseline: top + 72,
      size: 24,
      color: _secondary,
      align: _Align.right,
    );
  }

  void _image(ui.Image image, Rect rect) => _canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    rect,
    Paint()..filterQuality = FilterQuality.medium,
  );

  void _section(double top, String title, String subtotal) {
    final baseline = top + 29;
    _text(
      title,
      x: _margin,
      baseline: baseline,
      size: 24,
      weight: FontWeight.w700,
    );
    _text(
      subtotal,
      x: b50ImageWidth - _margin,
      baseline: baseline,
      size: 18,
      color: _secondary,
      align: _Align.right,
    );
  }

  void _cell(Rect cell, int position, RatedRecord record) {
    final chart = record.chart;
    final difficulty = _colors.difficulty(chart.difficulty);
    final shape = RRect.fromRectAndRadius(
      cell,
      const Radius.circular(AppRadius.md),
    );
    _canvas
      ..save()
      ..clipRRect(shape);
    _cover(cell, chart);
    _canvas.drawRect(
      cell,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xA8000000), Color(0xF5000000)],
          stops: [0.36, 0.73, 1],
        ).createShader(cell),
    );

    final left = cell.left + AppSpacing.sm;
    final right = cell.right - AppSpacing.sm;
    _badge(
      '#$position',
      x: left,
      centerY: cell.top + 17,
      size: 13,
      background: const Color(0xC01B1923),
      foreground: _white,
    );
    final ratingBox = Rect.fromLTWH(cell.right - 64, cell.top, 64, 36);
    _canvas.drawRRect(
      RRect.fromRectAndCorners(
        ratingBox,
        bottomLeft: const Radius.circular(AppRadius.md),
      ),
      Paint()..color = difficulty,
    );
    _text(
      '${record.rating}',
      x: ratingBox.center.dx,
      baseline: ratingBox.center.dy + 8,
      size: 25,
      weight: FontWeight.w800,
      align: _Align.center,
      maxWidth: 54,
    );
    if (record.combo != ComboMark.none) {
      _badge(
        record.combo.label,
        x: right,
        centerY: ratingBox.bottom + 14,
        size: 12,
        background: switch (record.combo) {
          ComboMark.ap || ComboMark.apPlus => const Color(0xFF774700),
          _ => const Color(0xFF16682D),
        },
        foreground: _white,
        align: _Align.right,
      );
    }

    final baseline = cell.bottom - 29;
    final constant = _text(
      chart.constantLabel,
      x: left,
      baseline: baseline,
      size: 21,
      weight: FontWeight.w700,
      color: _white,
      maxWidth: 49,
    );
    final rank = _text(
      record.rank,
      x: right,
      baseline: baseline,
      size: 16,
      weight: FontWeight.w700,
      color: switch (record.rank) {
        'SSS+' || 'SSS' => const Color(0xFFFFDE76),
        'SS+' || 'SS' => const Color(0xFFFFAE78),
        _ => const Color(0xFFE2DBEE),
      },
      align: _Align.right,
    );
    if (chart.isConstantEstimated) {
      _text(
        estimatedConstantMark,
        x: left,
        baseline: baseline - 23,
        size: 12,
        color: _white,
      );
    }
    final achievementLeft = constant.right + AppSpacing.xs;
    _text(
      '${record.achievement.toStringAsFixed(4)}%',
      x: achievementLeft,
      baseline: baseline,
      size: 14,
      weight: FontWeight.w600,
      color: _white,
      maxWidth: rank.left - AppSpacing.xs - achievementLeft,
    );
    final type = _text(
      chart.type.label,
      x: right,
      baseline: cell.bottom - 10,
      size: 12,
      weight: FontWeight.w700,
      color: _white,
      align: _Align.right,
    );
    _text(
      chart.title,
      x: left,
      baseline: cell.bottom - 10,
      size: 14,
      weight: FontWeight.w700,
      color: _white,
      maxWidth: type.left - AppSpacing.sm - left,
      ellipsis: true,
    );
    _canvas
      ..restore()
      ..drawRRect(
        shape.deflate(1.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          // 淺紫等難度在淺底需要加深邊線。
          ..color = Color.lerp(difficulty, _ink, 0.23)!,
      );
  }

  void _versionStrip(Rect cell, ChartVersion version) {
    final current = version.id == _versionIds.first;
    final rect = Rect.fromLTWH(
      cell.left,
      cell.bottom + _versionGap,
      cell.width,
      _versionHeight,
    );
    _canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(AppRadius.sm)),
      Paint()
        ..color = current ? const Color(0xFFC6EED6) : const Color(0xFFF9D5E9),
    );
    _text(
      version.name,
      x: rect.center.dx,
      baseline: rect.center.dy + 4,
      size: 13,
      weight: FontWeight.w600,
      align: _Align.center,
      color: current ? const Color(0xFF14543D) : const Color(0xFF753052),
      maxWidth: rect.width - AppSpacing.xl,
      ellipsis: true,
    );
  }

  void _emptyCell(Rect cell) => _canvas.drawRRect(
    RRect.fromRectAndRadius(
      cell.deflate(1),
      const Radius.circular(AppRadius.md),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFD9D1E7),
  );

  void _cover(Rect rect, Chart chart) {
    final image = _covers[chart.imageName];
    if (image == null) {
      _canvas.drawRect(rect, Paint()..color = _colors.jacketFor(chart.title));
      if (chart.title.characters.isNotEmpty) {
        _text(
          chart.title.characters.first,
          x: rect.center.dx,
          baseline: rect.center.dy + 13,
          size: 38,
          weight: FontWeight.w700,
          color: _colors.jacketText,
          align: _Align.center,
        );
      }
      return;
    }
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final source = Alignment.center.inscribe(
      applyBoxFit(BoxFit.cover, size, rect.size).source,
      Offset.zero & size,
    );
    _canvas.drawImageRect(
      image,
      source,
      rect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _badge(
    String label, {
    required double x,
    required double centerY,
    required double size,
    required Color background,
    required Color foreground,
    _Align align = _Align.left,
  }) {
    final text = _layout(label, size, FontWeight.w700, foreground);
    final padding = size * 0.45;
    final width = text.width + padding * 2;
    text.dispose();
    final rect = Rect.fromCenter(
      center: Offset(
        x + (align == _Align.left ? width / 2 : -width / 2),
        centerY,
      ),
      width: width,
      height: size * 1.5,
    );
    _canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()..color = background,
    );
    _text(
      label,
      x: rect.center.dx,
      baseline: centerY + size * 0.355,
      size: size,
      weight: FontWeight.w700,
      color: foreground,
      align: _Align.center,
    );
  }

  /// 畫一行字，回傳佔的範圍。用 baseline 對齊，中日文換到別的字型也不會上下跑。
  ///
  /// 超過 [maxWidth] 時，[ellipsis] 是結尾變「…」，否則縮小到放得下（數字不能截斷）。
  Rect _text(
    String text, {
    required double x,
    required double baseline,
    required double size,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double maxWidth = double.infinity,
    bool ellipsis = false,
    _Align align = _Align.left,
  }) {
    final c = color ?? _ink;
    var painter = _layout(text, size, weight, c, ellipsis ? maxWidth : null);
    if (painter.width > maxWidth) {
      final smaller = size * maxWidth / painter.width * 0.99;
      painter.dispose();
      painter = _layout(text, smaller, weight, c);
    }
    final offset = Offset(
      switch (align) {
        _Align.left => x,
        _Align.center => x - painter.width / 2,
        _Align.right => x - painter.width,
      },
      baseline -
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
    );
    painter.paint(_canvas, offset);
    final rect = offset & painter.size;
    _onText?.call((
      text: text,
      rect: rect,
      truncated: painter.didExceedMaxLines,
    ));
    painter.dispose();
    return rect;
  }

  static TextPainter _layout(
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

enum _Align { left, center, right }

String _two(int n) => '$n'.padLeft(2, '0');
