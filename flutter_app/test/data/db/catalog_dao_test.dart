import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/catalog_dao.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/catalog_fixture.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  final sample = loadCatalogSample();
  final t0 = DateTime.utc(2026, 12, 22, 12);

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  BestRecordInput best(
    String? songId,
    String rawTitle,
    String type,
    String difficulty,
    int achievement, {
    String? rawCategory,
  }) => BestRecordInput(
    songId: songId,
    type: type,
    difficulty: difficulty,
    achievement: achievement,
    rawTitle: rawTitle,
    rawCategory: rawCategory,
  );

  test('匯入目錄：數量、meta、版本', () async {
    final r = await db.catalogDao.replaceCatalog(
      sample,
      source: 'bundled',
      now: t0,
    );
    expect(r.songs, 16);
    expect(r.charts, sample.charts.length);
    expect(r.removedSongs, 0);
    expect(r.removedCharts, 0);

    final meta = (await db.catalogDao.currentMeta())!;
    expect(meta.dataVersion, sample.dataVersion);
    expect(meta.dataVersion, startsWith('2026-12-11+'));
    expect(meta.formatVersion, 1);
    expect(meta.sourceDate, '2026-12-11');
    expect(meta.source, 'bundled');
    expect(meta.importedAt.toUtc(), t0);
    expect(meta.songCount, 16);
    expect(meta.chartCount, sample.charts.length);
    expect(meta.currentVersionIntlId, versionIdOf(sample, 'CiRCLE PLUS'));
    expect(meta.currentVersionJpId, versionIdOf(sample, 'MAGiCAL'));

    final versions = await db.catalogDao.allVersions();
    expect(versions.map((v) => v.name).last, 'MAGiCAL');
    expect(versions.map((v) => v.id), List.generate(28, (i) => i));
  });

  test('依地區查譜面與定數', () async {
    await db.catalogDao.replaceCatalog(sample, source: 'bundled');

    final intl = await db.catalogDao.chartsForRegion(NetRegion.intl);
    final jp = await db.catalogDao.chartsForRegion(NetRegion.jp);
    // 只有國際版有／只有日版有
    expect(intl.any((c) => c.song.id == '全世界共通リズム感テスト'), isTrue);
    expect(jp.any((c) => c.song.id == '全世界共通リズム感テスト'), isFalse);
    expect(intl.any((c) => c.song.id == '物語はここから'), isFalse);
    expect(jp.any((c) => c.song.id == '物語はここから'), isTrue);
    // 已下架的預設不出現
    expect(intl.any((c) => c.song.id == '君の知らない物語'), isFalse);
    final all = await db.catalogDao.chartsForRegion(
      NetRegion.intl,
      includeUnavailable: true,
    );
    expect(all.any((c) => c.song.id == '君の知らない物語'), isTrue);

    RegionChart pick(List<RegionChart> xs, String id, String diff) =>
        xs.firstWhere((c) => c.song.id == id && c.chart.difficulty == diff);
    final loveIntl = pick(intl, 'Love You', 'advanced');
    expect((loveIntl.level, loveIntl.constant), ('6', null));
    final loveJp = pick(jp, 'Love You', 'advanced');
    expect((loveJp.level, loveJp.constant), ('7', 7.5));
    expect(pick(intl, 'ワードワードワード', 'master').constant, 13.4);
    expect(pick(jp, 'ワードワードワード', 'master').constant, 13.7);
    expect(pick(intl, 'Link', 'basic').constant, isNull);

    // 難度照 basic → remaster 排
    final link = intl.where((c) => c.song.id == 'Link').toList();
    expect(link.map((c) => c.chart.difficulty), DifficultyCode.all);

    // 依版本（國際版看覆寫後的版本）
    final circlePlus = versionIdOf(sample, 'CiRCLE PLUS');
    final v = await db.catalogDao.chartsForRegion(
      NetRegion.intl,
      versionId: circlePlus,
    );
    expect(v.map((c) => c.song.id).toSet(), {'KNØCK ØUT!!', '魔法仕掛けのファンタジア'});
    expect(v.every((c) => c.isNew && c.versionId == circlePlus), isTrue);
  });

  test('整批替換目錄：舊資料標 removed、成績不動、重新對應', () async {
    await db.catalogDao.replaceCatalog(sample, source: 'bundled', now: t0);
    await db.recordsDao.upsertBestRecords(
      [
        best('Fraq', 'Fraq', 'dx', 'master', 1005000),
        best('Link', 'Link', 'std', 'master', 990000, rawCategory: 'maimai'),
        best('TRUST', 'TRUST', 'std', 'remaster', 1000000), // 沒這個譜面
        best('KNØCK ØUT!!', 'KNØCK ØUT!!', 'dx', 'master', 1003000),
        // 未對應：資料太舊、還沒有這首歌
        best(null, '未来の新曲', 'dx', 'master', 970000),
      ],
      now: t0,
      region: NetRegion.intl,
    );
    await db.recordsDao.addRatingSnapshot(
      takenAt: t0,
      total: 15000,
      newTotal: 4000,
      oldTotal: 11000,
      region: NetRegion.intl,
    );

    // 新版目錄：Fraq 被拿掉、KNØCK ØUT!! 的 songId 改了、Link 的 Re:MASTER 拿掉
    final next = modifiedCatalog(
      sample,
      drop: {'Fraq'},
      renames: {'KNØCK ØUT!!': 'KNØCK ØUT!! (new id)'},
      dropCharts: {('Link', 'std', 'remaster')},
    );
    final r = await db.catalogDao.replaceCatalog(
      next,
      source: 'ota',
      now: t0.add(const Duration(days: 30)),
    );
    expect(r.removedSongs, 2); // Fraq、KNØCK ØUT!!（舊 id）
    expect(r.removedCharts, 4 + 4 + 1);
    expect(r.rematched, 1); // KNØCK ØUT!! → 新 id

    final meta = (await db.catalogDao.currentMeta())!;
    expect(meta.dataVersion, '2027-01-01+000000000000');
    expect(meta.sourceDate, '2027-01-01');
    expect(meta.formatVersion, 1);
    expect(meta.source, 'ota');

    // 成績都還在
    final records = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
    expect(records, hasLength(5));
    final byTitle = {for (final x in records) x.record.rawTitle: x};

    // 被移除的歌：成績還在，譜面標 removed，還能 join 到
    final fraq = byTitle['Fraq']!;
    expect(fraq.record.songId, 'Fraq');
    expect(fraq.record.achievement, 1005000);
    expect(fraq.chart!.removed, isTrue);
    expect(fraq.song!.removed, isTrue);
    expect(fraq.forRegion(NetRegion.intl)!.constant, 13.7);

    // songId 改了：重新對應到新 id
    final knock = byTitle['KNØCK ØUT!!']!;
    expect(knock.record.songId, 'KNØCK ØUT!! (new id)');
    expect(knock.chart!.removed, isFalse);
    expect(knock.forRegion(NetRegion.intl)!.isNew, isTrue);

    // 目錄裡不存在的譜面：維持原狀
    expect(byTitle['TRUST']!.record.songId, 'TRUST');
    expect(byTitle['TRUST']!.chart, isNull);
    // 未對應的：還是未對應
    expect(byTitle['未来の新曲']!.record.songId, isNull);
    expect(
      await db.recordsDao.unmatchedBestRecords(NetRegion.intl),
      hasLength(1),
    );

    // 舊的歌還查得到，但不在地區清單裡
    final intl = await db.catalogDao.chartsForRegion(NetRegion.intl);
    expect(intl.any((c) => c.song.id == 'Fraq'), isFalse);
    expect(
      intl.any((c) => c.song.id == 'Link' && c.chart.difficulty == 'remaster'),
      isFalse,
    );

    // 快照不動
    expect(
      await db.recordsDao.latestSnapshots(NetRegion.intl, 10),
      hasLength(1),
    );

    // 把 Fraq 加回來：removed 清掉
    await db.catalogDao.replaceCatalog(sample, source: 'bundled');
    final fraqChart = await db.catalogDao.chartByKey('Fraq', 'dx', 'master');
    expect(fraqChart!.removed, isFalse);
  });

  test('換資料後，原本未對應的成績對上了', () async {
    // 舊目錄沒有 Fraq
    await db.catalogDao.replaceCatalog(
      modifiedCatalog(sample, drop: {'Fraq'}),
      source: 'bundled',
    );
    await db.recordsDao.upsertBestRecords([
      best(null, 'Fraq', 'dx', 'master', 1000000),
      best(
        null,
        'Link',
        'std',
        'master',
        990000,
        rawCategory: 'niconico＆VOCALOID™',
      ),
      best(null, 'Link', 'std', 'expert', 980000), // 沒有類別，Link 分不出來
    ], region: NetRegion.intl);
    // 新目錄有 Fraq
    final r = await db.catalogDao.replaceCatalog(sample, source: 'ota');
    expect(r.rematched, 2);

    final records = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
    final fraq = records.firstWhere((x) => x.record.rawTitle == 'Fraq');
    expect(fraq.record.songId, 'Fraq');
    expect(fraq.chart!.constantIntl, 13.7);
    final link = records.firstWhere(
      (x) => x.record.rawTitle == 'Link' && x.record.difficulty == 'master',
    );
    expect(link.record.songId, 'Link（niconico＆ボーカロイド）');
    final unknown = records.firstWhere(
      (x) => x.record.rawTitle == 'Link' && x.record.difficulty == 'expert',
    );
    expect(unknown.record.songId, isNull);
  });

  test('內建的完整資料（assets/catalog.json）匯入兩次', () async {
    final catalog = loadBundledCatalogFile();
    final first = await db.catalogDao.replaceCatalog(
      catalog,
      source: 'bundled',
    );
    expect(first.songs, 1714);
    expect(first.charts, 7364);
    final again = await db.catalogDao.replaceCatalog(
      catalog,
      source: 'bundled',
    );
    expect(again.removedSongs, 0);
    expect(again.removedCharts, 0);

    final meta = (await db.catalogDao.currentMeta())!;
    expect(meta.dataVersion, catalog.dataVersion);
    expect(meta.songCount, 1714);
    expect(meta.chartCount, 7364);

    final intl = await db.catalogDao.chartsForRegion(NetRegion.intl);
    expect(intl, hasLength(6120));
    expect(intl.where((c) => c.isNew), hasLength(554));
    final jp = await db.catalogDao.chartsForRegion(NetRegion.jp);
    expect(jp, hasLength(6544));
    expect(jp.where((c) => c.isNew), hasLength(488));
    expect(
      intl.where((c) => c.song.title == 'Link').map((c) => c.song.id).toSet(),
      {'Link', 'Link（niconico＆ボーカロイド）'},
    );
    final count = db.charts.songId.count();
    final row = await (db.selectOnly(
      db.charts,
    )..addColumns([count])).getSingle();
    expect(row.read(count), 7364);
  });
}
