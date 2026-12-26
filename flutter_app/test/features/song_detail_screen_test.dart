// 單曲頁：資料庫換成記憶體資料庫，歌曲用 fixture 的 16 首。
// 入口和返回用整個 MaiApp 跑。
import 'dart:convert';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/domain_mapping.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/history/play_detail_screen.dart';
import 'package:mai_app/features/history/play_day_card.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/rating/suggestion_card.dart';
import 'package:mai_app/features/song_detail/song_record_card.dart';
import 'package:mai_app/features/song_detail/difficulty_tabs.dart';
import 'package:mai_app/features/song_detail/song_detail_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';
import '../support/song_filters.dart';

const _link2 = 'Link（niconico＆ボーカロイド）';
const _dxStd = '君の知らない物語';

BestRecordInput _best(
  String songId, {
  String type = 'std',
  String difficulty = 'master',
  int achievement = 1000000,
  String? fc,
  String? fs,
  int? dxScore,
  int? dxScoreMax,
}) => BestRecordInput(
  songId: songId,
  type: type,
  difficulty: difficulty,
  achievement: achievement,
  fc: fc,
  fs: fs,
  dxScore: dxScore,
  dxScoreMax: dxScoreMax,
  rawTitle: songId,
);

PlayInput _play(
  String? songId,
  DateTime at, {
  String title = 'x',
  String type = 'std',
  String difficulty = 'master',
  int achievement = 1000000,
  bool best = false,
}) => PlayInput(
  playedAt: at,
  track: 1,
  songId: songId,
  type: type,
  difficulty: difficulty,
  achievement: achievement,
  rawTitle: songId ?? title,
  isNewBest: best,
);

