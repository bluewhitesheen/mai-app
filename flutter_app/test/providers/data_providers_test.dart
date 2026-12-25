// 資料庫 provider：啟動匯入、目前地區的譜面、玩家資料（沒成績時是空的）。
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/domain_mapping.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = openTestDatabase());
  tearDown(() => db.close());

  ProviderContainer container({CatalogImporter? importer}) {
    final c = ProviderContainer(
      overrides: testAppOverrides(db: db, importer: importer),
    );
    addTearDown(c.dispose);
    return c;
  }

  final sample = loadCatalogSample();
  Chart pick(List<Chart> charts, String songId, String type, String diff) =>
      charts.firstWhere((c) => c.id == chartKey(songId, type, diff));

  group('regionChartsProvider', () {
    test('等匯入做完，讀那一區的譜面', () async {
      final c = container();
      final charts = await c.read(regionChartsProvider(NetRegion.intl).future);
      expect(charts, hasLength(sample.charts.where((x) => x.inIntl).length));
      expect(
        c.read(catalogImportProvider).value!.status,
        CatalogImportStatus.imported,
      );

      final saika = pick(charts, 'Saika', 'dx', 'master');
      expect(saika.title, 'Saika');
      expect(saika.type, ChartType.dx);
      expect(saika.difficulty, Difficulty.master);
      expect(saika.constant, 12.7);
      expect(saika.level, '12+');
      expect(saika.isConstantEstimated, isFalse);

      // 國際版沒有定數：暫定、用等級換算
      final loveAdv = pick(charts, 'Love You', 'std', 'advanced');
      expect(loveAdv.constant, isNull);
      expect(loveAdv.level, '6');
      expect(loveAdv.isConstantEstimated, isTrue);
      expect(loveAdv.ratingConstant, 6.0);
    });

    test('切換地區：等級、定數跟著換，匯入不會重跑', () async {
      var imports = 0;
      final c = container(
        importer: (db) {
          imports++;
          return fixtureImporter()(db);
        },
      );
      final intl = await c.read(regionChartsProvider(NetRegion.intl).future);
      expect((await readUserData(c)).charts, same(intl));

      c.read(netRegionProvider.notifier).select(NetRegion.jp);
      final jp = (await readUserData(c)).charts;
      expect(jp, hasLength(sample.charts.where((x) => x.inJp).length));
      expect(pick(jp, 'Saika', 'dx', 'master').constant, 12.6);
      final loveAdv = pick(jp, 'Love You', 'std', 'advanced');
      expect((loveAdv.level, loveAdv.constant), ('7', 7.5));
      expect(imports, 1);
    });

    test('收錄版本取自各地區的譜面', () async {
      final c = container();
      for (final region in NetRegion.values) {
        final charts = await c.read(regionChartsProvider(region).future);
        for (final x in sample.charts) {
          if (!(region == NetRegion.jp ? x.inJp : x.inIntl)) continue;
          final id = region == NetRegion.jp ? x.versionJpId : x.versionIntlId;
          final chart = pick(charts, x.songId, x.type, x.difficulty);
          expect(
            chart.version,
            id == null ? null : (id: id, name: sample.versions[id].name),
          );
        }
      }
    });

    test('新曲旗標照地區的目前版本', () async {
      final c = container();
      final intl = await c.read(regionChartsProvider(NetRegion.intl).future);
      for (final x in sample.charts.where((x) => x.inIntl)) {
        expect(
          pick(intl, x.songId, x.type, x.difficulty).isNew,
          x.isNewIntl,
          reason: '${x.songId} ${x.type} ${x.difficulty}',
        );
      }
    });

    test('第一次匯入就失敗：不是 error，是空的清單', () async {
      final c = container(
        importer: (db) => importCatalogIfChanged(
          db,
          loadBytes: () async => utf8.encode('broken'),
          decode: decodeCatalogInline,
        ),
      );
      expect(
        await c.read(regionChartsProvider(NetRegion.intl).future),
        isEmpty,
      );
      final r = c.read(catalogImportProvider).value!;
      expect(r.status, CatalogImportStatus.failed);
      expect(r.hasCatalog, isFalse);
    });
  });

  group('userDataProvider', () {
    test('沒同步過：是空的，沒有假資料；譜面還是這一區的目錄', () async {
      final c = container();
      final d = await readUserData(c);
      expect(d.region, NetRegion.intl);
      expect(d.hasRecords, isFalse);
      expect(d.player, isNull);
      expect(d.lastSync, isNull);
      expect(d.bestRecords, isEmpty);
      expect(d.recordByChartId, isEmpty);
      expect(d.plays, isEmpty);
      expect(d.ratingSnapshots, isEmpty);
      expect(
        d.charts,
        await c.read(regionChartsProvider(NetRegion.intl).future),
      );
    });

    test('只有對不到歌曲資料的成績：也算同步過', () async {
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: null,
          type: 'dx',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'どこにもない曲',
        ),
      ], region: NetRegion.intl);
      final d = await readUserData(container());
      expect(d.hasRecords, isTrue);
      expect(d.bestRecords, isEmpty);
    });

    test('資料庫有成績：全部讀資料庫，未對應的成績不算、遊玩紀錄對不到也顯示', () async {
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Saika',
          type: 'dx',
          difficulty: 'master',
          achievement: 1005000,
          fc: 'ap',
          rawTitle: 'Saika',
        ),
        // 國際版沒有定數的譜面
        const BestRecordInput(
          songId: 'Love You',
          type: 'std',
          difficulty: 'advanced',
          achievement: 1000000,
          rawTitle: 'Love You',
        ),
        // 未對應
        const BestRecordInput(
          songId: null,
          type: 'dx',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'どこにもない曲',
        ),
      ], region: NetRegion.intl);
      final t = DateTime(2026, 12, 20, 21);
      await db.recordsDao.insertPlays([
        PlayInput(
          playedAt: t,
          track: 1,
          songId: 'Saika',
          type: 'dx',
          difficulty: 'master',
          achievement: 1003000,
          rawTitle: 'Saika',
        ),
        PlayInput(
          playedAt: t.add(const Duration(minutes: 5)),
          track: 2,
          songId: null,
          type: 'std',
          difficulty: 'expert',
          achievement: 980000,
          rawTitle: 'どこにもない曲',
          rawLevel: '11+',
        ),
      ], region: NetRegion.intl);
      await db.recordsDao.addRatingSnapshot(
        takenAt: t,
        total: 500,
        newTotal: 0,
        oldTotal: 500,
        officialRating: 501,
        catalogDataVersion: sample.dataVersion,
        region: NetRegion.intl,
      );

      final c = container();
      final d = await readUserData(c);
      expect(d.hasRecords, isTrue);
      expect(
        d.charts,
        await c.read(regionChartsProvider(NetRegion.intl).future),
      );

      expect(d.bestRecords, hasLength(2));
      final saika = d.recordByChartId[chartKey('Saika', 'dx', 'master')]!;
      expect(saika.achievement, 100.5);
      expect(saika.combo, ComboMark.ap);
      expect(saika.chart.constant, 12.7);
      final love = d.recordByChartId[chartKey('Love You', 'std', 'advanced')]!;
      expect(love.chart.isConstantEstimated, isTrue);
      expect(rate(love).rating, chartRating(6.0, 100.0));

      expect(d.plays, hasLength(2));
      final matched = d.plays.firstWhere((p) => p.title == 'Saika');
      expect(matched.chart!.id, chartKey('Saika', 'dx', 'master'));
      expect(matched.achievement, 100.3);
      expect(matched.playedAt, t);
      final raw = d.plays.firstWhere((p) => p.title == 'どこにもない曲');
      expect(raw.chart!.id, startsWith('raw:'));
      expect(raw.chart!.difficulty, Difficulty.expert);
      expect(raw.chart!.level, '11+');
      expect(raw.chart!.isConstantEstimated, isTrue);

      expect(d.ratingSnapshots, hasLength(1));
      expect(d.lastSync, t);
      final s = d.ratingSnapshots.single;
      expect(
        (s.takenAt, s.total, s.oldTotal, s.officialRating),
        (t, 500, 500, 501),
      );
      expect(s.catalogDataVersion, sample.dataVersion);
    });

    test('缺少目前地區的譜面時，仍用歌曲 id 與封面', () async {
      final c = container();
      await c.read(catalogImportProvider.future);
      await db.recordsDao.insertPlays([
        PlayInput(
          playedAt: DateTime(2026, 12, 20),
          track: 1,
          songId: 'Saika',
          type: 'std',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'Saika',
        ),
      ], region: NetRegion.intl);
      final play = (await readUserData(c)).plays.single;
      expect(play.chart!.id, startsWith('raw:'));
      expect(play.songId, 'Saika');
      expect(
        play.imageName,
        sample.songs.firstWhere((s) => s.id == 'Saika').imageName,
      );
    });

    test('有成績、沒有遊玩紀錄和 snapshot：是空的，不混假資料', () async {
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Saika',
          type: 'dx',
          difficulty: 'master',
          achievement: 1000000,
          rawTitle: 'Saika',
        ),
      ], region: NetRegion.intl);
      final d = await readUserData(container());
      expect(d.hasRecords, isTrue);
      expect(d.bestRecords, hasLength(1));
      expect(d.plays, isEmpty);
      expect(d.ratingSnapshots, isEmpty);
    });
  });

  group('domain_mapping', () {
    test('comboOf：tables.dart 的代碼，認不得當作沒有', () {
      expect(comboOf('fc'), ComboMark.fc);
      expect(comboOf('fcp'), ComboMark.fcPlus);
      expect(comboOf('ap'), ComboMark.ap);
      expect(comboOf('app'), ComboMark.apPlus);
      expect(comboOf(null), ComboMark.none);
      expect(comboOf('???'), ComboMark.none);
    });

    test('chartKey：同曲名不同類型、難度不會撞', () {
      final keys = {
        for (final c in sample.charts) chartKey(c.songId, c.type, c.difficulty),
      };
      expect(keys, hasLength(sample.charts.length));
    });
  });
}
