// 「補抓遊玩次數」：還剩幾首、預估時間、登入、開始、停止、接著抓、不溢出。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/sync/play_stats_screen.dart';
import 'package:mai_app/features/sync/play_stats_status.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/net_job_provider.dart';
import 'package:mai_app/providers/net_play_stats_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';
import '../support/fake_music_detail.dart';

GoRouter _router() => GoRouter(
  initialLocation: AppRoutes.playStats,
  routes: [
    GoRoute(
      path: AppRoutes.playStats,
      builder: (context, state) => const PlayStatsScreen(),
    ),
    GoRoute(
      path: AppRoutes.syncLogin,
      builder: (context, state) =>
          Scaffold(body: Text('login:${AppRoutes.regionOf(state.uri).name}')),
    ),
  ],
);

void main() {
  late AppDatabase db;
  late FakeMusicDetailSource site;
  final clock = FakeClock(DateTime.utc(2026, 12, 24, 12));

  /// 四首有成績的歌，照抓的順序。
  const songs = ['Fraq', 'Saika', 'Trust', 'CiRCLE CAMPAiGN'];

  setUp(() async {
    db = openTestDatabase();
    site = FakeMusicDetailSource()
      ..list = (_) => [for (final s in songs) listRow(s)];
    await db.recordsDao.upsertBestRecords([
      for (final (i, s) in songs.indexed)
        BestRecordInput(
          songId: s,
          type: 'dx',
          difficulty: 'master',
          achievement: 500000 - i,
          rawTitle: s,
        ),
    ], region: NetRegion.intl);
  });
  tearDown(() => db.close());

  Widget wrap({double textScale = 1.0}) => ProviderScope(
    overrides: [
      ...testAppOverrides(db: db),
      netMusicDetailOpenerProvider.overrideWithValue((_) async => site),
      playStatsClockProvider.overrideWithValue(clock.now),
      netSyncWaitProvider.overrideWithValue((_) async {}),
    ],
    child: MaterialApp.router(
      theme: buildMaiTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      routerConfig: _router(),
    ),
  );

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(PlayStatsScreen)));

  void login(WidgetTester tester) =>
      container(tester)
          .read(netSessionProvider(NetRegion.intl).notifier)
          .loggedIn(
            NetSession(
              region: NetRegion.intl,
              cookies: const [NetCookie(name: 'n', value: 'v')],
              loggedInAt: DateTime(2026, 12, 24),
            ),
          );

  /// 進度會一直動，不能 pumpAndSettle。
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  bool canStart(WidgetTester tester) =>
      tester
          .widget<ButtonStyleButton>(find.widgetWithText(FilledButton, '開始'))
          .onPressed !=
      null;

  testWidgets('沒登入：看得到剩幾首，引導去登入那一區', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('國際版'), findsOneWidget);
    expect(find.text('4 首'), findsOneWidget);
    expect(find.text('不到 1 分鐘'), findsOneWidget);
    expect(find.text('開始'), findsNothing);
    await tester.tap(find.text('登入 maimai DX NET'));
    await tester.pumpAndSettle();
    expect(find.text('login:intl'), findsOneWidget);
  });

  testWidgets('開始 → 進度 → 停止 → 接著抓完', (tester) async {
    final gates = <Completer<void>>[];
    site.detail = (_) async {
      gates.add(Completer<void>());
      await gates.last.future;
      return null;
    };
    await tester.pumpWidget(wrap());
    login(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('開始'));
    await settle(tester);
    expect(find.text('遊玩次數：已抓 0／4 首'), findsOneWidget);
    expect(find.text('預估還要不到 1 分鐘。'), findsOneWidget);
    expect(find.text('開始'), findsNothing);

    await tester.tap(find.text('停止'));
    await tester.pump();
    expect(find.text('停止中…'), findsOneWidget);
    gates.last.complete();
    await tester.pumpAndSettle();
    expect(find.text('遊玩次數：抓了 1 首'), findsOneWidget);
    expect(find.text('已停止，還剩 3 首，下次從剩下的接著抓。'), findsOneWidget);
    expect(find.text('3 首'), findsOneWidget);

    site
      ..detail = null
      ..requests.clear();
    await tester.tap(find.text('開始'));
    await tester.pumpAndSettle();
    expect(site.details, songs.skip(1));
    expect(find.text('遊玩次數：抓了 3 首'), findsOneWidget);
    expect(find.text('0 首'), findsOneWidget);
    expect(canStart(tester), isFalse);
  });

  testWidgets('錯誤和跳過的首數都寫出來', (tester) async {
    site.detail = (song) => song.startsWith('Fraq')
        ? throw unreadablePage
        : throw const NetFetchException(NetFetchErrorKind.sessionExpired);
    await tester.pumpWidget(wrap());
    login(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('開始'));
    await tester.pumpAndSettle();
    expect(find.textContaining('遊玩次數：登入已失效'), findsOneWidget);
    expect(find.textContaining('跳過 1 首（讀不懂'), findsOneWidget);
    expect(find.textContaining('另外有 1 首'), findsOneWidget);
    expect(find.text('成績已經存好了，不受影響。'), findsNothing);

    // 登入失效：換成重新登入，登入後可以接著抓
    expect(find.text('開始'), findsNothing);
    login(tester);
    await tester.pumpAndSettle();
    expect(canStart(tester), isTrue);
    expect(find.text('重新登入'), findsNothing);
  });

  testWidgets('登入失效：「重新登入」帶去登入這一區', (tester) async {
    site.detail = (_) =>
        throw const NetFetchException(NetFetchErrorKind.sessionExpired);
    await tester.pumpWidget(wrap());
    login(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('開始'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新登入'));
    await tester.pumpAndSettle();
    expect(find.text('login:intl'), findsOneWidget);
  });

  testWidgets('別的工作在跑：不能開始，寫出原因', (tester) async {
    await tester.pumpWidget(wrap());
    login(tester);
    container(tester)
        .read(netJobProvider.notifier)
        .begin(NetRegion.jp, NetJobKind.sync);
    await tester.pumpAndSettle();
    expect(canStart(tester), isFalse);
    expect(find.byKey(const Key('play-stats-busy')), findsOneWidget);
  });

  testWidgets('沒有成績：說明先同步', (tester) async {
    await db.delete(db.bestRecords).go();
    await tester.pumpWidget(wrap());
    login(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('請先同步'), findsOneWidget);
    expect(canStart(tester), isFalse);
  });

  testWidgets('從設定頁進來；登入頁關掉會回到這一頁', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp(), db: db));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('設定'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('補抓遊玩次數'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayStatsScreen), findsOneWidget);
    expect(find.text('4 首'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(PlayStatsScreen), findsNothing);
  });

  testWidgets('360x640、字級 1.3 倍：每種狀態都不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> scroll() async {
      for (final dy in [-300.0, -300.0, 600.0]) {
        await tester.drag(find.byType(Scrollable).first, Offset(0, dy));
        await settle(tester);
        expect(tester.takeException(), isNull);
      }
    }

    final gate = Completer<void>();
    site.detail = (song) async {
      if (song.startsWith('Fraq')) throw unreadablePage;
      await gate.future;
      throw const NetFetchException(NetFetchErrorKind.http, statusCode: 503);
    };
    await tester.pumpWidget(wrap(textScale: 1.3));
    await tester.pumpAndSettle();
    await scroll();
    login(tester);
    await tester.pumpAndSettle();
    await scroll();
    await tester.ensureVisible(find.text('開始'));
    await tester.tap(find.text('開始'));
    await settle(tester);
    await scroll();
    gate.complete();
    await settle(tester);
    await scroll();
    expect(find.byKey(const Key('play-stats-error')), findsOneWidget);
  });

  test('預估時間的寫法', () {
    expect(playStatsTimeLabel(0), '不到 1 分鐘');
    expect(playStatsTimeLabel(24), '不到 1 分鐘');
    expect(playStatsTimeLabel(25), '約 1 分鐘');
    expect(playStatsTimeLabel(26), '約 2 分鐘');
    expect(playStatsTimeLabel(1500), '約 60 分鐘');
  });
}
