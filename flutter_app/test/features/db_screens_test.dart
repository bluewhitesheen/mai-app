// 畫面接 provider、資料庫換成記憶體資料庫：載入中、匯入的歌曲、沒定數的「暫定」、
// 匯入失敗、沒同步過的空狀態、有成績之後讀資料庫。
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/home/player_card.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';
import '../support/song_filters.dart';

Widget _app(Widget screen, {AppDatabase? db, CatalogImporter? importer}) =>
    withTestProviders(
      MaterialApp(theme: buildMaiTheme(), home: screen),
      db: db,
      importer: importer,
    );

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// 選等級；[label] 是 `全部` 或 `Lv.13` 這種格式。
Future<void> _tapLevel(WidgetTester tester, String label) =>
    selectSongLevel(tester, label.replaceFirst('Lv.', ''));

/// sample 目錄，但 TRUST 的 STD MASTER 國際版沒有定數（等級 13）
CatalogImporter _trustWithoutConstant() {
  final json = loadCatalogSampleJson();
  final songs = (json['songs']! as List).cast<Map<String, Object?>>();
  final trust = songs.firstWhere((s) => s['id'] == 'TRUST');
  final master = (trust['charts']! as List)
      .cast<Map<String, Object?>>()
      .firstWhere((c) => c['difficulty'] == 'master');
  final intl = (master['intl']! as List).toList();
  intl[1] = null;
  master['intl'] = intl;
  final bytes = utf8.encode(jsonEncode(json));
  return (db) => importCatalogIfChanged(
    db,
    loadBytes: () async => bytes,
    decode: decodeCatalogInline,
  );
}

List<String> _titles(WidgetTester tester) => [
  for (final r in tester.widgetList<ChartRow>(find.byType(ChartRow)))
    r.chart.title,
];

ChartRow _row(WidgetTester tester, String title) => tester
    .widgetList<ChartRow>(find.byType(ChartRow))
    .singleWhere((r) => r.chart.title == title);

const _trustMaster = BestRecordInput(
  songId: 'TRUST',
  type: 'std',
  difficulty: 'master',
  achievement: 1005000,
  fc: 'fc',
  rawTitle: 'TRUST',
);

