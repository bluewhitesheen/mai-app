// 收到分享 → 自動打開匯入頁 → 確認 → 首頁（T14c）。用整個 MaiApp 跑，流程本身的
// 細節在 test/providers/import_provider_test.dart。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/data/net/net_collection.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/domain/tab_preferences.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/import/share_inbox.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/import/chrome_guide_screen.dart';
import 'package:mai_app/features/import/import_screen.dart';
import 'package:mai_app/features/sync/net_login_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/import_provider.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';

import '../support/app_overrides.dart';
import '../support/fake_playlog_fetcher.dart';
import '../support/fake_share_inbox.dart';
import '../support/fake_web_view.dart';
import '../support/net_pages.dart';

class _PlayerFetcher implements NetPlayerFetcher {
  @override
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  ) async => throw const NetFetchException(NetFetchErrorKind.parse);

  // late：要在測試的假時間裡才建立。在 setUp 建立的話，完成了也傳不進測試。
  late final Completer<NetPlayer> completer = Completer();

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) => completer.future;
}

void main() {
  late DateTime now;
  late AppDatabase db;
  late FakeShareInbox inbox;
  late _PlayerFetcher player;
  late Map<String, Future<ExportFile> Function()> files;

  setUp(() {
    now = DateTime(2026, 12, 24, 16);
    db = openTestDatabase();
    inbox = FakeShareInbox();
    player = _PlayerFetcher();
    files = {};
  });
  tearDown(() => db.close());

  /// 路徑不是真的檔案，讀的時候回 [read]。
  SharedFile shared(String path, Future<ExportFile> Function() read) {
    files[path] = read;
    return SharedFile(path);
  }

  SharedFile good(String path, ExportFile file) =>
      shared(path, () async => file);

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(db: db),
          shareInboxProvider.overrideWithValue(inbox),
          exportFileReaderProvider.overrideWithValue((path) => files[path]!()),
          importClockProvider.overrideWithValue(() => now),
          netPlayerFetcherProvider.overrideWithValue(player),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaiApp)));

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// 「讀取中」的轉圈不會停，不能 pumpAndSettle；換頁動畫要好幾個 frame。
  Future<void> pumpSome(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('首頁隱藏時，匯入完成返回第一個顯示的分頁', (tester) async {
    await db.userDao.saveTabPreferences(
      parseTabPreferences('-home,rating,songs'),
    );
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    await tap(tester, '匯入');
    expect(find.text('匯入完成'), findsOneWidget);
    await tap(tester, '返回分頁');
    expect(find.byType(ImportScreen), findsNothing);
    final router = containerOf(tester).read(routerProvider);
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.rating,
    );
  });

  testWidgets('冷啟動：打開匯入頁顯示內容，按匯入後看首頁', (tester) async {
    inbox.item = good(
      'a',
      exportFile(
        region: NetRegion.jp,
        exportedAt: now.toUtc(),
        name: 'NEKO',
        rating: 12345,
        records: [
          netRecord('Saika', achievement: 1000000),
          netRecord('沒有這首歌', achievement: 900000),
          netRecord('沒玩過'),
        ],
        plays: [netPlay('沒有這首歌', playedAt: now)],
      ),
    );
    await pumpApp(tester);
    expect(find.byType(ImportScreen), findsOneWidget);
    for (final text in [
      'NEKO',
      '12345',
      '日版',
      '2026/12/24 16:00',
      '2 筆',
      '1 筆',
      '匯入後會切換到日版。',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byIcon(Icons.warning_amber), findsNothing);

    await tap(tester, '匯入');
    expect(find.text('匯入完成'), findsOneWidget);
    // 新增成績 2 筆、更新 0 筆、遊玩紀錄 1 筆
    expect(find.text('2 筆'), findsOneWidget);
    expect(find.text('0 筆'), findsOneWidget);
    expect(find.text('1 筆'), findsOneWidget);
    expect(find.text('算出的 Rating'), findsOneWidget);
    expect(find.text('12345'), findsOneWidget);
    expect(find.textContaining('有 1 筆成績對不到歌曲資料'), findsOneWidget);
    expect(find.textContaining('有 1 筆遊玩紀錄對不到歌曲資料'), findsOneWidget);
    expect(find.text('現在顯示日版的資料。'), findsOneWidget);

    await tap(tester, '看首頁');
    expect(find.byType(ImportScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('NEKO'), findsOneWidget);
    expect(containerOf(tester).read(importProvider), isNull);
  });

  testWidgets('按取消：回到首頁，什麼都沒寫；再分享一次還會打開', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    await tap(tester, '取消');
    expect(find.byType(ImportScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await db.userDao.playerProfile(NetRegion.intl), isNull);

    inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    // 左上角的關閉和系統返回也一樣
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(importProvider), isNull);
    inbox.put(good('c', exportFile(exportedAt: now)));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen), findsNothing);
    expect(containerOf(tester).read(importProvider), isNull);
  });

  testWidgets('讀取中可以離開；開著時又收到，換成新的，不會多開一頁', (tester) async {
    final slow = Completer<ExportFile>();
    await pumpApp(tester);
    expect(find.byType(ImportScreen), findsNothing);
    inbox.put(shared('slow', () => slow.future));
    await pumpSome(tester);
    expect(find.text('正在讀取檔案…'), findsOneWidget);

    inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen, skipOffstage: false), findsNothing);

    inbox.put(shared('slow', () => slow.future));
    await pumpSome(tester);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    slow.complete(exportFile(exportedAt: now));
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('不能用的檔案：說明原因；看教學，教學頁開著時收到新檔會再打開匯入頁', (tester) async {
    inbox.item = const SharedError(SharedErrorKind.notFile);
    await pumpApp(tester);
    expect(find.text('這個檔案不能匯入'), findsOneWidget);
    expect(find.textContaining('這不是 mai-app 的匯出檔'), findsOneWidget);
    expect(find.text('app 裡的資料沒有變。'), findsOneWidget);

    await tap(tester, '看匯出教學');
    expect(find.byType(ChromeGuideScreen), findsOneWidget);
    expect(find.byType(ImportScreen, skipOffstage: false), findsNothing);
    inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    await tap(tester, '取消');
    expect(find.byType(ChromeGuideScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('從教學頁出去、分享錯檔再看教學：回到同一頁，不會疊上去', (tester) async {
    await pumpApp(tester);
    final router = containerOf(tester).read(routerProvider);
    unawaited(router.push(AppRoutes.sync));
    await tester.pumpAndSettle();
    unawaited(router.push(AppRoutes.syncChrome));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      inbox.put(const SharedError(SharedErrorKind.notFile));
      await tester.pumpAndSettle();
      await tap(tester, '看匯出教學');
      expect(find.byType(ImportScreen, skipOffstage: false), findsNothing);
      expect(
        find.byType(ChromeGuideScreen, skipOffstage: false),
        findsOneWidget,
      );
    }
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsOneWidget);
    expect(find.byType(ChromeGuideScreen), findsNothing);
  });

  testWidgets('匯入頁被別的程式關掉，下次分享還是會打開', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    final c = containerOf(tester);
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen), findsNothing);
    expect(c.read(importProvider), isNull);

    inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('登入頁在匯入頁下面完成登入：匯入頁不受影響，回去時登入頁才關', (tester) async {
    final web = FakeWebViewPlatform.install();
    await pumpApp(tester);
    final c = containerOf(tester);
    final router = c.read(routerProvider);
    unawaited(router.push(AppRoutes.sync));
    await tester.pumpAndSettle();
    unawaited(router.push(AppRoutes.syncLogin));
    await pumpSome(tester);
    expect(find.byType(NetLoginScreen), findsOneWidget);

    inbox.put(good('a', exportFile(exportedAt: now, name: 'A')));
    await pumpSome(tester);
    web.loadStop('https://maimaidx-eng.com/maimai-mobile/home/');
    await pumpSome(tester);
    expect(c.read(netSessionProvider(NetRegion.intl)), isNotNull);
    expect(find.byType(ImportScreen), findsOneWidget);
    expect(find.text('A'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(ImportScreen), findsNothing);
    expect(find.byType(NetLoginScreen, skipOffstage: false), findsNothing);
    expect(find.byType(SyncScreen), findsOneWidget);

    inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('登入頁在最上面完成登入：馬上關掉', (tester) async {
    final web = FakeWebViewPlatform.install();
    await pumpApp(tester);
    final c = containerOf(tester);
    final router = c.read(routerProvider);
    unawaited(router.push(AppRoutes.sync));
    await tester.pumpAndSettle();
    unawaited(router.push(AppRoutes.syncLogin));
    await pumpSome(tester);
    web.loadStop('https://maimaidx-eng.com/maimai-mobile/home/');
    await tester.pumpAndSettle();
    expect(c.read(netSessionProvider(NetRegion.intl)), isNotNull);
    expect(find.byType(NetLoginScreen, skipOffstage: false), findsNothing);
    expect(find.byType(SyncScreen), findsOneWidget);
  });

  testWidgets('警告：檔案時間比現在晚，而且會寫成績時才提醒', (tester) async {
    final ahead = now.add(const Duration(days: 1));
    inbox.item = good('a', exportFile(exportedAt: ahead));
    await pumpApp(tester);
    // 第一次匯入，沒有成績會被蓋掉
    expect(find.byIcon(Icons.warning_amber), findsNothing);
    await tap(tester, '匯入');

    // 同一個檔案，過一小時再分享：時間又變成「現在」，認不出是同一個
    now = now.add(const Duration(hours: 1));
    inbox.put(good('a', exportFile(exportedAt: ahead)));
    await tester.pumpAndSettle();
    expect(find.textContaining('時間比現在晚'), findsOneWidget);
    expect(find.textContaining('可能會蓋掉較新的成績'), findsOneWidget);
    expect(enabled(tester, '匯入'), isTrue);
  });

  testWidgets('警告：名稱不同、檔案比較舊、超過 7 天；還是可以匯入', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now, name: 'A'));
    await pumpApp(tester);
    await tap(tester, '匯入');
    inbox.put(
      good(
        'b',
        exportFile(
          exportedAt: now.subtract(const Duration(days: 8)),
          name: 'B',
          plays: [netPlay('Saika', playedAt: now)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.warning_amber), findsNWidgets(3));
    expect(find.textContaining('跟 app 裡國際版的「A」不同'), findsOneWidget);
    expect(
      find.textContaining('比 app 裡的成績舊（上次同步 2026/12/24 16:00）'),
      findsOneWidget,
    );
    expect(find.textContaining('只會補上沒存過的遊玩紀錄。'), findsOneWidget);
    expect(find.textContaining('超過 7 天'), findsOneWidget);
    // 已經在看國際版，不用說會切換
    expect(find.textContaining('匯入後會切換'), findsNothing);

    await tap(tester, '匯入');
    expect(find.text('這個檔案比 app 裡的成績舊，成績沒有變。'), findsOneWidget);
    expect(find.text('算出的 Rating'), findsNothing);
    expect(find.text('1 筆'), findsOneWidget);
  });

  testWidgets('匯入過的檔案再匯入：說明已經匯入過', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    await tap(tester, '匯入');
    inbox.put(good('a', exportFile(exportedAt: now)));
    await tester.pumpAndSettle();
    expect(find.textContaining('已經匯入過，再匯入一次成績不會變'), findsOneWidget);
    await tap(tester, '匯入');
    expect(find.text('這個檔案已經匯入過，成績沒有變。'), findsOneWidget);
  });

  testWidgets('寫入失敗：顯示原因和資料沒變，可以再按', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    await db.customStatement('ALTER TABLE plays RENAME TO plays_x');
    files['a'] = () async => exportFile(exportedAt: now);
    inbox.put(
      good(
        'a',
        exportFile(
          exportedAt: now,
          plays: [netPlay('Saika', playedAt: now)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, '匯入');
    expect(find.text('寫入資料庫失敗，請再試一次。'), findsOneWidget);
    expect(find.text('沒有匯入，app 裡的資料沒有變。'), findsOneWidget);
    expect(await db.userDao.playerProfile(NetRegion.intl), isNull);

    await db.customStatement('ALTER TABLE plays_x RENAME TO plays');
    await tap(tester, '匯入');
    expect(find.text('匯入完成'), findsOneWidget);
  });

  testWidgets('同步進行中：不能按匯入；登入著另一區，匯入後不會登出', (tester) async {
    await pumpApp(tester);
    final c = containerOf(tester);
    await c.read(netRegionProvider.notifier).select(NetRegion.jp);
    c
        .read(netSessionProvider(NetRegion.jp).notifier)
        .loggedIn(
          NetSession(
            region: NetRegion.jp,
            cookies: const [NetCookie(name: 'n', value: 'v')],
            loggedInAt: now,
          ),
        );
    unawaited(c.read(netPlayerProvider(NetRegion.jp).notifier).fetch());
    inbox.put(good('a', exportFile(exportedAt: now)));
    await tester.pumpAndSettle();
    expect(find.text('app 正在同步，等它完成才能匯入。'), findsOneWidget);
    expect(enabled(tester, '匯入'), isFalse);
    expect(enabled(tester, '取消'), isTrue);

    player.completer.complete(const NetPlayer(name: 'JP', rating: 1));
    // 存資料庫要好幾輪，不能直接 await（假時間不會自己走）
    await pumpSome(tester);
    expect(c.read(syncBusyProvider), isFalse);
    expect(find.text('app 正在同步，等它完成才能匯入。'), findsNothing);
    expect(find.text('匯入後會切換到國際版。'), findsOneWidget);
    await tap(tester, '匯入');
    expect(find.text('現在顯示國際版的資料。'), findsOneWidget);
    expect(c.read(netRegionProvider), NetRegion.intl);
    expect(c.read(netSessionProvider(NetRegion.jp)), isNotNull);
  });

  testWidgets('寫入中：按鈕停用，不能返回', (tester) async {
    inbox.item = good('a', exportFile(exportedAt: now));
    await pumpApp(tester);
    // 佔住資料庫的交易，寫入會停在等待
    final gate = Completer<void>();
    final hold = db.transaction(() => gate.future);
    await tester.tap(find.text('匯入'));
    await tester.pump();
    expect(find.text('匯入中…'), findsOneWidget);
    expect(enabled(tester, '匯入中…'), isFalse);
    expect(enabled(tester, '取消'), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('匯入中…'), findsOneWidget);

    gate.complete();
    await hold;
    await tester.pumpAndSettle();
    expect(find.text('匯入完成'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('360x640、字級 1.3：每種狀態都不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    inbox.item = SharedError(SharedErrorKind.notFile);
    await pumpApp(tester);
    expect(find.text('這個檔案不能匯入'), findsOneWidget);
    final full = exportFile(
      exportedAt: now,
      name: 'ＷＷＷＷＷＷＷＷ',
      rating: 16789,
      records: [
        netRecord('Saika', achievement: 1000000),
        netRecord('沒有這首歌', achievement: 900000),
      ],
      plays: [netPlay('沒有這首歌', playedAt: now)],
    );
    inbox.put(good('a', full));
    await tester.pumpAndSettle();
    await tap(tester, '匯入');
    expect(find.text('匯入完成'), findsOneWidget);
    inbox.put(
      good(
        'b',
        exportFile(
          exportedAt: now.subtract(const Duration(days: 30)),
          name: 'ＭＭＭＭＭＭＭＭ',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.warning_amber), findsNWidgets(3));
    // 前一個畫面捲到底了，換成新檔要回到最上面
    expect(
      tester.getRect(find.byKey(const Key('import-preview'))).top,
      greaterThan(0),
    );
    await tap(tester, '匯入');
    expect(find.text('匯入完成'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
