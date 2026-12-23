import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/real_fonts.dart';
import '../support/app_overrides.dart';
import '../support/mock_screens.dart';

/// ChartRow 的達成率說明和右欄小字（評價／FC）會不會被截斷。
/// 用真的 Roboto 排版，寬度才接近手機上的樣子。

const _chart = Chart(
  id: 'c8',
  title: '偉大なる悪魔は実は大天使パトラ',
  type: ChartType.dx,
  difficulty: Difficulty.master,
  constant: 13.8,
  isNew: false,
);

Widget _wrap(Widget child, {double scale = 1.0}) => withTestProviders(
  MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: c!,
    ),
    home: child,
  ),
);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

RenderParagraph _paragraph(WidgetTester tester, Finder f) =>
    tester.renderObject<RenderParagraph>(f);

/// 畫面上每個 ChartRow 的說明和右欄小字都完整（沒有「…」、沒被裁掉）。
/// 回傳檢查了幾列。
int _expectRowTextsComplete(WidgetTester tester) {
  final rows = find.byType(ChartRow);
  var count = 0;
  for (final element in rows.evaluate()) {
    final r = element.widget as ChartRow;
    final rowRect = tester.getRect(find.byWidget(r));
    for (final text in [r.detail, ?r.sub]) {
      final f = find.descendant(
        of: find.byWidget(r),
        matching: find.text(text),
      );
      expect(
        _paragraph(tester, f).didExceedMaxLines,
        isFalse,
        reason: '${r.chart.title}：$text',
      );
      final rect = tester.getRect(f);
      expect(
        rect.right,
        lessThanOrEqualTo(rowRect.right + 0.01),
        reason: '${r.chart.title}：$text',
      );
    }
    count++;
  }
  return count;
}

void main() {
  setUpAll(loadRoboto);

  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (320.0, 1.3)]) {
    testWidgets('ChartRow $width 寬、字級 $scale 倍：達成率和評價都完整', (tester) async {
      await _setSize(tester, Size(width, 640));
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: Column(
              children: [
                ChartRow(
                  chart: _chart,
                  index: 35,
                  detail: '100.5113%',
                  value: '310',
                  sub: 'SSS+',
                ),
                ChartRow(
                  chart: _chart,
                  detail: '100.5113%',
                  value: '13.8',
                  sub: 'SSS+ · FC+',
                ),
              ],
            ),
          ),
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_expectRowTextsComplete(tester), 2);
    });
  }

  testWidgets('ChartRow 說明在徽章右邊放不下時換到下一行、從最左邊開始', (tester) async {
    await _setSize(tester, const Size(300, 640));
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: ChartRow(
            chart: _chart,
            index: 35,
            detail: '100.5113%',
            value: '310',
            sub: 'SSS+ · FC',
          ),
        ),
        scale: 1.5,
      ),
    );
    expect(tester.takeException(), isNull);
    final badge = tester.getRect(find.text('MAS 13.8'));
    final dx = tester.getRect(find.text('DX'));
    final detail = tester.getRect(find.text('100.5113%'));
    expect(detail.top, greaterThanOrEqualTo(badge.bottom));
    expect(detail.left, closeTo(dx.left, 6));
    expect(
      _paragraph(tester, find.text('100.5113%')).didExceedMaxLines,
      isFalse,
    );
  });

  testWidgets('ChartRow 寬度夠時說明留在徽章右邊（不換行）', (tester) async {
    await _setSize(tester, const Size(400, 640));
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: ChartRow(
            chart: _chart,
            detail: '100.5113%',
            value: '13.8',
            sub: 'SSS+ · FC',
          ),
        ),
      ),
    );
    final badge = tester.getRect(find.text('MAS 13.8'));
    final detail = tester.getRect(find.text('100.5113%'));
    expect(detail.left, greaterThan(badge.right));
    expect(detail.center.dy, closeTo(badge.center.dy, 1));
    // 確認真的用了 Roboto：FlutterTest 字型 9 個字 × 13px = 117px 寬。
    expect(detail.width, lessThan(90));
  });

  for (final (name, screen) in [
    ('歌曲頁', mockSongsScreen() as Widget),
    ('Rating 頁', mockRatingScreen()),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('$name 360x640、字級 $scale 倍：每列達成率和評價都看得到', (tester) async {
        await _setSize(tester, const Size(360, 640));
        await tester.pumpWidget(_wrap(screen, scale: scale));
        final scrollable = find.byType(Scrollable).first;
        var checked = 0;
        for (var i = 0; i < 12; i++) {
          checked += _expectRowTextsComplete(tester);
          await tester.drag(scrollable, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(checked, greaterThan(10));
      });
    }
  }
}
