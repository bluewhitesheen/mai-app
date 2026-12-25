import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_trend.dart';
import 'package:mai_app/domain/rating_view.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/rating/rating_total_card.dart';
import 'package:mai_app/features/rating/rating_trend_chart.dart';
import 'package:mai_app/features/rating/suggestion_card.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/user_data_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/mock_data.dart' as mock;
import '../support/mock_screens.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) => withTestProviders(
  MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: child,
  ),
);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _scrollable => find
    .descendant(
      of: find.byType(RatingScreen),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _tapSegment(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Segmented<B50Section>),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _rowIds(WidgetTester tester) => [
  for (final r in tester.widgetList<ChartRow>(find.byType(ChartRow)))
    r.chart.id,
];

/// 一路捲到底，邊捲邊讓 framework 回報溢出之類的錯誤。
Future<void> _scrollToEnd(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

Future<void> _pickPeriod(WidgetTester tester, String label) async {
  final picker = find.byType(OptionPicker<TrendPeriod>);
  expect(tester.getSize(picker).height, greaterThanOrEqualTo(44));
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  final b50 = computeB50(mock.bestRecords);

  testWidgets('渲染：總分等於 computeB50 的 total、小計、切換、B50 清單', (tester) async {
    await _setSize(tester, const Size(400, 4000));
    await tester.pumpWidget(_wrap(mockRatingScreen()));

    expect(find.text('Rating'), findsOneWidget);
    final card = find.byType(RatingTotalCard);
    expect(
      find.descendant(of: card, matching: find.text('${b50.total}')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text('舊曲 B35 ${b50.oldTotal}　·　新曲 B15 ${b50.newTotal}'),
      ),
      findsOneWidget,
    );
    expect(find.text('舊曲 ${b50.old.length}'), findsOneWidget);
    expect(find.text('新曲 ${b50.fresh.length}'), findsOneWidget);
    expect(
      find.text('全部 ${b50.old.length + b50.fresh.length}'),
      findsOneWidget,
    );

    // 預設是舊曲
    expect(_rowIds(tester), [for (final r in b50.old) r.chart.id]);
    expect(
      find.text(formatB50Subtotal(b50.oldTotal, b50.old.length)),
      findsOneWidget,
    );
    expect(find.text('底分 ${b50.old.last.rating}'), findsOneWidget);

    final first = tester.widgetList<ChartRow>(find.byType(ChartRow)).first;
    final top = b50.old.first;
    expect(first.index, 1);
    expect(first.value, '${top.rating}');
    expect(first.detail, '${top.achievement.toStringAsFixed(4)}%');
    expect(first.sub, top.combo == ComboMark.none ? top.rank : top.combo.label);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 寬、字級 1.3 倍：切換分區會更新清單與完整小計', (tester) async {
    await _setSize(tester, const Size(360, 4000));
    await tester.pumpWidget(_wrap(mockRatingScreen(), textScale: 1.3));
    final oldIds = _rowIds(tester);

    await _tapSegment(tester, '新曲 ${b50.fresh.length}');
    final freshIds = _rowIds(tester);
    expect(freshIds, [for (final r in b50.fresh) r.chart.id]);
    expect(freshIds, isNot(oldIds));
    expect(
      find.text(formatB50Subtotal(b50.newTotal, b50.fresh.length)),
      findsOneWidget,
    );
    expect(find.text('底分 ${b50.fresh.last.rating}'), findsOneWidget);

    await _tapSegment(tester, '全部 ${b50.old.length + b50.fresh.length}');
    final all = b50Section(b50, B50Section.all);
    expect(_rowIds(tester), [for (final r in all.rows) r.chart.id]);
    expect(
      find.text(formatB50Subtotal(all.total, all.rows.length)),
      findsOneWidget,
    );
    final rows = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
    expect(
      [for (final r in rows) r.index],
      [for (var i = 1; i <= all.rows.length; i++) i],
    );

    await _tapSegment(tester, '舊曲 ${b50.old.length}');
    expect(_rowIds(tester), oldIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('推薦提升：顯示 suggestImprovements 的結果', (tester) async {
    await _setSize(tester, const Size(400, 4000));
    await tester.pumpWidget(_wrap(mockRatingScreen()));
    final card = find.byType(SuggestionCard);
    expect(card, findsOneWidget);
    expect(find.text('推薦提升'), findsOneWidget);
    final suggestions = suggestImprovements(b50);
    expect(suggestions, isNotEmpty);
    for (final s in suggestions) {
      expect(
        find.descendant(of: card, matching: find.text(s.record.chart.title)),
        findsOneWidget,
      );
    }
    // 分數可能重複（假資料有兩首都是 +89），所以照順序比對整串。
    final gains = [
      for (final t in tester.widgetList<Text>(
        find.descendant(
          of: card,
          matching: find.textContaining(RegExp(r'^\+')),
        ),
      ))
        t.data,
    ];
    expect(gains, [for (final s in suggestions) '+${s.gain}']);
    final s0 = suggestions.first;
    expect(
      find.descendant(
        of: card,
        matching: find.text(
          'MAS ${s0.record.chart.constantLabel} · '
          '${formatAchievementFloor(s0.record.achievement)}% → SSS+',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('全部 SSS+：推薦卡顯示提示；沒有成績：顯示空狀態', (tester) async {
    await _setSize(tester, const Size(400, 2000));
    final chart = mock.charts.first;
    await tester.pumpWidget(
      _wrap(
        mockRatingScreen(
          records: [BestRecord(chart: chart, achievement: 100.6)],
        ),
      ),
    );
    expect(find.text('B50 都已經 SSS+ 了'), findsOneWidget);

    await tester.pumpWidget(_wrap(mockRatingScreen(records: [])));
    await tester.pumpAndSettle();
    expect(find.text('還沒有成績'), findsOneWidget);
    expect(find.text('底分 -'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);
    expect(find.byType(ChartRow), findsNothing);
  });

  group('Rating 走勢', () {
    final now = DateTime(2026, 12, 22, 15);
    final snapshots = mock.buildMockRatingSnapshots(now);
    final trend = buildRatingTrend(snapshots, now: now)!;

    testWidgets('有資料：階梯線、近 90 天變化、最近 +N、月份', (tester) async {
      await _setSize(tester, const Size(400, 4000));
      await tester.pumpWidget(
        _wrap(mockRatingScreen(snapshots: snapshots, now: now)),
      );
      await tester.pumpAndSettle();

      final card = find.byType(RatingTotalCard);
      expect(
        find.descendant(of: card, matching: find.byType(LineChart)),
        findsOneWidget,
      );
      expect(find.text('Rating 走勢'), findsOneWidget);
      expect(find.text('近 90 天 +68'), findsOneWidget);
      expect(find.text('最近 +2 · 12/22'), findsOneWidget);
      for (final m in ['10月', '11月', '12月']) {
        expect(find.text(m), findsOneWidget);
      }
      expect(
        find.bySemanticsLabel(
          '近 90 天 Rating 由 ${trend.startTotal} '
          '到 ${trend.endTotal}（+68）',
        ),
        findsOneWidget,
      );

      final bar = tester
          .widget<LineChart>(find.byType(LineChart))
          .data
          .lineBarsData
          .single;
      expect(bar.isStepLineChart, isTrue);
      expect(
        bar.spots.map((s) => (s.x, s.y)),
        trend.points.map((p) => (p.x, p.total.toDouble())),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 寬、字級 1.3 倍：點同分快照、拖動、取消、切期間及更新資料', (tester) async {
      await _setSize(tester, const Size(320, 640));
      RatingSnapshot sample(DateTime at, int total) => RatingSnapshot(
        takenAt: at,
        total: total,
        oldTotal: total - 30,
        newTotal: 30,
      );
      final data = [
        sample(DateTime(2024), 50),
        sample(DateTime(2026, 9), 100),
        sample(DateTime(2026, 11, 7, 12), 100),
        sample(DateTime(2026, 12, 20), 112),
      ];
      Future<void> showData() => tester.pumpWidget(
        _wrap(mockRatingScreen(snapshots: [...data], now: now), textScale: 1.3),
      );
      await showData();
      final chart = find.byType(LineChart);
      final detail = find.textContaining('2026/11/7 12:00');
      await tester.tap(chart);
      await tester.pumpAndSettle();
      expect(detail, findsOneWidget);
      expect(find.textContaining('總分 100（±0）'), findsOneWidget);
      expect(find.textContaining('B35 70 · B15 30'), findsOneWidget);
      expect(
        tester.widget<LineChart>(chart).data.lineBarsData.last.spots.single.y,
        100,
      );
      await tester.tap(chart);
      await tester.pumpAndSettle();
      expect(detail, findsNothing);
      await tester.drag(chart, const Offset(110, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('總分 112（+12）'), findsOneWidget);
      await tester.tap(find.byTooltip('取消選取'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消選取'), findsNothing);
      await tester.tap(chart);
      await tester.pumpAndSettle();
      await _pickPeriod(tester, '近 30 天');
      expect(detail, findsNothing);
      expect(find.text('近 30 天 +12'), findsOneWidget);
      await _pickPeriod(tester, '近 180 天');
      await _pickPeriod(tester, '近 1 年');
      await _pickPeriod(tester, '全部');
      expect(find.text('全部 +62'), findsOneWidget);
      expect(
        find.bySemanticsLabel('全部 Rating 由 50 到 112（+62）'),
        findsOneWidget,
      );
      await tester.tap(chart);
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消選取'), findsOneWidget);
      data.add(sample(now, 115));
      await showData();
      await tester.pumpAndSettle();
      expect(find.byTooltip('取消選取'), findsNothing);
      expect(find.text('全部 +65'), findsOneWidget);
      await tester.drag(chart, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(_scrollable).position.pixels,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('沒有快照：空狀態文字、沒有圖、沒有「最近」', (tester) async {
      await _setSize(tester, const Size(400, 2000));
      await tester.pumpWidget(
        _wrap(mockRatingScreen(snapshots: const [], now: now)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsNothing);
      expect(find.byType(RatingTrendSection), findsOneWidget);
      expect(find.textContaining('同步後會開始記錄 Rating'), findsOneWidget);
      expect(find.textContaining('最近 '), findsNothing);
      expect(find.textContaining('近 90 天'), findsNothing);
    });

    testWidgets('只有 1 筆：提示再同步一次', (tester) async {
      await _setSize(tester, const Size(400, 2000));
      await tester.pumpWidget(
        _wrap(mockRatingScreen(snapshots: [snapshots.last], now: now)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsNothing);
      expect(find.textContaining('目前只有 1 筆紀錄'), findsOneWidget);
      expect(find.textContaining('最近 '), findsNothing);
    });

    testWidgets('分數下降：最近 -N 用一般色', (tester) async {
      await _setSize(tester, const Size(400, 2000));
      final down = [
        RatingSnapshot(
          takenAt: DateTime(2026, 12, 1),
          total: 5900,
          newTotal: 1800,
          oldTotal: 4100,
        ),
        snapshots.last,
      ];
      await tester.pumpWidget(
        _wrap(mockRatingScreen(snapshots: down, now: now)),
      );
      await tester.pumpAndSettle();
      final delta = snapshots.last.total - 5900;
      expect(find.text('最近 $delta · 12/22'), findsOneWidget);
      final pill = tester.widget<Pill>(find.byType(Pill));
      expect(pill.tone, PillTone.normal);
      expect(find.text('近 90 天 $delta'), findsOneWidget);
    });

    for (final scale in [1.0, 1.3]) {
      for (final (name, data) in [
        ('有資料', snapshots),
        ('沒有快照', const <RatingSnapshot>[]),
        ('1 筆', [snapshots.last]),
      ]) {
        testWidgets('360x640、字級 $scale 倍、$name：總分卡不溢出', (tester) async {
          await _setSize(tester, const Size(360, 640));
          await tester.pumpWidget(
            _wrap(
              mockRatingScreen(snapshots: data, now: now),
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(RatingTrendSection), findsOneWidget);
          await _scrollToEnd(tester);
        });
      }
    }
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出（三個分區都捲到底）', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(_wrap(mockRatingScreen(), textScale: scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _scrollToEnd(tester);
      expect(find.byType(SuggestionCard), findsOneWidget);

      for (final label in [
        '新曲 ${b50.fresh.length}',
        '全部 ${b50.old.length + b50.fresh.length}',
      ]) {
        await tester.drag(_scrollable, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await _tapSegment(tester, label);
        expect(tester.takeException(), isNull);
        await _scrollToEnd(tester);
      }
    });
  }

  testWidgets('切到別的分頁再切回來，切換和捲動位置都還在', (tester) async {
    await _setSize(tester, const Size(400, 800));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          userDataProvider.overrideWithValue(AsyncData(mockUserData())),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    await tester.tap(tab('Rating'));
    await tester.pumpAndSettle();
    await _pickPeriod(tester, '近 30 天');
    await _tapSegment(tester, '全部 ${b50.old.length + b50.fresh.length}');
    await tester.drag(_scrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(_scrollable).position.pixels;
    expect(before, greaterThan(0));

    await tester.tap(tab('首頁'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Rating'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(_scrollable).position.pixels, before);
    await tester.drag(_scrollable, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.textContaining('近 30 天'), findsOneWidget);
    expect(
      tester
          .widget<Segmented<B50Section>>(find.byType(Segmented<B50Section>))
          .value,
      B50Section.all,
    );
  });
}
