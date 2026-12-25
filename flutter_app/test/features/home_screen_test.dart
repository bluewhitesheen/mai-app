import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/tab_preferences.dart';
import 'package:mai_app/features/home/heatmap_card.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/home/latest_play_day_card.dart';
import 'package:mai_app/features/home/player_card.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/tab_preferences_provider.dart';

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

  testWidgets('首頁顯示玩家名稱、稱號、Rating 與新曲／舊曲', (tester) async {
    await tester.pumpWidget(_wrap(mockHomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('mai-app'), findsOneWidget);
    expect(find.text(mock.player.name), findsOneWidget);
    expect(find.text(mock.player.title!), findsOneWidget);
    expect(find.text('${b50.total}'), findsOneWidget);
    expect(find.text('新曲 ${b50.newTotal}\n舊曲 ${b50.oldTotal}'), findsOneWidget);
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
      PlayerImages(icon: png, courseRank: png, ratingBase: png),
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
    expect(find.text('${b50.total}'), findsNothing);
    expect(
      find.text(String.fromCharCode(mock.player.name.runes.first)),
      findsNothing,
    );
    expect(find.text('新曲 ${b50.newTotal}\n舊曲 ${b50.oldTotal}'), findsOneWidget);
  });

  testWidgets('官方圖片壞掉：回到原本的樣子', (tester) async {
    final broken = Uint8List.fromList([1, 2, 3]);
    final store = FakePlayerImageStore(
      PlayerImages(icon: broken, courseRank: broken, ratingBase: broken),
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

  testWidgets('360 寬、字級 1.3 倍：26 週的熱力圖填滿寬度、月份分開', (tester) async {
    await _setSize(tester, const Size(360, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // 2026-12-22 是週二：最後一欄有 3 格（日、一、二），共 25×7+3 格上色。
    await tester.pumpWidget(
      _wrap(mockHomeScreen(now: DateTime(2026, 12, 22, 12))),
    );
    await tester.pumpAndSettle();
    final cells = find.descendant(
      of: find.byType(HeatmapGrid),
      matching: find.byType(DecoratedBox),
    );
    expect(cells, findsNWidgets(25 * 7 + 3));
    final grid = find.byType(HeatmapGrid);
    final first = tester.getRect(cells.at(0));
    final second = tester.getRect(cells.at(1));
    final last = tester.getRect(cells.at(25));
    expect(first.width, closeTo(first.height, 0.001));
    expect(second.left - first.right, closeTo(2, 0.001));
    expect(first.left, closeTo(tester.getRect(grid).left, 0.001));
    expect(last.right, closeTo(tester.getRect(grid).right, 0.001));
    final months = find.descendant(
      of: find.byType(HeatmapCard),
      matching: find.textContaining(RegExp(r'^\d+月$')),
    );
    expect(months, findsNWidgets(6));
    for (var i = 1; i < 6; i++) {
      expect(
        tester.getRect(months.at(i - 1)).right,
        lessThan(tester.getRect(months.at(i)).left),
      );
    }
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
