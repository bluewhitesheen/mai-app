// 「在 Chrome 匯出」教學頁和同步頁的入口（T14c）。
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/features/import/chrome_guide_screen.dart';
import 'package:mai_app/providers/import_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';

import '../support/app_overrides.dart';
import '../support/fake_share_inbox.dart';

void main() {
  late FakeShareInbox inbox;
  setUp(() => inbox = FakeShareInbox());

  Future<void> pumpAt(WidgetTester tester, String location) async {
    final router = createAppRouter(initialLocation: location);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          shareInboxProvider.overrideWithValue(inbox),
        ],
        child: MaterialApp.router(theme: buildMaiTheme(), routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('從同步頁的「在 Chrome 匯出」進來', (tester) async {
    await pumpAt(tester, AppRoutes.sync);
    await tester.dragUntilVisible(
      find.text('在 Chrome 匯出'),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.ensureVisible(find.text('在 Chrome 匯出'));
    await tester.pumpAndSettle();
    expect(find.textContaining('LINE、X 或 passkey'), findsOneWidget);
    await tap(tester, find.text('在 Chrome 匯出'));
    expect(find.byType(ChromeGuideScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ChromeGuideScreen), findsNothing);
  });

  testWidgets('iOS 收不到分享，不顯示入口', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await pumpAt(tester, AppRoutes.sync);
      expect(find.text('在 Chrome 匯出'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('複製書籤程式碼：剪貼簿的內容跟 assets 的檔案一樣', (tester) async {
    String? copied;
    var fail = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fail) throw PlatformException(code: 'x');
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpAt(tester, AppRoutes.syncChrome);
    await tap(tester, find.text('複製書籤程式碼'));
    expect(find.text('複製失敗，請再試一次。'), findsOneWidget);

    fail = false;
    await tap(tester, find.text('複製書籤程式碼'));
    expect(copied, File('assets/bookmarklet.txt').readAsStringSync());
    expect(find.text('已複製，可再按一次'), findsOneWidget);
    expect(find.text('複製失敗，請再試一次。'), findsNothing);
  });

  testWidgets('打開選的那一區官網，不改 app 的伺服器；打不開有說明', (tester) async {
    await pumpAt(tester, AppRoutes.syncChrome);
    await tap(tester, find.text('打開國際版官網').first);
    await tap(tester, find.text('日版'));
    inbox.canOpen = false;
    await tap(tester, find.text('打開日版官網').last);
    expect(inbox.opened, [NetRegion.intl, NetRegion.jp]);
    expect(find.textContaining('前往 maimaidx.jp'), findsWidgets);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(ChromeGuideScreen)),
    );
    expect(c.read(netRegionProvider), NetRegion.intl);
  });

  testWidgets('360x640、字級 1.3 不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // 整頁一次建好（不是 lazy），溢出的話這裡就會丟例外
    await pumpAt(tester, AppRoutes.syncChrome);
    expect(find.textContaining('不要按 Enter'), findsOneWidget);
    expect(find.text('示意圖'), findsNWidgets(4));
    expect(find.textContaining('請先安裝 Chrome'), findsOneWidget);
  });
}
