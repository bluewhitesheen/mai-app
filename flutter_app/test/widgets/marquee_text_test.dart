import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/widgets/marquee_text.dart';
import 'package:material_ui/material_ui.dart';

const _long = 'とても長い称号とても長い称号とても長い称号';

Widget _wrap(String text, {bool disableAnimations = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Center(
      child: SizedBox(
        width: 100,
        child: MarqueeText(text, style: const TextStyle(fontSize: 10)),
      ),
    ),
  ),
);

void main() {
  testWidgets('放得下：不動', (tester) async {
    await tester.pumpWidget(_wrap('短い'));
    await tester.pumpAndSettle();
    expect(find.text('短い'), findsOneWidget);
  });

  testWidgets('放不下：先停 2 秒再往左捲，一圈後回到開頭', (tester) async {
    await tester.pumpWidget(_wrap(_long));
    double left() => tester.getTopLeft(find.text(_long).first).dx;
    final width = tester.getSize(find.text(_long).first).width;
    expect(width, greaterThan(100));
    final start = left();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(left(), start);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(left(), closeTo(start - 30, 1));
    // 一圈：停 2 秒＋捲完整句和間隔
    final loop = 2 + (width + 40) / 30;
    await tester.pump(
      Duration(milliseconds: ((loop - 3) * 1000 + 500).round()),
    );
    expect(left(), closeTo(start, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('系統關掉動畫：不捲', (tester) async {
    await tester.pumpWidget(_wrap(_long, disableAnimations: true));
    await tester.pumpAndSettle();
    expect(find.text(_long), findsOneWidget);
  });
}
