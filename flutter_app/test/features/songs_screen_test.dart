import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/mock.dart' as mock;
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/songs/rank_distribution_card.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/widgets/widgets.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) => MaterialApp(
  theme: buildMaiTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: child,
);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _scrollable => find
    .descendant(of: find.byType(SongsScreen), matching: find.byType(Scrollable))
    .first;

/// 一路捲到底，邊捲邊讓 framework 回報溢出之類的錯誤；回傳看過的曲名。
Future<Set<String>> _scrollToEnd(WidgetTester tester) async {
  final seen = <String>{};
  void collect() {
    for (final r in tester.widgetList<ChartRow>(find.byType(ChartRow))) {
      seen.add(r.chart.title);
    }
  }

  collect();
  for (var i = 0; i < 20; i++) {
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    collect();
  }
  return seen;
}

/// 在搜尋框輸入。
Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

Future<void> _tapSegment(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Segmented<String?>),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('渲染：標題、搜尋框、等級篩選、分布卡、清單；預設 Lv.13+', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(const SongsScreen()));

    expect(find.text('歌曲'), findsOneWidget);
    expect(find.text('搜尋歌名'), findsOneWidget);
    for (final l in ['全部', 'Lv.12+', 'Lv.13', 'Lv.13+']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(find.text('Lv.13+ · MASTER'), findsOneWidget);
    expect(find.text('遊玩 15 / 16'), findsOneWidget);
    expect(find.text('譜面 16 個'), findsOneWidget);
    expect(find.text('隱藏未遊玩'), findsOneWidget);
    // 畫面夠高，16 列都建出來；第一列是定數最高的。
    final rows = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
    expect(rows, hasLength(16));
    expect(rows.first.chart.title, 'マツヨイナイトバグ');
    expect(rows.first.detail, '100.5113%');
    expect(rows.first.sub, 'SSS+ · FC');
    expect(rows.first.value, '13.9');
    expect(find.text('未遊玩'), findsWidgets); // CHAOS 的 detail + 圖例
    expect(tester.takeException(), isNull);
  });

  testWidgets('分布卡：堆疊條和圖例', (tester) async {
    await tester.pumpWidget(_wrap(const SongsScreen()));
    final card = find.byType(RankDistributionCard);
    // 圖例 8 項都在（含 0 的組）
    for (final label in ['SSS+ 7', 'SSS 3', 'SS+ 2', 'SS 0', 'S+ 0', 'S 1']) {
      expect(
        find.descendant(
          of: card,
          matching: find.text(label, findRichText: true),
        ),
        findsOneWidget,
        reason: label,
      );
    }
    // 堆疊條只畫 >0 的組：SSS+、SSS、SS+、S、未達 S、未遊玩 = 6 段
    final bar = find.descendant(of: card, matching: find.byType(ClipRRect));
    final segments = find.descendant(of: bar, matching: find.byType(Expanded));
    expect(segments, findsNWidgets(6));
    expect(tester.widget<Expanded>(segments.first).flex, 7);
    // 每段都真的有大小（高 12）
    for (final e in segments.evaluate()) {
      final size = tester.getSize(find.byWidget(e.widget));
      expect(size.height, 12);
      expect(size.width, greaterThan(0));
    }
  });

  testWidgets('搜尋會過濾，清除鈕會還原', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(const SongsScreen()));

    await _search(tester, 'party');
    expect(find.byType(ChartRow), findsOneWidget);
    expect(find.text('Arty Party'), findsOneWidget);
    expect(find.text('譜面 1 個'), findsOneWidget);
    expect(find.text('遊玩 1 / 1'), findsOneWidget);

    await _search(tester, 'qqqq');
    expect(find.byType(ChartRow), findsNothing);
    expect(find.text('沒有符合的譜面'), findsOneWidget);
    expect(find.text('遊玩 0 / 0'), findsOneWidget);

    await tester.tap(find.byTooltip('清除搜尋'));
    await tester.pumpAndSettle();
    expect(find.byType(ChartRow), findsNWidgets(16));
  });

  testWidgets('等級篩選會過濾', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(const SongsScreen()));

    await _tapSegment(tester, 'Lv.13');
    expect(find.text('Lv.13 · MASTER'), findsOneWidget);
    final lv13 = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
    expect(lv13, hasLength(4)); // 13.4×2、13.2×2
    expect(lv13.every((r) => levelLabel(r.chart.constant) == '13'), isTrue);

    await _tapSegment(tester, 'Lv.12+');
    expect(find.byType(ChartRow), findsOneWidget);
    expect(find.text('ネオンの海'), findsOneWidget);

    await _tapSegment(tester, '全部');
    expect(find.text('全部 · MASTER'), findsOneWidget);
    expect(find.byType(ChartRow), findsNWidgets(mock.charts.length));
  });

  testWidgets('隱藏未遊玩會作用，分布卡不受影響', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(const SongsScreen()));
    expect(find.text('CHAOS'), findsOneWidget);

    // 點文字也能切換
    await tester.tap(find.text('隱藏未遊玩'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    // 開關貼齊右側內容邊緣（左右 padding 20）
    expect(
      tester.getRect(find.byType(Switch)).right,
      closeTo(400 - AppSpacing.xl, 8),
    );
    expect(find.text('CHAOS'), findsNothing);
    expect(find.text('譜面 15 個'), findsOneWidget);
    expect(find.text('遊玩 15 / 16'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('CHAOS'), findsOneWidget);
  });

  testWidgets('清單是 lazy 的：2000 個譜面只建畫面上的列，捲到底看得到最後一個', (tester) async {
    final charts = [
      for (var i = 0; i < 2000; i++)
        Chart(
          id: 'x$i',
          title: '曲 $i',
          type: i.isEven ? ChartType.dx : ChartType.std,
          difficulty: Difficulty.master,
          constant: 13.6 + (i % 4) / 10,
          isNew: false,
        ),
    ];
    await tester.pumpWidget(
      _wrap(SongsScreen(charts: charts, records: const {})),
    );
    expect(find.text('譜面 2000 個'), findsOneWidget);
    expect(
      tester.widgetList(find.byType(ChartRow, skipOffstage: false)).length,
      lessThan(40),
    );
    // 定數 13.6 的最後一個（輸入順序最後）排在最後
    await tester.scrollUntilVisible(
      find.text('曲 1996'),
      3000,
      scrollable: _scrollable,
      maxScrolls: 200,
    );
    expect(find.text('曲 1996'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出（全部等級捲到底）', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(_wrap(const SongsScreen(), textScale: scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _tapSegment(tester, '全部');
      await tester.tap(find.text('隱藏未遊玩'));
      await tester.pumpAndSettle();
      final seen = await _scrollToEnd(tester);
      expect(seen, hasLength(mock.charts.length - 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 寬、字級 1.3 倍：分布卡圖例縮欄、不溢出', (tester) async {
    await _setSize(tester, const Size(320, 640));
    await tester.pumpWidget(_wrap(const SongsScreen(), textScale: 1.3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final seen = await _scrollToEnd(tester);
    expect(seen, hasLength(16));
    expect(tester.takeException(), isNull);
  });

  testWidgets('切到別的分頁再切回來，篩選、搜尋和捲動位置都還在', (tester) async {
    await _setSize(tester, const Size(400, 800));
    await tester.pumpWidget(const ProviderScope(child: MaiApp()));
    await tester.pumpAndSettle();
    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    await tester.tap(tab('歌曲'));
    await tester.pumpAndSettle();
    await _tapSegment(tester, '全部');
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pumpAndSettle();
    await tester.tap(find.text('隱藏未遊玩'));
    await tester.pumpAndSettle();
    final count = find.textContaining('譜面 ').evaluate().single.widget as Text;
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(_scrollable).position.pixels;
    expect(before, greaterThan(0));

    await tester.tap(tab('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(tab('歌曲'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(_scrollable).position.pixels, before);
    // 搜尋框在畫面外時不會被建出來（lazy），捲回頂端再檢查。
    await tester.drag(_scrollable, const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'a',
    );
    expect(
      tester.widget<Segmented<String?>>(find.byType(Segmented<String?>)).value,
      isNull,
    );
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text(count.data!), findsOneWidget);
  });
}
