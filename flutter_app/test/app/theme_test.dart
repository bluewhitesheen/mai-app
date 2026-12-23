import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('深色 theme 掛上 MaiColors，底色和原型一致', () {
    final theme = buildMaiTheme();
    expect(theme.brightness, Brightness.dark);
    expect(theme.extension<MaiColors>(), same(MaiColors.dark));
    expect(theme.scaffoldBackgroundColor, const Color(0xFF141533));
    expect(theme.colorScheme.primary, const Color(0xFFFF7AB8));
  });

  test('DX/STD、難度、熱力圖的對應', () {
    const c = MaiColors.dark;
    expect(c.chartType(ChartType.dx), const Color(0xFFF5A04A));
    expect(c.chartType(ChartType.std), const Color(0xFF6AA8FF));
    expect(c.difficulty(Difficulty.reMaster), const Color(0xFFE3C8FF));
    expect(c.heat, hasLength(5));
    expect(c.heatLevel(-1), c.heat.first);
    expect(c.heatLevel(9), c.heat.last);
  });

  test('lerp 兩端各回到自己', () {
    final other = MaiColors.dark.copyWith(accent: const Color(0xFF000000));
    expect(MaiColors.dark.lerp(other, 0).accent, MaiColors.dark.accent);
    expect(MaiColors.dark.lerp(other, 1).accent, const Color(0xFF000000));
  });

  testWidgets('MaiColors.of 從 context 拿得到', (tester) async {
    late MaiColors got;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMaiTheme(),
        home: Builder(
          builder: (context) {
            got = MaiColors.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(got, same(MaiColors.dark));
  });
}
