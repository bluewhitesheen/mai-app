import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/domain/history.dart';
import 'package:mai_app/domain/play.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/tab_preferences.dart';
import 'package:mai_app/features/home/heatmap_card.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/home/latest_play_day_card.dart';
import 'package:mai_app/features/home/player_card.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/tab_preferences_provider.dart';
import 'package:mai_app/widgets/jacket.dart';

import '../support/app_overrides.dart';
import '../support/image_fixture.dart';
import '../support/mock_data.dart' as mock;
import '../support/mock_screens.dart';
import '../support/real_fonts.dart';

Widget _wrap(Widget child) => MaterialApp(theme: buildMaiTheme(), home: child);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// 一路往下捲到底，邊捲邊讓 framework 回報溢出之類的錯誤。
Future<void> _scrollToEnd(WidgetTester tester) async {
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < 10; i++) {
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(loadRoboto);

  final b50 = computeB50(mock.bestRecords);

  testWidgets('首頁顯示玩家名稱、稱號、Rating', (tester) async {
    await tester.pumpWidget(_wrap(mockHomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('首頁'), findsOneWidget);
    expect(find.text(mock.player.name), findsOneWidget);
    expect(find.text(mock.player.title!), findsOneWidget);
    expect(find.text('${b50.total}'), findsOneWidget);
    expect(find.text('AP 以上'), findsNothing);
    expect(find.text('SSS 以上 · MAS'), findsNothing);
    expect(find.textContaining('上次同步'), findsNothing);
    expect(find.text('立即同步'), findsNothing);
    expect(
      tester.getSize(find.byTooltip('同步成績')).height,
      greaterThanOrEqualTo(44),
    );
    expect(find.byTooltip('同步成績'), findsOneWidget);
    expect(find.byType(HeatmapCard), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(LatestPlayDayCard),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('最近遊玩'), findsOneWidget);
  });

  testWidgets('紀錄隱藏後，熱力圖和最近遊玩保留內容並關閉入口', (tester) async {
    await _setSize(tester, const Size(400, 1100));
    await tester.pumpWidget(_wrap(mockHomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text('看紀錄'), findsOneWidget);
    final card = find.byType(LatestPlayDayCard);
    await tester.scrollUntilVisible(
      card,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<LatestPlayDayCard>(card).onTap, isNotNull);
    final container = ProviderScope.containerOf(tester.element(card));
    await container
        .read(tabPreferencesProvider.notifier)
        .setVisible(AppTab.history, false);
    await tester.pumpAndSettle();
    expect(find.text('看紀錄'), findsNothing);
    expect(find.byType(HeatmapCard), findsOneWidget);
    expect(tester.widget<LatestPlayDayCard>(card).onTap, isNull);
  });

  testWidgets('有官方圖片：大頭貼、段位、Rating 框取代原本的樣子', (tester) async {
    await _setSize(tester, const Size(360, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final png = samplePng();
    final store = FakePlayerImageStore(
      PlayerImages(
        icon: png,
        courseRank: png,
        classRank: png,
        ratingBase: png,
        titleBase: png,
        frame: png,
      ),
    );
    await tester.pumpWidget(_wrap(mockHomeScreen(images: store)));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        MemoryImage(png),
        tester.element(find.byType(PlayerCard).first),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('DX Rating ${b50.total}'), findsOneWidget);
    expect(find.bySemanticsLabel('段位'), findsOneWidget);
    expect(find.bySemanticsLabel('階級'), findsOneWidget);
    expect(find.text(mock.player.name), findsOneWidget);
    expect(find.text(mock.player.title!), findsOneWidget);
    expect(find.text('${b50.total}'), findsNothing);
    expect(
      find.text(String.fromCharCode(mock.player.name.runes.first)),
      findsNothing,
    );
  });

  testWidgets('官方圖片壞掉：回到原本的樣子', (tester) async {
    final broken = Uint8List.fromList([1, 2, 3]);
    final store = FakePlayerImageStore(
      PlayerImages(
        icon: broken,
        courseRank: broken,
        classRank: broken,
        ratingBase: broken,
        titleBase: broken,
        frame: broken,
      ),
    );
    await tester.pumpWidget(_wrap(mockHomeScreen(images: store)));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.text('${b50.total}'), findsOneWidget);
    expect(find.bySemanticsLabel('DX Rating ${b50.total}'), findsNothing);
  });

  testWidgets('最近遊玩跨午夜、封面依順序去重，可橫捲也可點卡片', (tester) async {
    await _setSize(tester, const Size(280, 600));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final start = DateTime(2026, 12, 25, 23, 55);
    final plays = [
      for (var i = 0; i < 12; i++)
        Play(
          playedAt: start.add(Duration(minutes: i)),
          chart: null,
          title: switch (i) {
            0 => '第一首',
            1 => '無編號',
            2 => '同曲別名',
            3 => '無編號',
            _ => '測試曲 $i',
          },
          songId: i == 0 || i == 2 ? 'song' : null,
          track: i % 4 + 1,
          isNewBest: i == 0,
          achievement: 99,
        ),
    ];
    final day = groupPlayDays(plays, startHour: 4).single;
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: LatestPlayDayCard(
            day: day,
            startHour: 4,
            now: DateTime(2026, 12, 26, 1),
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expect(find.text('23:55 – 00:06'), findsOneWidget);
    expect(find.text('今天．2026/12/25 Fri'), findsOneWidget);
    expect(find.text('10 首 · 12 次'), findsOneWidget);
    expect(find.text('3 道'), findsOneWidget);
    expect(find.text('新紀錄 1'), findsOneWidget);
    final jackets = tester.widgetList<Jacket>(
      find.byType(Jacket, skipOffstage: false),
    );
    // 右邊畫面外的也算；後面會循環接回第一首，只看第一輪
    expect(jackets.map((jacket) => jacket.title).take(10), [
      '第一首',
      '無編號',
      for (var i = 4; i < 12; i++) '測試曲 $i',
    ]);
    expect(jackets.every((jacket) => jacket.size == 30), isTrue);

    final covers = find.byType(Scrollable);
    await tester.drag(covers, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(covers).position.pixels,
      greaterThan(0),
    );
    expect(taps, 0);
    await tester.tap(find.text('23:55 – 00:06'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  group('最近遊玩的封面', () {
    Future<ScrollPosition> open(
      WidgetTester tester,
      int count, {
      bool disableAnimations = false,
    }) async {
      await _setSize(tester, const Size(360, 640));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: disableAnimations);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final day = PlayDay(DateTime(2026, 12, 25), [
        PlayCredit([
          for (var i = 0; i < count; i++)
            Play(
              playedAt: DateTime(2026, 12, 25, 9, i),
              chart: null,
              title: '曲 $i',
              achievement: 99,
            ),
        ]),
      ]);
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: LatestPlayDayCard(
              day: day,
              now: DateTime(2026, 12, 25),
              onTap: null,
            ),
          ),
        ),
      );
      return tester.state<ScrollableState>(find.byType(Scrollable)).position;
    }

    testWidgets('放不下：停 2 秒後慢慢捲，頭尾循環；手滑時停，放開 0.5 秒後繼續', (tester) async {
      final position = await open(tester, 12);
      final first = tester.widget<Jacket>(find.byType(Jacket).first).title;
      await tester.pump(const Duration(milliseconds: 1900));
      expect(position.pixels, 0);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(position.pixels, closeTo(150, 1));

      // 12 張一圈是 408，捲完一圈第一張又回到最左邊
      await tester.pump(const Duration(milliseconds: 17200));
      expect(position.pixels, closeTo(408, 1));
      final left = tester.getTopLeft(find.byType(Scrollable)).dx;
      final atLeft = tester
          .widgetList<Jacket>(find.byType(Jacket))
          .indexed
          .where(
            (e) =>
                (tester.getTopLeft(find.byType(Jacket).at(e.$1)).dx - left)
                    .abs() <
                2,
          )
          .single;
      expect(atLeft.$2.title, first);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(Scrollable)),
      );
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      final held = position.pixels;
      await tester.pump(const Duration(seconds: 5));
      expect(position.pixels, held);
      await gesture.up();
      await tester.pumpAndSettle();
      final released = position.pixels;
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(position.pixels, closeTo(released + 30, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('放得下、或系統關掉動畫：不捲也不重複', (tester) async {
      for (final (count, off) in [(3, false), (12, true)]) {
        final position = await open(tester, count, disableAnimations: off);
        await tester.pump(const Duration(seconds: 5));
        await tester.pump(const Duration(seconds: 5));
        expect(position.pixels, 0);
        expect(find.byType(Jacket), findsNWidgets(count));
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  testWidgets('最近遊玩只有一道時顯示單一時間與前天', (tester) async {
    final date = DateTime(2026, 12, 23);
    final day = PlayDay(date, [
      PlayCredit([
        Play(
          playedAt: DateTime(2026, 12, 23, 9, 5),
          chart: null,
          title: '測試曲',
          achievement: 99,
        ),
      ]),
    ]);
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: LatestPlayDayCard(
            day: day,
            now: DateTime(2026, 12, 25),
            onTap: null,
          ),
        ),
      ),
    );
    expect(find.text('09:05'), findsOneWidget);
    expect(find.text('前天．2026/12/23 Wed'), findsOneWidget);
  });

  testWidgets('360 寬、字級 1.3 倍：兩個月的月曆並排、日期對齊星期', (tester) async {
    await _setSize(tester, const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      _wrap(mockHomeScreen(now: DateTime(2026, 12, 22, 12))),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('11 月、12 月的每日遊玩月曆'), findsOneWidget);
    final cells = find.descendant(
      of: find.byType(HeatmapGrid),
      matching: find.byType(DecoratedBox),
    );
    expect(cells, findsNWidgets(30 + 22));
    Finder dayIn(int cell, String day) =>
        find.descendant(of: cells.at(cell), matching: find.text(day));
    expect(dayIn(0, '1'), findsOneWidget);
    expect(dayIn(29, '30'), findsOneWidget);
    expect(dayIn(51, '22'), findsOneWidget);
    final nov1 = tester.getRect(cells.at(0));
    final dec1 = tester.getRect(cells.at(30));
    final dec6 = tester.getRect(cells.at(35));
    expect(nov1.width, closeTo(nov1.height, 0.001));
    expect(
      tester.getRect(find.text('11月')).right,
      lessThan(tester.getRect(find.text('12月')).left),
    );
    double centerOf(String day, int month) =>
        tester.getRect(find.text(day).at(month)).center.dx;
    // 2026-11-01 週日、12-01 週二、12-06 週日（第二列）
    expect(nov1.center.dx, closeTo(centerOf('日', 0), 0.5));
    expect(dec1.center.dx, closeTo(centerOf('二', 1), 0.5));
    expect(dec6.center.dx, closeTo(centerOf('日', 1), 0.5));
    expect(dec6.top, greaterThan(dec1.bottom));
    expect(
      tester.getSize(find.widgetWithText(TextButton, '看紀錄')).height,
      greaterThanOrEqualTo(44),
    );
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640 小螢幕、字級 $scale 倍不溢出', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildMaiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: mockHomeScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollToEnd(tester);
      expect(find.text('最近遊玩'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('整個 app 在 360x640 下首頁不溢出，同步按鈕會開同步頁', (tester) async {
    await _setSize(tester, const Size(360, 640));
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('同步成績'));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsOneWidget);
  });

  testWidgets('360 寬、字級 1.3 倍：NavigationBar 高度 58，標籤和圖示完整', (tester) async {
    await _setSize(tester, const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byType(NavigationBar));
    expect(bar.height, 58);
    for (final label in ['首頁', '歌曲', 'Rating', '紀錄', '機廳', '設定']) {
      final r = tester.getRect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      expect(r.top, greaterThanOrEqualTo(bar.top), reason: label);
      expect(r.bottom, lessThanOrEqualTo(bar.bottom), reason: label);
    }
    final icon = tester.getRect(
      find
          .descendant(
            of: find.byType(NavigationBar),
            matching: find.byType(Icon),
          )
          .first,
    );
    expect(icon.top, greaterThanOrEqualTo(bar.top));
  });
}
