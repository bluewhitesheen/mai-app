import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/features/score_image/score_image_viewer.dart';
import 'package:material_ui/material_ui.dart';

import '../support/image_fixture.dart';

void main() {
  double scaleOf(WidgetTester tester) => tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
      .transformationController!
      .value
      .getMaxScaleOnAxis();

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: ScoreImageViewer(
        images: [for (var i = 0; i < 3; i++) MemoryImage(samplePng())],
        initialIndex: 1,
      ),
    ),
  );

  Future<void> doubleTap(WidgetTester tester) async {
    final at = tester.getCenter(find.byType(PageView));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
  }

  testWidgets('從點的那張開始；點兩下放大時不換頁，還原後可以換頁', (tester) async {
    await open(tester);
    expect(find.text('2/3'), findsOneWidget);

    await doubleTap(tester);
    expect(scaleOf(tester), closeTo(3, 0.01));
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);

    await doubleTap(tester);
    expect(scaleOf(tester), closeTo(1, 0.01));
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
  });

  testWidgets('雙指往外拉會放大，不會換頁', (tester) async {
    await open(tester);
    final center = tester.getCenter(find.byType(PageView));
    final a = await tester.startGesture(center - const Offset(30, 0));
    final b = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-20, 0));
      await b.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(scaleOf(tester), greaterThan(1.5));
    expect(find.text('2/3'), findsOneWidget);
  });
}
