// 單曲頁的遊玩次數：還沒查詢、查過、查詢後又玩過、沒玩過、更新、登入、錯誤。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_music_detail_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/play_stats.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/song_detail/difficulty_tabs.dart';
import 'package:mai_app/features/song_detail/song_detail_screen.dart';
import 'package:mai_app/providers/net_job_provider.dart';
import 'package:mai_app/providers/net_play_stats_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/play_stats_provider.dart';
import 'package:mai_app/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';
import '../support/fake_music_detail.dart';

const _category = 'オンゲキ＆CHUNITHM';
const _intl = NetRegion.intl;

void main() {
  late AppDatabase db;
  late FakeMusicDetailSource site;
  final now = DateTime(2026, 12, 24, 21);
  final official = DateTime(2026, 12, 20, 20, 10);

  setUp(() {
    db = openTestDatabase();
    site = FakeMusicDetailSource()
      ..playCount = 7
      ..lastPlayedAt = official.toUtc()
      ..list = (_) => [listRow('TRUST', type: 'std', category: _category)];
  });
  tearDown(() => db.close());

  Future<void> best({String difficulty = 'master'}) =>
      db.recordsDao.upsertBestRecords([
        BestRecordInput(
          songId: 'TRUST',
          type: 'std',
          difficulty: difficulty,
          achievement: 1000000,
          rawTitle: 'TRUST',
        ),
      ], region: _intl);

  Future<void> play(DateTime at, {NetRegion region = _intl}) =>
      db.recordsDao.insertPlays([
        PlayInput(
          playedAt: at,
          track: 1,
          songId: 'TRUST',
          type: 'std',
          difficulty: 'master',
          achievement: 1000000,
          rawTitle: 'TRUST',
          isNewBest: false,
        ),
      ], region: region);

  Future<void> fetched({NetRegion region = _intl, int count = 12}) =>
      db.playStatsDao.savePage(
        region: region,
        songId: 'TRUST',
        type: 'std',
        charts: {'master': (playCount: count, lastPlayedAt: official)},
        fetchedAt: DateTime(2026, 12, 21, 9),
      );

  Future<void> open(
    WidgetTester tester, {
    NetRegion region = _intl,
    Size size = const Size(400, 2000),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(db: db),
          netMusicDetailOpenerProvider.overrideWithValue((_) async => site),
          playStatsClockProvider.overrideWithValue(() => now),
          netSyncWaitProvider.overrideWithValue((_) async {}),
        ],
        child: MaterialApp.router(
          theme: buildMaiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => SongDetailScreen(
                  region: region,
                  songId: 'TRUST',
                  type: ChartType.std,
                  difficulty: Difficulty.master,
                ),
              ),
              GoRoute(
                path: AppRoutes.syncLogin,
                builder: (context, state) => Scaffold(
                  body: Text('login:${AppRoutes.regionOf(state.uri).name}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(SongDetailScreen)));

  Future<void> login(WidgetTester tester) async {
    container(tester)
        .read(netSessionProvider(_intl).notifier)
        .loggedIn(
          NetSession(
            region: _intl,
            cookies: const [NetCookie(name: 'n', value: 'v')],
            loggedInAt: now,
          ),
        );
    await tester.pumpAndSettle();
  }

  /// [label] 那一列右邊的值；沒有這一列是 null。
  String? valueOf(WidgetTester tester, String label) => tester
      .widgetList<ValueRow>(find.byType(ValueRow))
      .where((r) => r.label == label)
      .firstOrNull
      ?.value;

  Finder button(String label) => find.widgetWithText(OutlinedButton, label);

  testWidgets('還沒查詢：不顯示 0 次；最後遊玩用同步到的', (tester) async {
    await best();
    await play(DateTime(2026, 12, 23, 20, 5));
    await open(tester);
    expect(valueOf(tester, '遊玩次數'), '還沒查詢');
    expect(valueOf(tester, '最後遊玩'), '2026/12/23 20:05');
    expect(find.textContaining('查詢於'), findsNothing);
  });

  testWidgets('查過：次數、官方的最後遊玩時間、查詢時間；沒列出的難度是沒玩過', (tester) async {
    await best();
    // 官方在整道結束時才記，比遊玩紀錄晚
    await play(DateTime(2026, 12, 20, 20, 2));
    await fetched();
    await open(tester);
    expect(valueOf(tester, '遊玩次數'), '12 次');
    expect(valueOf(tester, '最後遊玩'), dateTimeLabel(official));
    expect(find.text('遊玩次數查詢於 2026/12/21 09:00'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(DifficultyTabs),
        matching: find.text('EXP'),
      ),
    );
    await tester.pumpAndSettle();
    expect(valueOf(tester, '遊玩次數'), '沒玩過');
    expect(valueOf(tester, '最後遊玩'), isNull);
  });

  testWidgets('查詢後又玩過：最後遊玩用同步到的，並說明', (tester) async {
    await best();
    await best(difficulty: 'expert');
    await play(DateTime(2026, 12, 23, 20, 5));
    await fetched();
    await open(tester);
    expect(valueOf(tester, '遊玩次數'), '12 次');
    expect(valueOf(tester, '最後遊玩'), '2026/12/23 20:05');
    expect(find.textContaining('之後又玩過'), findsOneWidget);

    // 有成績但官方那一頁沒列：查詢之後才玩的，不能說沒玩過
    await tester.tap(
      find.descendant(
        of: find.byType(DifficultyTabs),
        matching: find.text('EXP'),
      ),
    );
    await tester.pumpAndSettle();
    expect(valueOf(tester, '遊玩次數'), '待更新');
  });

  testWidgets('別首歌存入遊玩次數時不重建這張卡的摘要', (tester) async {
    await best();
    await fetched();
    await open(tester);
    final count = find.widgetWithText(ValueRow, '遊玩次數');
    final before = tester.widget<ValueRow>(count);
    final provider = container(tester).read(playStatsProvider(_intl).notifier);

    provider.pageSaved('Link', 'std', {
      'master': PlayStats(playCount: 2, lastPlayedAt: official, fetchedAt: now),
    }, now);
    await tester.pumpAndSettle();
    expect(tester.widget<ValueRow>(count), same(before));

    provider.pageSaved('TRUST', 'std', {
      'master': PlayStats(playCount: 3, lastPlayedAt: official, fetchedAt: now),
    }, now);
    await tester.pumpAndSettle();
    expect(valueOf(tester, '遊玩次數'), '3 次');
  });

  testWidgets('兩區分開', (tester) async {
    await fetched(region: NetRegion.jp, count: 3);
    await open(tester);
    expect(valueOf(tester, '遊玩次數'), '還沒查詢');
    await tester.pumpWidget(const SizedBox());
    await open(tester, region: NetRegion.jp);
    expect(valueOf(tester, '遊玩次數'), '3 次');
  });

  testWidgets('沒登入：按鈕帶去登入這一區', (tester) async {
    await best();
    await open(tester);
    expect(button('更新遊玩次數'), findsNothing);
    await tester.tap(button('登入後更新遊玩次數'));
    await tester.pumpAndSettle();
    expect(find.text('login:intl'), findsOneWidget);
  });

  testWidgets('更新：抓的時候顯示進度、不能再按，抓完換成新的', (tester) async {
    await best();
    await fetched();
    final page = Completer<NetMusicDetail?>();
    site.detail = (_) => page.future;
    await open(tester);
    await login(tester);
    await tester.tap(button('更新遊玩次數'));
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(button('正在抓遊玩次數…')).onPressed, isNull);
    expect(find.textContaining('完成後才能更新'), findsNothing);
    expect(valueOf(tester, '遊玩次數'), '12 次');

    page.complete(null);
    await tester.pumpAndSettle();
    expect(valueOf(tester, '遊玩次數'), '7 次');
    expect(find.text('遊玩次數查詢於 2026/12/24 21:00'), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(button('更新遊玩次數')).onPressed,
      isNotNull,
    );
  });

  testWidgets('更新失敗：顯示原因，原本的數字留著', (tester) async {
    await best();
    await fetched();
    site.detail = (_) async =>
        throw const NetFetchException(NetFetchErrorKind.network);
    await open(tester);
    await login(tester);
    await tester.tap(button('更新遊玩次數'));
    await tester.pumpAndSettle();
    expect(
      find.text(const NetFetchException(NetFetchErrorKind.network).message),
      findsOneWidget,
    );
    expect(valueOf(tester, '遊玩次數'), '12 次');
  });

  testWidgets('登入失效：說明，並帶去重新登入', (tester) async {
    await best();
    site.detail = (_) async =>
        throw const NetFetchException(NetFetchErrorKind.sessionExpired);
    await open(tester);
    await login(tester);
    await tester.tap(button('更新遊玩次數'));
    await tester.pumpAndSettle();
    expect(find.textContaining('登入已失效'), findsOneWidget);
    expect(button('更新遊玩次數'), findsNothing);
    await tester.tap(button('重新登入'));
    await tester.pumpAndSettle();
    expect(find.text('login:intl'), findsOneWidget);
  });

  testWidgets('別的工作在跑：不能更新並說明', (tester) async {
    await best();
    await open(tester);
    await login(tester);
    container(tester)
        .read(netJobProvider.notifier)
        .begin(NetRegion.jp, NetJobKind.sync);
    await tester.pumpAndSettle();
    expect(tester.widget<OutlinedButton>(button('更新遊玩次數')).onPressed, isNull);
    expect(find.textContaining('完成後才能更新'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出', (tester) async {
      await best();
      await play(DateTime(2026, 12, 23, 20, 5));
      await fetched(count: 1234);
      await open(tester, size: const Size(360, 640), textScale: scale);
      await login(tester);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('1234 次'), findsOneWidget);
      expect(tester.getSize(button('更新遊玩次數')).height, greaterThanOrEqualTo(44));
      expect(find.text('同步到的紀錄 1 筆，官方只提供最近 50 筆。'), findsOneWidget);
    });
  }
}