void main() {
  final sample = loadCatalogSample();
  final intlMasters = sample.charts
      .where((c) => c.inIntl && c.difficulty == 'master')
      .length;

  group('歌曲頁', () {
    testWidgets('匯入還沒做完：顯示載入中；做完：顯示資料庫的譜面', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      final gate = Completer<void>();
      await tester.pumpWidget(
        _app(
          const SongsScreen(),
          importer: (db) async {
            await gate.future;
            return fixtureImporter()(db);
          },
        ),
      );
      await tester.pump();
      expect(find.text('載入歌曲資料…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(ChartRow), findsNothing);
      // 搜尋和等級篩選還是在
      expect(find.text('搜尋歌名'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('載入歌曲資料…'), findsNothing);
      // 預設 Lv.13+：國際版的等級，定數由高到低，同定數照歌曲 id
      expect(_titles(tester), [
        'KNØCK ØUT!!',
        'CiRCLE CAMPAiGN',
        'Fraq',
        'Trust',
      ]);

      await _tapLevel(tester, '全部');
      final rows = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
      expect(rows, hasLength(intlMasters));
      expect(find.text('譜面 $intlMasters 個'), findsOneWidget);
      expect(rows.first.chart.title, '魔法仕掛けのファンタジア');
      expect(rows.first.value, '14.8');
      // 沒同步過：全部未遊玩，上面有去同步的提示
      expect(find.byType(SyncPrompt), findsOneWidget);
      expect(rows.every((r) => r.detail == '未遊玩'), isTrue);
      expect(find.text('遊玩 0 / $intlMasters'), findsOneWidget);
      expect(find.text('暫定'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('沒有定數的譜面：徽章顯示等級、標暫定，右欄顯示等級', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      await tester.pumpWidget(
        _app(const SongsScreen(), importer: _trustWithoutConstant()),
      );
      await tester.pumpAndSettle();
      await _tapLevel(tester, 'Lv.13');

      // 13.4 → 13（換算 13.0）
      expect(_titles(tester), ['ワードワードワード', 'TRUST']);
      final row = _row(tester, 'TRUST');
      expect(row.chart.isConstantEstimated, isTrue);
      expect(row.value, '13');
      expect(find.text('MAS 13'), findsOneWidget);
      expect(find.text('暫定'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('第一次匯入就失敗：顯示錯誤，不當掉', (tester) async {
      await tester.pumpWidget(
        _app(
          const SongsScreen(),
          importer: (db) => importCatalogIfChanged(
            db,
            loadBytes: () async => utf8.encode('{broken'),
            decode: decodeCatalogInline,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('歌曲資料匯入失敗，請重新開啟 app 再試一次'), findsOneWidget);
      expect(find.byType(ChartRow), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('匯入失敗但資料庫有舊資料：照用舊資料', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.catalogDao.replaceCatalog(sample, source: 'bundled');
      await tester.pumpWidget(
        _app(
          const SongsScreen(),
          db: db,
          importer: (db) => importCatalogIfChanged(
            db,
            loadBytes: () async => utf8.encode('{broken'),
            decode: decodeCatalogInline,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapLevel(tester, '全部');
      expect(find.byType(ChartRow), findsNWidgets(intlMasters));
    });

    testWidgets('資料庫有成績：歌曲頁顯示達成率和評價', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.recordsDao.upsertBestRecords([
        _trustMaster,
      ], region: NetRegion.intl);
      await tester.pumpWidget(_app(const SongsScreen(), db: db));
      await tester.pumpAndSettle();
      await _tapLevel(tester, 'Lv.13');

      final row = _row(tester, 'TRUST');
      expect(find.byType(SyncPrompt), findsNothing);
      expect(row.detail, '100.5000%');
      expect(row.sub, 'SSS+ · FC');
      expect(_row(tester, 'ワードワードワード').detail, '未遊玩');
      expect(find.text('遊玩 1 / 2'), findsOneWidget);
    });
  });

  group('Rating 頁', () {
    testWidgets('沒同步過：只有去同步的提示，沒有分數', (tester) async {
      await tester.pumpWidget(_app(const RatingScreen()));
      await tester.pumpAndSettle();
      expect(find.text('還沒有國際版的成績'), findsOneWidget);
      expect(find.text('去同步'), findsOneWidget);
      expect(find.text('DX RATING'), findsNothing);
      expect(find.byType(ChartRow), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('資料庫的成績，沒定數的譜面用等級換算、標暫定', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.recordsDao.upsertBestRecords([
        _trustMaster,
        const BestRecordInput(
          songId: 'Saika',
          type: 'dx',
          difficulty: 'master',
          achievement: 1000000,
          rawTitle: 'Saika',
        ),
      ], region: NetRegion.intl);
      await tester.pumpWidget(
        _app(const RatingScreen(), db: db, importer: _trustWithoutConstant()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('全部 2'));
      await tester.pumpAndSettle();
      final rows = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
      expect([for (final r in rows) r.chart.title], ['TRUST', 'Saika']);
      // TRUST：等級 13 → 13.0
      expect(rows.first.value, '${chartRating(13.0, 100.5)}');
      expect(rows.last.value, '${chartRating(12.7, 100.0)}');
      expect(find.text('MAS 13'), findsOneWidget);
      expect(find.text('暫定'), findsOneWidget);
      // 封面檔名從資料庫帶到每個 Jacket（清單和推薦提升）
      final imageNames = {
        for (final s in loadCatalogSample().songs) s.title: s.imageName,
      };
      final jackets = tester.widgetList<Jacket>(find.byType(Jacket));
      expect(jackets.length, greaterThan(rows.length));
      for (final j in jackets) {
        expect(j.imageName, imageNames[j.title]!, reason: j.title);
      }
      // 沒有 snapshot：走勢不畫（少於 2 筆）
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('空狀態在 360x640、字級 1.3 倍不溢出', (tester) async {
    await _setSize(tester, const Size(360, 640));
    final db = openTestDatabase();
    addTearDown(db.close);
    // 只有玩家資料、沒有成績：首頁同時有玩家卡和去同步的提示
    await db.userDao.savePlayerProfile(
      region: NetRegion.intl,
      name: 'ＡＢＣＤＥＦＧＨ',
      title: '很長很長很長很長很長很長很長很長很長的稱號',
      officialRating: 12345,
      fetchedAt: DateTime(2026, 12, 24),
    );
    for (final screen in const [
      HomeScreen(),
      SongsScreen(),
      RatingScreen(),
      HistoryScreen(),
    ]) {
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: screen,
          ),
          db: db,
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull, reason: '$screen');
    }
  });

  group('首頁、紀錄頁', () {
    testWidgets('沒同步過：首頁引導去同步，紀錄頁是空狀態', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      await tester.pumpWidget(_app(const HomeScreen()));
      await tester.pumpAndSettle();
      expect(find.text('還沒有國際版的成績'), findsOneWidget);
      // 兩區的卡片都建好了，日版的在畫面外
      expect(find.text('去同步').hitTestable(), findsOneWidget);
      expect(find.text('還沒有日版的成績').hitTestable(), findsNothing);
      expect(find.byType(PlayerCard), findsNothing);
      expect(find.text('最近一次遊玩'), findsNothing);
      expect(find.textContaining('還沒有遊玩紀錄'), findsOneWidget);

      await tester.pumpWidget(_app(const HistoryScreen()));
      await tester.pumpAndSettle();
      expect(find.textContaining('還沒有遊玩紀錄'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('在 app 裡按「去同步」會開同步頁', (tester) async {
      await tester.pumpWidget(withTestProviders(const MaiApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('去同步').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(SyncScreen), findsOneWidget);
    });

    testWidgets('只抓了玩家資料：玩家卡顯示官方 Rating，還是引導去同步', (tester) async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.userDao.savePlayerProfile(
        region: NetRegion.intl,
        name: 'テスト',
        title: null,
        officialRating: 12345,
        fetchedAt: DateTime(2026, 12, 24),
      );
      await tester.pumpWidget(_app(const HomeScreen(), db: db));
      await tester.pumpAndSettle();
      expect(find.text('テスト'), findsOneWidget);
      expect(find.text('DX RATING（官方）'), findsOneWidget);
      expect(find.text('12345'), findsOneWidget);
      expect(find.text('還沒同步成績'), findsOneWidget);
      expect(find.text('還沒有國際版的成績'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('有遊玩紀錄：首頁的累計和最近一次、紀錄頁的場次和近 7 天都是真資料', (tester) async {
      await _setSize(tester, const Size(400, 3000));
      final db = openTestDatabase();
      addTearDown(db.close);
      // 當地時間，跟跑測試的時區無關
      final now = DateTime(2026, 12, 24, 12);
      PlayInput play(
        DateTime at, {
        String title = 'TRUST',
        bool best = false,
      }) => PlayInput(
        playedAt: at,
        track: 1,
        songId: title == 'TRUST' ? title : null,
        type: title == 'TRUST' ? 'std' : 'utage',
        difficulty: title == 'TRUST' ? 'master' : 'utage',
        achievement: 1005000,
        rawTitle: title,
        isNewBest: best,
      );
      await db.recordsDao.upsertBestRecords([
        _trustMaster,
      ], region: NetRegion.intl);
      await db.recordsDao.insertPlays([
        play(DateTime(2026, 12, 1, 20)),
        play(DateTime(2026, 12, 23, 20)),
        play(DateTime(2026, 12, 23, 20, 5), title: '[宴]テスト'),
        play(DateTime(2026, 12, 23, 20, 10), best: true),
      ], region: NetRegion.intl);

      await tester.pumpWidget(_app(HomeScreen(now: now), db: db));
      await tester.pumpAndSettle();
      expect(find.textContaining('今日 0 首 · 累計 4 首'), findsOneWidget);
      expect(find.textContaining('還沒有遊玩紀錄'), findsNothing);
      expect(find.text('最近一次遊玩'), findsOneWidget);
      expect(find.text('昨天'), findsOneWidget);
      expect(find.text('3 首'), findsOneWidget);
      expect(find.text('新紀錄 1'), findsOneWidget);

      await tester.pumpWidget(_app(HistoryScreen(now: now), db: db));
      await tester.pumpAndSettle();
      expect(find.text('1 場'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // 總場次
      expect(find.text('20:00 – 20:10 · 10 分'), findsOneWidget);
      expect(find.text('100.5000%'), findsOneWidget);
      expect(find.text('官方只提供最近 50 筆，要定期同步才會完整。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('有成績、沒有遊玩紀錄：首頁不壞、紀錄頁是空狀態', (tester) async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await db.recordsDao.upsertBestRecords([
        _trustMaster,
      ], region: NetRegion.intl);

      await tester.pumpWidget(_app(const HomeScreen(), db: db));
      await tester.pumpAndSettle();
      expect(find.text('${chartRating(13.1, 100.5)}'), findsWidgets);
      expect(find.text('還沒抓玩家資料'), findsOneWidget);
      expect(find.text('還沒有國際版的成績'), findsNothing);
      expect(find.text('最近一次遊玩'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_app(const HistoryScreen(), db: db));
      await tester.pumpAndSettle();
      expect(find.textContaining('還沒有遊玩紀錄'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
