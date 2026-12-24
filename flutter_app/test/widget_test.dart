import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/ota_provider.dart';

import 'support/app_overrides.dart';
import 'support/ota_support.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

/// 直接回傳內容的 client（widget 測試裡不能真的連線）。[gate] 完成前都在等。
class _FakeOtaClient extends OtaClient {
  _FakeOtaClient(this.bodies, this.gate)
    : super(allowUrl: isHttpsOrLoopbackUrl);

  final Uint8List? Function(String path) bodies;
  final Future<void> gate;

  @override
  Future<Uint8List> getBytes(Uri url, {required int maxBytes}) async {
    await gate;
    return bodies(url.path)!;
  }
}

void main() {
  testWidgets('app 起得來，5 個分頁可以切換', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    for (final label in ['首頁', '歌曲', 'Rating', '紀錄', '設定']) {
      expect(_tab(label), findsOneWidget);
    }
    expect(find.byType(HomeScreen), findsOneWidget);

    final screens = <String, Type>{
      '歌曲': SongsScreen,
      'Rating': RatingScreen,
      '紀錄': HistoryScreen,
      '設定': SettingsScreen,
      '首頁': HomeScreen,
    };
    for (final MapEntry(key: label, value: type) in screens.entries) {
      await tester.tap(_tab(label));
      await tester.pumpAndSettle();
      // indexedStack 會把看過的分頁留在樹裡（offstage），所以只找畫面上的。
      expect(find.byType(type), findsOneWidget);
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.destinations.length, 5);
    }
  });

  testWidgets('啟動時在背景檢查 OTA，畫面不用等；換上後設定頁的日期跟著變', (tester) async {
    final site = (await tester.runAsync(FakeOtaSite.start))!;
    addTearDown(site.close);
    final gate = Completer<void>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          otaManifestUrlProvider.overrideWithValue('${site.manifestUrl}'),
          otaClientProvider.overrideWithValue(
            _FakeOtaClient(site.bodyOf, gate.future),
          ),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_tab('設定'));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-11'), findsOneWidget);

    gate.complete();
    // 驗證在別的 isolate 跑，要給它真的時間
    for (
      var i = 0;
      i < 200 && find.text('2026-12-19').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.text('2026-12-19'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('語系是繁中（台灣），Material 字串用繁中', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(HomeScreen));
    expect(Localizations.localeOf(context), maiLocale);
    expect(MaterialLocalizations.of(context).okButtonLabel, '確定');
  });

  testWidgets('切回分頁時捲動位置還在', (tester) async {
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
    await tester.tap(_tab('首頁'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(homeList).position.pixels, before);
  });

  testWidgets('從設定進同步頁再返回', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();

    await tester.tap(_tab('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('開啟'));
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
    await tester.tap(find.text('開啟'));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsOneWidget);
    expectMaiStyle();
  });
}
