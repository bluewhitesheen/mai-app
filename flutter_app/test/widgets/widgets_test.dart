import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// 用 app 的 theme 包起來，寬度可以指定。
Widget _wrap(Widget child, {double? width}) => MaterialApp(
  theme: buildMaiTheme(),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, child: child),
    ),
  ),
);

const _longChart = Chart(
  id: 'c8',
  title: '偉大なる悪魔は実は大天使パトラ',
  type: ChartType.dx,
  difficulty: Difficulty.master,
  constant: 13.8,
  isNew: false,
);

void main() {
  testWidgets('AppCard 用 theme 的 surface 和外框', (tester) async {
    await tester.pumpWidget(
      _wrap(const AppCard(children: [Text('內容一'), Text('內容二')])),
    );
    expect(find.text('內容一'), findsOneWidget);
    expect(find.text('內容二'), findsOneWidget);
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(AppCard),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final deco = box.decoration as BoxDecoration;
    expect(deco.color, MaiColors.dark.surface);
    expect((deco.border! as Border).top.color, MaiColors.dark.border);
  });

  testWidgets('Pill 兩種 tone 的顏色', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            Pill(label: '12 首'),
            Pill(label: '新紀錄 3', tone: PillTone.positive),
          ],
        ),
      ),
    );
    Color? textColor(String s) =>
        tester.widget<Text>(find.text(s)).style?.color;
    expect(textColor('12 首'), MaiColors.dark.textSecondary);
    expect(textColor('新紀錄 3'), MaiColors.dark.positive);
  });

  testWidgets('Segmented 點選會回呼選到的值，選中的用 segmentSelected', (tester) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      _wrap(
        Segmented<String>(
          value: 'old',
          onChanged: tapped.add,
          options: const [
            SegmentOption('old', '舊曲 35'),
            SegmentOption('new', '新曲 15'),
            SegmentOption('all', '全部'),
          ],
        ),
        width: 360,
      ),
    );

    await tester.tap(find.text('新曲 15'));
    await tester.tap(find.text('全部'));
    await tester.tap(find.text('舊曲 35'));
    expect(tapped, ['new', 'all', 'old']);

    Color? segmentColor(String label) => tester
        .widget<Material>(
          find
              .ancestor(of: find.text(label), matching: find.byType(Material))
              .first,
        )
        .color;
    expect(segmentColor('舊曲 35'), MaiColors.dark.segmentSelected);
    expect(segmentColor('全部'), Colors.transparent);
    expect(
      tester.getSemantics(find.text('舊曲 35')),
      isSemantics(isSelected: true, isButton: true),
    );
  });

  testWidgets('Jacket 顯示首字，顏色依曲名固定', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Row(
          children: [
            Jacket(title: 'マツヨイナイトバグ'),
            Jacket(title: 'Arty Party', size: 64),
          ],
        ),
      ),
    );
    expect(find.text('マ'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(tester.getSize(find.byType(Jacket).last), const Size(64, 64));
    expect(
      MaiColors.dark.jacketFor('Arty Party'),
      MaiColors.dark.jacketFor('Arty Party'),
    );
    expect(MaiColors.dark.jacket, contains(MaiColors.dark.jacketFor('CHAOS')));
  });

  testWidgets('ChartRow 顯示曲名、徽章、數值', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ChartRow(
          chart: _longChart,
          index: 3,
          detail: '100.5242%',
          value: '310',
          sub: 'FC',
        ),
      ),
    );
    expect(find.text(_longChart.title), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('DX'), findsOneWidget);
    expect(find.text('MAS 13.8'), findsOneWidget);
    expect(find.text('100.5242%'), findsOneWidget);
    expect(find.text('310'), findsOneWidget);
    expect(find.text('FC'), findsOneWidget);
  });

  testWidgets('ChartRow 在 320 寬下不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        const Column(
          children: [
            ChartRow(
              chart: _longChart,
              index: 35,
              detail: '100.5242% · SSS+ · FC+ · 很長很長的說明文字',
              value: '310',
              sub: 'SSS+',
            ),
            ChartRow(chart: _longChart, detail: '未遊玩', value: '13.8'),
          ],
        ),
        width: 320,
      ),
    );
    // 溢出時 RenderFlex 會丟 FlutterError，測試框架會把它收成 exception。
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ChartRow).first).width, 320);
  });

  for (final (width, scale) in [(360.0, 1.3), (320.0, 1.3), (280.0, 2.0)]) {
    testWidgets('ChartRow 在 $width 寬、字級 $scale 倍不溢出', (tester) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildMaiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Scaffold(
            body: Column(
              children: [
                ChartRow(
                  chart: _longChart,
                  index: 35,
                  detail: '100.5242% · SSS+ · FC+',
                  value: '310',
                  sub: 'SSS+',
                ),
                ChartRow(chart: _longChart, detail: '未遊玩', value: '13.8'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ChartRow 寬度夠時，說明文字拿徽章右邊剩下的寬度、不被截斷', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ChartRow(chart: _longChart, detail: '未遊玩', value: '13.8'),
        width: 400,
      ),
    );
    final badge = tester.getRect(find.text('MAS 13.8'));
    final detail = tester.getRect(find.text('未遊玩'));
    expect(detail.left, greaterThan(badge.right));
    // 說明文字和徽章垂直置中對齊
    expect(detail.center.dy, closeTo(badge.center.dy, 1));
    final text = tester.renderObject<RenderParagraph>(find.text('未遊玩'));
    expect(text.didExceedMaxLines, isFalse);
  });

  testWidgets('AppScreen 的 itemBuilder 是 lazy 的，接在 children 後面', (
    tester,
  ) async {
    var built = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMaiTheme(),
        home: AppScreen(
          title: '清單',
          itemCount: 5000,
          itemBuilder: (context, i) {
            built++;
            return SizedBox(height: 50, child: Text('列 $i'));
          },
          children: const [Text('篩選列')],
        ),
      ),
    );
    expect(find.text('篩選列'), findsOneWidget);
    expect(find.text('列 0'), findsOneWidget);
    expect(built, lessThan(50));
    expect(
      tester.getRect(find.text('列 0')).top,
      greaterThan(tester.getRect(find.text('篩選列')).bottom),
    );
    await tester.scrollUntilVisible(find.text('列 4999'), 5000);
    expect(find.text('列 4999'), findsOneWidget);
  });

  testWidgets('AppScreen 的 footer 接在清單後面（沒有清單就接在 children 後面）', (tester) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget screen({int count = 3}) => MaterialApp(
      theme: buildMaiTheme(),
      home: AppScreen(
        title: '清單',
        itemCount: count,
        itemBuilder: (context, i) => SizedBox(height: 50, child: Text('列 $i')),
        footer: const [Text('頁尾一'), Text('頁尾二')],
        children: const [Text('篩選列')],
      ),
    );
    await tester.pumpWidget(screen());
    final last = tester.getRect(find.text('列 2'));
    final f1 = tester.getRect(find.text('頁尾一'));
    final f2 = tester.getRect(find.text('頁尾二'));
    expect(f1.top, greaterThanOrEqualTo(last.bottom + AppSpacing.lg - 1));
    expect(f2.top, greaterThanOrEqualTo(f1.bottom + AppSpacing.lg - 1));

    await tester.pumpWidget(screen(count: 0));
    expect(
      tester.getRect(find.text('頁尾一')).top,
      greaterThan(tester.getRect(find.text('篩選列')).bottom),
    );
  });

  testWidgets('AppScreen 有標題、trailing 和內容，可以捲動', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMaiTheme(),
        home: AppScreen(
          title: '歌曲',
          trailing: const Icon(Icons.sync),
          children: [for (var i = 0; i < 30; i++) Text('第 $i 列')],
        ),
      ),
    );
    expect(find.text('歌曲'), findsOneWidget);
    expect(find.byIcon(Icons.sync), findsOneWidget);
    expect(find.text('第 0 列'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('第 29 列'), 200);
    expect(find.text('第 29 列'), findsOneWidget);
  });
}
