// 首頁切換日版／國際版的玩家卡（T22）：滑動、點切換鈕、其他分頁跟著換、重開還記得。
// 用整個 MaiApp 跑，兩區在資料庫裡各有自己的資料。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/heatmap_card.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/home/latest_play_day_card.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/net_sync_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';

/// 不會回來的玩家資料，讓同步一直停在第一頁。
class _NeverFetcher implements NetPlayerFetcher {
  @override
  Future<String> fetchFrameImage(NetSession session) async =>
      throw const NetFetchException(NetFetchErrorKind.parse);

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) => Future.any(const []);
}

void main() {
  late AppDatabase db;
  setUp(() => db = openTestDatabase());
  tearDown(() => db.close());

  /// 一區的資料：玩家資料、一筆成績、[plays] 筆遊玩紀錄（用筆數認是哪一區的）。
  Future<void> seed(
    NetRegion region, {
    required String name,
    required int plays,
    String? title,
  }) async {
    await db.userDao.savePlayerProfile(
      region: region,
      name: name,
      title: title,
      officialRating: 12345,
      fetchedAt: DateTime(2026, 12, 24),
    );
    await db.recordsDao.upsertBestRecords([
      const BestRecordInput(
        songId: 'TRUST',
        type: 'std',
        difficulty: 'master',
        achievement: 1005000,
        rawTitle: 'TRUST',
      ),
    ], region: region);
    await db.recordsDao.insertPlays([
      for (var i = 0; i < plays; i++)
        PlayInput(
          playedAt: DateTime(2026, 12, 20, 20, i * 5),
          track: 1,
          songId: 'TRUST',
          type: 'std',
          difficulty: 'master',
          achievement: 1005000,
          rawTitle: 'TRUST',
        ),
    ], region: region);
  }

  Future<void> seedBoth() async {
    await seed(NetRegion.intl, name: 'INTL', plays: 3);
    await seed(NetRegion.jp, name: 'JAPAN', plays: 5);
  }

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget app() => ProviderScope(
    // 每次都是新的 scope，跟重開 app 一樣
    key: UniqueKey(),
    overrides: [
      ...testAppOverrides(db: db),
      netPlayerFetcherProvider.overrideWithValue(_NeverFetcher()),
    ],
    child: const MaiApp(),
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaiApp)));

  final pager = find.byType(RegionPager);
  final strip = find.descendant(
    of: pager,
    matching: find.byType(SingleChildScrollView),
  );

  Finder segment(NetRegion r) => find.descendant(
    of: find.descendant(of: pager, matching: find.byType(Segmented<NetRegion>)),
    matching: find.text(r.label),
  );

  /// 露出比較多的那張卡。
  NetRegion visibleCard(WidgetTester tester) {
    final width = tester.view.physicalSize.width;
    double shown(NetRegion r) {
      final rect = tester.getRect(find.byKey(ValueKey(r)));
      return rect.right.clamp(0, width) - rect.left.clamp(0.0, width);
    }

    return shown(NetRegion.jp) > shown(NetRegion.intl)
        ? NetRegion.jp
        : NetRegion.intl;
  }

  /// 卡片、切換鈕、下面的熱力圖都是同一區；回傳是哪一區。
  NetRegion expectConsistent(WidgetTester tester) {
    final card = visibleCard(tester);
    expect(tester.widget<RegionPager>(pager).region, card);
    final total = tester.widget<HeatmapCard>(find.byType(HeatmapCard));
    expect(total.totalCount, card == NetRegion.intl ? 3 : 5);
    return card;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('點切換鈕：同一個 frame 整頁換過去；歌曲、Rating、紀錄頁一起換，標題旁標示區域', (tester) async {
    setSize(tester, const Size(400, 3000));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(expectConsistent(tester), NetRegion.intl);
    expect(find.text('INTL').hitTestable(), findsOneWidget);
    expect(find.text('JAPAN').hitTestable(), findsNothing);

    await tester.tap(segment(NetRegion.jp));
    await tester.pump();
    expect(expectConsistent(tester), NetRegion.jp);
    expect(find.text('JAPAN').hitTestable(), findsOneWidget);
    expect(find.text('INTL').hitTestable(), findsNothing);

    for (final region in NetRegion.values.reversed) {
      await openTab(tester, '首頁');
      await tester.tap(segment(region));
      await tester.pumpAndSettle();
      for (final (tab, screen) in [
        ('歌曲', SongsScreen),
        ('Rating', RatingScreen),
        ('紀錄', HistoryScreen),
      ]) {
        await openTab(tester, tab);
        final tag = find.descendant(
          of: find.byType(screen),
          matching: find.widgetWithText(Pill, region.label),
        );
        expect(tag, findsOneWidget, reason: '$screen ${region.label}');
      }
      expect(
        find.text(region == NetRegion.intl ? '1 首 · 3 次' : '1 首 · 5 次'),
        findsWidgets,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('左右滑也能切換；滑不到一半就彈回來', (tester) async {
    setSize(tester, const Size(400, 900));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.drag(strip, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(expectConsistent(tester), NetRegion.jp);
    expect(containerOf(tester).read(netRegionProvider), NetRegion.jp);
    expect(await db.userDao.savedNetRegion(), NetRegion.jp);

    final gesture = await tester.startGesture(tester.getCenter(strip));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(expectConsistent(tester), NetRegion.jp);
    // 停在整張卡的位置
    expect(tester.getRect(find.byKey(const ValueKey(NetRegion.jp))).left, 0);
  });

  testWidgets('快速來回滑、滑到一半點切換鈕：每一個 frame 卡片和下面都是同一區', (tester) async {
    setSize(tester, const Size(400, 900));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final seen = <NetRegion>{};
    final gesture = await tester.startGesture(tester.getCenter(strip));
    for (final dx in <double>[
      -30,
      -90,
      -90,
      -60,
      120,
      90,
      -150,
      160,
      -200,
      -60,
    ]) {
      await gesture.moveBy(Offset(dx, 0));
      await tester.pump(const Duration(milliseconds: 16));
      seen.add(expectConsistent(tester));
    }
    await gesture.up();
    expect(seen, NetRegion.values.toSet());

    for (var i = 0; i < 6; i++) {
      await tester.fling(strip, Offset(i.isEven ? 200 : -200, 0), 1500);
      for (var f = 0; f < 4; f++) {
        await tester.pump(const Duration(milliseconds: 16));
        expectConsistent(tester);
      }
      // 還在滑就點：以點的為準
      final pick = NetRegion.values[i % 3 == 0 ? 0 : 1];
      await tester.tap(segment(pick));
      await tester.pump();
      expect(expectConsistent(tester), pick);
      await tester.pumpAndSettle();
      expect(expectConsistent(tester), pick);
      expect(containerOf(tester).read(netRegionProvider), pick);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('重開 app 記得上次的區域，啟動時不會先閃出另一區', (tester) async {
    setSize(tester, const Size(400, 900));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(segment(NetRegion.jp));
    await tester.pumpAndSettle();

    await tester.pumpWidget(app());
    var frames = 0;
    for (; frames < 200; frames++) {
      if (pager.evaluate().isNotEmpty) {
        expect(tester.widget<RegionPager>(pager).region, NetRegion.jp);
        expect(visibleCard(tester), NetRegion.jp);
      }
      expect(find.text('INTL').hitTestable(), findsNothing);
      if (find.text('JAPAN').evaluate().isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(frames, lessThan(200));
    await tester.pumpAndSettle();
    expect(expectConsistent(tester), NetRegion.jp);
  });

  testWidgets('在同步頁點切換鈕、滑卡片換區，回首頁卡片也換了', (tester) async {
    setSize(tester, const Size(400, 900));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    Future<void> inSync(Future<void> Function() change) async {
      await tester.tap(find.byTooltip('同步成績'));
      await tester.pumpAndSettle();
      await change();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
    }

    final sync = find.byType(SyncScreen);
    await inSync(
      () => tester.tap(
        find.descendant(
          of: find.descendant(
            of: sync,
            matching: find.byType(Segmented<NetRegion>),
          ),
          matching: find.text('日版'),
        ),
      ),
    );
    expect(expectConsistent(tester), NetRegion.jp);

    await inSync(
      () => tester.fling(
        find.descendant(of: sync, matching: find.byType(RegionPager)),
        const Offset(300, 0),
        1000,
      ),
    );
    expect(expectConsistent(tester), NetRegion.intl);
  });

  testWidgets('捲到看不見再回來：卡片還是正在看的那一區', (tester) async {
    setSize(tester, const Size(400, 420));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(segment(NetRegion.jp));
    await tester.pumpAndSettle();
    final page = find
        .descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(page).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(visibleCard(tester), NetRegion.jp);
    expect(tester.widget<RegionPager>(pager).region, NetRegion.jp);
  });

  testWidgets('同步途中在首頁切換：標明正在同步哪一區', (tester) async {
    setSize(tester, const Size(400, 900));
    await seedBoth();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final notice = find.byKey(const Key('home-syncing'));
    expect(notice, findsNothing);
    final c = containerOf(tester);
    c
        .read(netSessionProvider(NetRegion.intl).notifier)
        .loggedIn(
          NetSession(
            region: NetRegion.intl,
            cookies: const [NetCookie(name: 'n', value: 'v')],
            loggedInAt: DateTime(2026, 12, 24),
          ),
        );
    c.read(netSyncProvider(NetRegion.intl).notifier).sync().ignore();
    for (final region in NetRegion.values) {
      await tester.tap(segment(region));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(notice).data, '正在同步國際版…');
    }
    c.read(netSessionProvider(NetRegion.intl).notifier).clear();
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  group('360x640、字級 1.3', () {
    Future<void> pumpSmall(WidgetTester tester) async {
      setSize(tester, const Size(360, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
    }

    testWidgets('兩張卡高度不同：不溢出、不截斷；沒同步過的那一區顯示它的「去同步」', (tester) async {
      // 長稱號的跑馬燈不會停，pumpAndSettle 等不完
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await seed(
        NetRegion.intl,
        name: 'ＷＷＷＷＷＷＷＷ',
        title: '很長很長很長很長很長很長很長很長很長的稱號',
        plays: 3,
      );
      await pumpSmall(tester);
      expect(tester.takeException(), isNull);
      final heights = <double>{};
      for (final region in NetRegion.values) {
        final card = tester.getRect(find.byKey(ValueKey(region)));
        heights.add(card.height);
        // 內容都在卡片裡，沒有超出去
        for (final e
            in find
                .descendant(
                  of: find.byKey(ValueKey(region)),
                  matching: find.byType(Text),
                )
                .evaluate()) {
          final box = e.renderObject! as RenderBox;
          final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
          expect(bottom, lessThan(card.bottom));
        }
      }
      expect(heights, hasLength(2));
      final intl = tester
          .getSize(find.byKey(const ValueKey(NetRegion.intl)))
          .height;
      final jp = tester
          .getSize(find.byKey(const ValueKey(NetRegion.jp)))
          .height;
      expect(tester.getSize(strip).height, intl);

      final gesture = await tester.startGesture(tester.getCenter(strip));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-70, 0));
      await tester.pump();
      final during = tester.getSize(strip).height;
      expect(
        during,
        inExclusiveRange(intl < jp ? intl : jp, intl > jp ? intl : jp),
      );
      await gesture.cancel();
      await tester.pumpAndSettle();

      await tester.tap(segment(NetRegion.jp));
      await tester.pumpAndSettle();
      expect(tester.getSize(strip).height, jp);
      expect(find.text('還沒有日版的成績').hitTestable(), findsOneWidget);
      expect(find.byType(LatestPlayDayCard), findsNothing);
      await tester.tap(find.text('去同步').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(SyncScreen), findsOneWidget);
      expect(find.textContaining('（日版）後'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('從卡片上開始上下捲：整頁捲動，不會換區', (tester) async {
      await seedBoth();
      await pumpSmall(tester);
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(HomeScreen),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      // 手指不會剛好垂直，歪一點也要捲得動
      await tester.dragFrom(tester.getCenter(strip), const Offset(40, -250));
      await tester.pumpAndSettle();
      expect(position.maxScrollExtent, greaterThan(0));
      expect(
        position.pixels,
        anyOf(greaterThan(150), closeTo(position.maxScrollExtent, 1)),
      );
      expect(containerOf(tester).read(netRegionProvider), NetRegion.intl);
      expect(tester.takeException(), isNull);
    });

    testWidgets('三個分頁的標題加區域標籤不溢出', (tester) async {
      await seedBoth();
      await pumpSmall(tester);
      for (final tab in ['歌曲', 'Rating', '紀錄']) {
        await openTab(tester, tab);
        expect(find.widgetWithText(Pill, '國際版'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  });
}
