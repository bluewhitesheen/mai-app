import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/features/arcades/arcades_screen.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/arcades_provider.dart';
import 'package:mai_app/providers/tab_preferences_provider.dart';

import 'support/app_overrides.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('app 起得來，6 個分頁可以切換', (tester) async {
    var arcadeLoads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          arcadesProvider.overrideWith((ref) async {
            arcadeLoads++;
            return ArcadeCatalog(sourceDate: '2026-10-26', arcades: []);
          }),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(arcadeLoads, 0);

    for (final label in ['首頁', '歌曲', 'Rating', '紀錄', '機廳', '設定']) {
      expect(_tab(label), findsOneWidget);
    }
    expect(find.byType(HomeScreen), findsOneWidget);

    final screens = <String, Type>{
      '歌曲': SongsScreen,
      'Rating': RatingScreen,
      '紀錄': HistoryScreen,
      '機廳': ArcadesScreen,
      '設定': SettingsScreen,
      '首頁': HomeScreen,
    };
    for (final MapEntry(key: label, value: type) in screens.entries) {
      await tester.tap(_tab(label));
      await tester.pumpAndSettle();
      // indexedStack 會把看過的分頁留在樹裡（offstage），所以只找畫面上的。
      expect(find.byType(type), findsOneWidget);
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.destinations.length, 6);
    }
    expect(arcadeLoads, 1);
  });

  testWidgets('語系是繁中（台灣），Material 字串用繁中', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HomeScreen));
    expect(Localizations.localeOf(context), maiLocale);
    expect(MaterialLocalizations.of(context).okButtonLabel, '確定');
  });

  testWidgets('重新排序再切回分頁時捲動位置還在', (tester) async {
    // 用較矮的畫面，讓縮短後的首頁內容仍有捲動範圍。
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    final homeList = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byWidgetPredicate(
        // 整頁的，不是玩家卡左右滑的那個
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.drag(homeList, const Offset(0, -600));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(homeList).position.pixels;
    expect(before, greaterThan(0));

    await tester.tap(_tab('歌曲'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(_tab('歌曲')));
    await container.read(tabPreferencesProvider.notifier).reorder(2, 0);
    await tester.pumpAndSettle();
    expect(find.byType(SongsScreen), findsOneWidget);
    await tester.tap(_tab('首頁'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(homeList).position.pixels, before);
  });

  testWidgets('從設定進同步頁再返回', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    await tester.tap(_tab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('登入並同步'));
    await tester.pumpAndSettle();

    expect(find.byType(SyncScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // fullscreenDialog 的返回鈕是 CloseButton，不是 BackButton。
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();

    expect(find.byType(SyncScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Android 系統列：導覽列透明、淺色圖示、不加遮罩，tab bar 延伸到最底', (tester) async {
    // 模擬狀態列和三鍵導覽列佔掉的位置（實體像素）。
    tester.view.padding = const FakeViewPadding(top: 72, bottom: 144);
    addTearDown(tester.view.resetPadding);
    // latestStyle 是全域的，先清掉前面測試留下的值。
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle());

    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    void expectMaiStyle() {
      final style = SystemChrome.latestStyle!;
      expect(style.systemNavigationBarContrastEnforced, isFalse);
      expect(style.systemNavigationBarIconBrightness, Brightness.light);
      expect(style.systemNavigationBarColor, const Color(0x00000000));
      expect(style.statusBarIconBrightness, Brightness.light);
      expect(style.statusBarColor, const Color(0x00000000));
    }

    expectMaiStyle();
    expect(SystemChrome.latestStyle, maiSystemUiOverlayStyle);

    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final navBarHeight = 144 / tester.view.devicePixelRatio;
    // tab bar 的底色一路畫到螢幕最底（導覽列後面），標籤則在導覽列上面。
    expect(tester.getRect(find.byType(NavigationBar)).bottom, screenHeight);
    expect(
      tester.getRect(_tab('首頁')).bottom,
      lessThanOrEqualTo(screenHeight - navBarHeight),
    );

    // 沒有 tab bar、有 AppBar 的同步頁：狀態列由 AppBar 決定，導覽列還是同一套。
    await tester.tap(_tab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('登入並同步'));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsOneWidget);
    expectMaiStyle();
  });
}