/// sample 歌曲資料，[titles] 的歌改名（id 和曲名一起改），[artists] 換藝術家。
CatalogImporter _renamed(
  Map<String, String> titles, {
  Map<String, String> artists = const {},
}) {
  final json = loadCatalogSampleJson();
  for (final s in (json['songs']! as List).cast<Map<String, Object?>>()) {
    if (artists[s['id']] case final artist?) s['artist'] = artist;
    if (titles[s['id']] case final title?) {
      s['id'] = title;
      s['title'] = title;
    }
  }
  final bytes = utf8.encode(jsonEncode(json));
  return (db) => importCatalogIfChanged(
    db,
    loadBytes: () async => bytes,
    decode: decodeCatalogInline,
  );
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late AppDatabase db;
  setUp(() => db = openTestDatabase());
  tearDown(() => db.close());

  Widget page(
    String songId, {
    NetRegion region = NetRegion.intl,
    ChartType? type = ChartType.std,
    Difficulty? difficulty = Difficulty.master,
    CatalogImporter? importer,
    double textScale = 1,
  }) => withTestProviders(
    MaterialApp(
      theme: buildMaiTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: SongDetailScreen(
        key: ValueKey((songId, region)),
        region: region,
        songId: songId,
        type: type,
        difficulty: difficulty,
      ),
    ),
    db: db,
    importer: importer,
  );

  SongRecordCard card(WidgetTester tester) =>
      tester.widget<SongRecordCard>(find.byType(SongRecordCard));

  Chart shown(WidgetTester tester) => card(tester).detail.chart;

  void expectLamp(WidgetTester tester, String label, Color? fill) {
    final semantics = find.bySemanticsLabel(
      '$label ${fill == null ? '未達成' : '達成'}',
    );
    expect(semantics, findsOneWidget);
    final lamp = find.descendant(
      of: semantics,
      matching: find.byType(Container),
    );
    expect(tester.getSize(lamp), const Size(44, 28));
    final box = tester.widget<Container>(lamp).decoration! as BoxDecoration;
    expect(box.color, fill);
    expect((box.border! as Border).top.color, fill ?? MaiColors.dark.textMuted);
    expect(
      tester
          .widget<Text>(find.descendant(of: lamp, matching: find.text(label)))
          .style!
          .color,
      fill == null ? MaiColors.dark.textMuted : MaiColors.dark.onBadge,
    );
  }

  List<Difficulty> tabs(WidgetTester tester) => [
    for (final c
        in tester.widget<DifficultyTabs>(find.byType(DifficultyTabs)).charts)
      c.difficulty,
  ];

  Future<void> tapDifficulty(WidgetTester tester, String short) async {
    await tester.tap(
      find.descendant(
        of: find.byType(DifficultyTabs),
        matching: find.text(short),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('宴單曲頁顯示 Buddy 合計達成率與評價，不顯示定數或 Rating', (tester) async {
    _setSize(tester, const Size(360, 640));
    const id = '[協]ラグトレイン';
    await db.recordsDao.upsertBestRecords([
      _best(id, type: 'utage', difficulty: 'utage', achievement: 2009999),
    ], region: NetRegion.intl);
    await db.recordsDao.insertPlays([
      _play(
        id,
        DateTime(2026, 12, 22),
        type: 'utage',
        difficulty: 'utage',
        achievement: 1975000,
      ),
    ], region: NetRegion.intl);
    await tester.pumpWidget(
      page(
        id,
        type: ChartType.utage,
        difficulty: Difficulty.utage,
        importer: fixtureImporter('assets/catalog.json'),
        textScale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Buddy'), findsOneWidget);
    expect(find.text('200.9999%'), findsOneWidget);
    expect(find.text('SSS'), findsOneWidget);
    for (final label in ['定數', '暫定', 'B50']) {
      expect(find.textContaining(label), findsNothing);
    }
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('S+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  group('內容', () {
    testWidgets('沒玩過、只有 STD：未遊玩，不顯示 0%；沒有類型切換', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await db.recordsDao.upsertBestRecords([
        _best('Link'),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page('TRUST'));
      await tester.pumpAndSettle();

      expect(find.text('TRUST'), findsOneWidget);
      expect(find.text('オンゲキ＆CHUNITHM'), findsOneWidget);
      expect(find.text('BPM 190'), findsOneWidget);
      expect(find.text('MiLK/STD'), findsOneWidget);
      expect(find.text('13 / 13.1'), findsOneWidget);
      final pills = {
        for (final label in ['オンゲキ＆CHUNITHM', 'BPM 190', 'MiLK/STD'])
          tester.getCenter(find.text(label)).dy,
      };
      expect(pills, hasLength(1), reason: '三個標籤在同一行');
      expect(find.text('未遊玩'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.text('同步到的紀錄 0 筆，官方只提供最近 50 筆。'), findsOneWidget);
      expect(find.byType(Segmented<ChartType>), findsNothing);
      expect(find.byType(SyncPrompt), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('這一區沒同步過：引導去同步', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await tester.pumpWidget(page('TRUST', region: NetRegion.jp));
      await tester.pumpAndSettle();
      expect(find.text('還沒有日版的成績'), findsOneWidget);
    });

    testWidgets('有成績：達成率、評價、Rating、DX Score、燈號和遊玩摘要合在同一張卡', (tester) async {
      _setSize(tester, const Size(600, 2000));
      await db.recordsDao.upsertBestRecords([
        _best(
          'TRUST',
          achievement: 1005113,
          fc: 'fcp',
          fs: 'fdx',
          dxScore: 2345,
          dxScoreMax: 2500,
        ),
        _best('Link', difficulty: 'remaster', achievement: 1005000),
      ], region: NetRegion.intl);
      await db.recordsDao.insertPlays([
        _play('TRUST', DateTime(2025, 1, 2, 3, 4), achievement: 990000),
        _play('TRUST', DateTime(2026, 12, 23, 20, 5), best: true),
        _play('TRUST', DateTime(2026, 12, 24), difficulty: 'expert'),
        _play('Link', DateTime(2026, 12, 24)),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page('TRUST'));
      await tester.pumpAndSettle();

      expect(find.text('100.5113%'), findsOneWidget);
      expect(find.text('SSS+'), findsOneWidget);
      expect(find.text('${chartRating(13.1, 100.5113)}'), findsOneWidget);
      expect(find.text('B50'), findsNothing);
      expect(find.text('遊玩紀錄'), findsNothing);
      expect(find.text('2345/2500'), findsOneWidget);
      expect(find.text('3★'), findsOneWidget);
      expectLamp(tester, 'FC+', MaiColors.dark.positive);
      expectLamp(tester, 'FDX', MaiColors.dark.std);
      expect(
        tester.getCenter(find.text('FC+')).dy,
        tester.getCenter(find.text('FDX')).dy,
      );
      expect(
        tester.getCenter(find.text('SSS+')).dy,
        tester.getCenter(find.text('FC+')).dy,
      );
      expect(
        tester.getCenter(find.text('100.5113%')).dy,
        closeTo(tester.getCenter(find.text('FC+')).dy, 1),
      );
      expect(
        tester.getTopRight(find.text('SSS+')).dx,
        lessThan(tester.getTopLeft(find.text('FC+')).dx),
      );
      // 2x2：Rating、DX Score 一列，Count、Last Played 一列
      Offset at(String label) => tester.getTopLeft(find.text(label));
      expect(at('Rating').dy, at('DX Score').dy);
      expect(at('Count').dy, at('Last Played').dy);
      expect(at('Rating').dx, at('Count').dx);
      expect(at('DX Score').dx, at('Last Played').dx);
      expect(at('Rating').dy, lessThan(at('Count').dy));
      for (final label in ['FC', 'AP', 'AP+', 'SYNC', 'FS', 'FS+', 'FDX+']) {
        expect(find.text(label), findsNothing);
      }
      expect(find.text('2026/12/23'), findsOneWidget); // Last Played 只到日期
      expect(find.text('2026/12/23 20:05'), findsOneWidget);
      expect(find.text('2025/1/2 03:04'), findsOneWidget);
      final recordCard = find.descendant(
        of: find.byType(SongRecordCard),
        matching: find.byType(AppCard),
      );
      expect(recordCard, findsOneWidget);
      for (final text in [
        '2345/2500',
        '3★',
        'Count',
        'Last Played',
        '同步到的紀錄 2 筆，官方只提供最近 50 筆。',
      ]) {
        expect(
          find.descendant(of: recordCard, matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: recordCard, matching: find.text('新紀錄')),
        findsNothing,
      );
      expect(find.text('新紀錄'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('2026/12/23 20:05')).dy,
        lessThan(tester.getTopLeft(find.text('2025/1/2 03:04')).dy),
      );
    });

    for (final (score, max, expected, stars) in [
      (2690, 3147, '2690/3147', '1★'),
      (0, 3147, '0/3147', '0★'),
      (2690, null, '2690', null),
      (2690, 0, '2690', null),
      (2690, -1, '2690', null),
      (null, 3147, '沒有資料', null),
    ]) {
      testWidgets('DX Score：$score、上限 $max 顯示 $expected', (tester) async {
        await db.recordsDao.upsertBestRecords([
          _best('TRUST', dxScore: score, dxScoreMax: max),
        ], region: NetRegion.intl);
        await tester.pumpWidget(page('TRUST'));
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
        expect(
          find.textContaining('★'),
          stars == null ? findsNothing : findsOneWidget,
        );
        if (stars != null) expect(find.text(stars), findsOneWidget);
      });
    }

    testWidgets('有遊玩紀錄、沒有最佳成績：不說未遊玩', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await db.recordsDao.insertPlays([
        _play('TRUST', DateTime(2026, 12, 23)),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page('TRUST'));
      await tester.pumpAndSettle();
      expect(find.text('未遊玩'), findsNothing);
      expect(find.text('還沒有同步到最佳成績'), findsOneWidget);
    });

    testWidgets('DX＋STD：可以切換，版本、等級、成績跟著換；沒定數標暫定', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await db.recordsDao.upsertBestRecords([
        _best(_dxStd, type: 'dx', achievement: 980000),
        _best(_dxStd, achievement: 1010000, fc: 'app', fs: 'fsp'),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page(_dxStd, type: ChartType.dx));
      await tester.pumpAndSettle();
      expect(shown(tester).type, ChartType.dx);
      expect(find.text('Deluxe+/DX'), findsOneWidget);
      expect(find.text('Rating（暫定）'), findsOneWidget);
      expect(find.text('98.0000%'), findsOneWidget);
      expectLamp(tester, 'FC', null);
      expectLamp(tester, 'SYNC', null);
      expect(find.text('沒有資料'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(Segmented<ChartType>),
          matching: find.text('STD'),
        ),
      );
      await tester.pumpAndSettle();
      expect(shown(tester).type, ChartType.std);
      expect(find.text('GreeN/STD'), findsOneWidget);
      expect(find.text('Rating（暫定）'), findsOneWidget);
      expect(find.text('101.0000%'), findsOneWidget);
      expectLamp(tester, 'AP+', MaiColors.dark.advanced);
      expectLamp(tester, 'FS+', MaiColors.dark.std);
    });

    testWidgets('有 Re:MASTER 和同名歌 Link：各自的譜面和成績', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await db.recordsDao.upsertBestRecords([
        _best('Link', difficulty: 'remaster', achievement: 991111),
        _best(_link2, achievement: 972222),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page('Link', difficulty: Difficulty.reMaster));
      await tester.pumpAndSettle();
      expect(tabs(tester), Difficulty.values.take(5));
      expect(shown(tester).difficulty, Difficulty.reMaster);
      expect(find.text('99.1111%'), findsOneWidget);
      expect(find.text('maimai'), findsOneWidget);
      await tapDifficulty(tester, 'MAS');
      expect(find.text('未遊玩'), findsOneWidget);

      await tester.pumpWidget(page(_link2, difficulty: Difficulty.reMaster));
      await tester.pumpAndSettle();
      expect(find.text('Link'), findsOneWidget);
      expect(find.text('niconico＆ボーカロイド'), findsOneWidget);
      // 沒有 Re:MASTER：停在 MASTER
      expect(tabs(tester), isNot(contains(Difficulty.reMaster)));
      expect(find.text('97.2222%'), findsOneWidget);
    });

    testWidgets('兩區各自的等級、定數、成績和遊玩紀錄', (tester) async {
      _setSize(tester, const Size(400, 2000));
      for (final (region, achievement, day) in [
        (NetRegion.intl, 990000, 1),
        (NetRegion.jp, 1000000, 2),
      ]) {
        await db.recordsDao.upsertBestRecords([
          _best('ワードワードワード', type: 'dx', achievement: achievement),
        ], region: region);
        await db.recordsDao.insertPlays([
          _play('ワードワードワード', DateTime(2026, 12, day), type: 'dx'),
        ], region: region);
      }
      for (final (region, constant, achievement, date) in [
        (NetRegion.intl, '13 / 13.4', '99.0000%', '2026/12/1 00:00'),
        (NetRegion.jp, '13+ / 13.7', '100.0000%', '2026/12/2 00:00'),
      ]) {
        await tester.pumpWidget(
          page('ワードワードワード', region: region, type: ChartType.dx),
        );
        await tester.pumpAndSettle();
        expect(find.text(region.label), findsOneWidget);
        expect(find.text(constant), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SongRecordCard),
            matching: find.text(achievement),
          ),
          findsOneWidget,
        );
        expect(find.text(date), findsOneWidget);
        expect(find.text(date.split(' ').first), findsOneWidget);
      }
    });

    testWidgets('這一區沒收錄、找不到的歌：說明，不當掉', (tester) async {
      final json = loadCatalogSample();
      final jpOnly = json.songs.firstWhere(
        (s) => json.charts
            .where((c) => c.songId == s.id)
            .every((c) => c.inJp && !c.inIntl),
      );
      await tester.pumpWidget(page(jpOnly.id));
      await tester.pumpAndSettle();
      expect(find.text('國際版沒有收錄這首歌'), findsOneWidget);
      expect(find.byType(DifficultyTabs), findsNothing);

      // 有舊成績的話還是看得到
      await db.recordsDao.upsertBestRecords([
        _best(
          jpOnly.id,
          type: json.charts.firstWhere((c) => c.songId == jpOnly.id).type,
        ),
      ], region: NetRegion.intl);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(page(jpOnly.id));
      await tester.pumpAndSettle();
      expect(find.text('國際版目前沒有收錄這個譜面。'), findsOneWidget);
      expect(find.text('100.0000%'), findsOneWidget);

      await tester.pumpWidget(page('沒有這首'));
      await tester.pumpAndSettle();
      expect(find.text('找不到這首歌的資料'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('同步完會更新，留在正在看的譜面；另一區的更新不影響', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await tester.pumpWidget(page('Link'));
      await tester.pumpAndSettle();
      await tapDifficulty(tester, 'EXP');
      expect(find.text('未遊玩'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SongDetailScreen)),
      );
      await db.recordsDao.upsertBestRecords([
        _best('Link', difficulty: 'expert', achievement: 987654),
      ], region: NetRegion.intl);
      container.invalidate(regionUserDataProvider(NetRegion.jp));
      await tester.pumpAndSettle();
      expect(find.text('未遊玩'), findsOneWidget);
      container.invalidate(regionUserDataProvider(NetRegion.intl));
      await tester.pump();
      expect(find.byType(LoadingHint), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('98.7654%'), findsOneWidget);
    });

    testWidgets('遊玩紀錄很多筆：只建看得到的', (tester) async {
      _setSize(tester, const Size(360, 640));
      await db.recordsDao.insertPlays([
        for (var i = 0; i < 300; i++)
          _play('TRUST', DateTime(2026, 1, 1, i), best: true),
      ], region: NetRegion.intl);
      await tester.pumpWidget(page('TRUST'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('新紀錄'), findsWidgets);
      expect(find.text('新紀錄').evaluate().length, lessThan(40));
    });
  });

  test('FC／FS 代碼 → 標記；成績帶 DX Score', () async {
    expect(
      [
        for (final c in ['fc', 'fcp', 'ap', 'app', null, '?']) comboOf(c).label,
      ],
      ['FC', 'FC+', 'AP', 'AP+', '', ''],
    );
    expect(
      [
        for (final c in ['sync', 'fs', 'fsp', 'fdx', 'fdxp', null, '?'])
          syncOf(c).label,
      ],
      ['SYNC', 'FS', 'FS+', 'FDX', 'FDX+', '', ''],
    );
    await db.catalogDao.replaceCatalog(loadCatalogSample());
    await db.recordsDao.upsertBestRecords([
      _best('TRUST', fs: 'fsp', dxScore: 12, dxScoreMax: 34),
    ], region: NetRegion.intl);
    final row = (await db.recordsDao.bestRecordsWithCharts(NetRegion.intl))
        .single;
    final r = rate(bestRecordOf(row, NetRegion.intl)!);
    expect((r.sync, r.dxScore, r.dxScoreMax), (SyncMark.fsPlus, 12, 34));
  });

  for (final title in [
    '　',
    'tape/stop/night',
    'Jouez Avec Moi?',
    '#狂った民族２ PRAVARGYAZOOQA',
    '100%25 & a+b=c／？ "\\',
    _link2,
  ]) {
    testWidgets('路由帶得了曲名「$title」', (tester) async {
      final router = createAppRouter();
      addTearDown(router.dispose);
      await tester.pumpWidget(
        withTestProviders(
          MaterialApp.router(theme: buildMaiTheme(), routerConfig: router),
          db: db,
          importer: _renamed({
            if (title != _link2 && title != '　') 'TRUST': title,
          }),
        ),
      );
      await tester.pumpAndSettle();
      router.push(
        AppRoutes.songFor(
          region: NetRegion.jp,
          songId: title,
          type: ChartType.std,
          difficulty: Difficulty.expert,
        ),
      );
      await tester.pumpAndSettle();
      final screen = tester.widget<SongDetailScreen>(
        find.byType(SongDetailScreen),
      );
      expect(screen.songId, title);
      expect(screen.region, NetRegion.jp);
      expect(shown(tester).songId, title);
      expect(shown(tester).difficulty, Difficulty.expert);
    });
  }

  group('入口', () {
    Future<void> openTab(WidgetTester tester, String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(withTestProviders(const MaiApp(), db: db));
      await tester.pumpAndSettle();
    }

    Future<void> back(WidgetTester tester) async {
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SongDetailScreen), findsNothing);
    }

    /// 按鈕、可以點，而且整列是一個語意節點。
    void expectButton(WidgetTester tester, Finder row) {
      final node = tester.getSemantics(row).getSemanticsData();
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.hasAction(SemanticsAction.tap), isTrue);
    }

    testWidgets('歌曲頁：停在點的譜面；返回後篩選和捲動位置還在；換區不影響開著的單曲頁', (tester) async {
      _setSize(tester, const Size(360, 640));
      await pumpApp(tester);
      await openTab(tester, '歌曲');
      await selectSongDifficulty(tester, 'EXPERT');
      await selectSongLevel(tester, null);
      final list = find.descendant(
        of: find.byType(SongsScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.drag(list.first, const Offset(0, -500));
      await tester.pumpAndSettle();
      final before = tester.state<ScrollableState>(list.first).position.pixels;
      expect(before, greaterThan(0));

      final row = find.byType(ChartRow).hitTestable().first;
      final chart = tester.widget<ChartRow>(row).chart;
      expectButton(tester, row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(shown(tester).id, chart.id);
      expect(shown(tester).difficulty, Difficulty.expert);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SongDetailScreen)),
      );
      await container.read(netRegionProvider.notifier).select(NetRegion.jp);
      await tester.pumpAndSettle();
      expect(find.text('國際版'), findsOneWidget);
      await container.read(netRegionProvider.notifier).select(NetRegion.intl);
      await tester.pumpAndSettle();

      await back(tester);
      expect(tester.state<ScrollableState>(list.first).position.pixels, before);
      expect(
        tester.widget<ChartRow>(find.byType(ChartRow).first).chart.difficulty,
        Difficulty.expert,
      );
    });

    testWidgets('Rating 頁：B50 清單和推薦提升', (tester) async {
      _setSize(tester, const Size(400, 2000));
      await db.recordsDao.upsertBestRecords([
        _best('Link', difficulty: 'remaster', achievement: 990000),
        _best('TRUST', achievement: 970000),
      ], region: NetRegion.intl);
      await pumpApp(tester);
      await openTab(tester, 'Rating');
      expect(find.byType(RatingScreen), findsOneWidget);

      final row = find.widgetWithText(ChartRow, 'Link');
      expectButton(tester, row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(shown(tester).songId, 'Link');
      expect(shown(tester).difficulty, Difficulty.reMaster);
      await back(tester);

      final suggestion = find.descendant(
        of: find.byType(SuggestionCard),
        matching: find.text('TRUST'),
      );
      expectButton(tester, suggestion);
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      expect(shown(tester).songId, 'TRUST');
      expect(shown(tester).difficulty, Difficulty.master);
    });

    testWidgets('紀錄頁：展開後每一首都能進單次遊玩；返回後還是展開的', (tester) async {
      _setSize(tester, const Size(400, 2000));
      final t = DateTime(2026, 12, 23, 20);
      await db.recordsDao.insertPlays([
        _play('TRUST', t, best: true),
        _play(
          'Link',
          t.add(const Duration(minutes: 5)),
          difficulty: 'remaster',
        ),
        _play(null, t.add(const Duration(minutes: 9)), title: '不明'),
        _play(
          null,
          t.add(const Duration(minutes: 13)),
          title: '宴の曲',
          type: 'utage',
          difficulty: 'utage',
        ),
      ], region: NetRegion.intl);
      await pumpApp(tester);
      await openTab(tester, '紀錄');
      expect(find.text('TRUST'), findsNothing);
      expect(find.text('Link'), findsOneWidget);
      await tester.tap(find.text('顯示全部 4 次'));
      await tester.pumpAndSettle();
      final titles = ['宴の曲', '不明', 'Link', 'TRUST'];
      final tops = [for (final s in titles) tester.getTopLeft(find.text(s)).dy];
      expect(tops, [...tops]..sort());

      for (final title in titles) {
        expectButton(tester, find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(find.byType(PlayDetailScreen), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        await back(tester);
      }
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(
        tester.widget<PlayDayCard>(find.byType(PlayDayCard)).expanded,
        true,
      );
      await tester.tap(find.text('收起'));
      await tester.pumpAndSettle();
      expect(find.text('TRUST'), findsNothing);
      expect(find.text('Link'), findsOneWidget);
    });
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出，長曲名換行不截斷', (tester) async {
      _setSize(tester, const Size(360, 640));
      const long =
          'False Amber (from the Black Bazaar, Or by A Kervan Trader from the '
          'Lands Afar, Or Buried Beneath the Shifting Sands That Lead '
          'Everywhere but Nowhere)';
      await db.recordsDao.upsertBestRecords([
        _best(
          long,
          achievement: 1010000,
          fc: 'app',
          fs: 'fdxp',
          dxScore: 12345,
          dxScoreMax: 12345,
        ),
      ], region: NetRegion.intl);
      await db.recordsDao.insertPlays([
        for (var i = 0; i < 5; i++)
          _play(long, DateTime(2026, 12, 23, 20, i), best: true),
      ], region: NetRegion.intl);
      await tester.pumpWidget(
        page(
          long,
          importer: _renamed(
            {'Link': long},
            artists: {
              'Link': 'INTJINTPENTJENTPINFJENFJINFPENFPISTJISFJESTJESFJESTPIST',
            },
          ),
          textScale: scale,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = tester.widget<Text>(find.text(long));
      expect((title.maxLines, title.overflow), (null, null));
      await tester.scrollUntilVisible(find.text('12345/12345'), 140);
      expect(find.text('5★'), findsOneWidget);
      await tester.pumpAndSettle();
      expectLamp(tester, 'AP+', MaiColors.dark.advanced);
      expectLamp(tester, 'FDX+', MaiColors.dark.std);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 14; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('2026/12/23 20:00'), findsOneWidget);
    });
  }
}
