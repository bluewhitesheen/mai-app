// 匯出檔寫進資料庫：舊檔不會把資料改差，失敗整個復原（T14c）。
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/import/import_writer.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/sync/sync_writer.dart';

import '../../support/app_overrides.dart';
import '../../support/catalog_fixture.dart';
import '../../support/fake_playlog_fetcher.dart';
import '../../support/fake_share_inbox.dart';
import '../../support/net_pages.dart';

void main() {
  late AppDatabase db;
  // 帶毫秒：資料庫只存到秒，比新舊時不能被毫秒影響。
  final t = DateTime.utc(2026, 12, 24, 8, 0, 0, 456);
  const day = Duration(days: 1);

  setUp(() async {
    db = openTestDatabase();
    await db.catalogDao.replaceCatalog(loadCatalogSample(), source: 'bundled');
  });
  tearDown(() => db.close());

  Future<ImportResult> write(ExportFile file) =>
      writeExportFile(db, file, takenAt: file.exportedAt);

  Future<List<(String, int, String?)>> records([
    NetRegion region = NetRegion.intl,
  ]) async => [
    for (final r in await db.recordsDao.bestRecordsWithCharts(region))
      (r.record.rawTitle, r.record.achievement, r.record.fc),
  ];

  test('第一次匯入：玩家、成績、快照、遊玩紀錄都寫進檔案那一區', () async {
    final result = await write(
      exportFile(
        region: NetRegion.jp,
        exportedAt: t,
        records: [
          netRecord('Saika', achievement: 1000000),
          netRecord('沒有這首歌', achievement: 900000),
          netRecord('沒玩過'),
        ],
        plays: [netPlay('Saika', playedAt: t.subtract(day))],
      ),
    );
    expect((result.addedRecords, result.updatedRecords), (2, 0));
    expect(result.records!.unmatchedSavedCount, 1);
    expect(result.plays.inserted, 1);

    final profile = (await db.userDao.playerProfile(NetRegion.jp))!;
    expect((profile.name, profile.officialRating), ('テスト', 300));
    final snapshot = (await db.recordsDao.allSnapshots(NetRegion.jp)).single;
    expect(snapshot.officialRating, 300);
    expect(snapshot.total, result.records!.b50.total);
    expect(snapshot.takenAt.toUtc(), DateTime.utc(2026, 12, 24, 8));
    expect(await records(), isEmpty);
    expect(await db.userDao.playerProfile(NetRegion.intl), isNull);
  });

  test('比較新的檔案：分開算新增、更新、沒變的筆數', () async {
    await write(
      exportFile(
        exportedAt: t,
        records: [
          netRecord('Saika', achievement: 1000000),
          netRecord('A', achievement: 900000),
          netRecord('B', achievement: 900000),
        ],
      ),
    );
    final result = await write(
      exportFile(
        exportedAt: t.add(day),
        records: [
          netRecord('Saika', achievement: 1000000, fc: 'fc'),
          netRecord('A', achievement: 910000),
          netRecord('B', achievement: 900000),
          netRecord('C', achievement: 800000),
        ],
      ),
    );
    expect((result.addedRecords, result.updatedRecords), (1, 2));
  });

  test('比較舊的檔案：只補遊玩紀錄，成績、玩家資料、快照都不動', () async {
    await write(
      exportFile(
        exportedAt: t,
        name: '新名字',
        rating: 400,
        records: [netRecord('Saika', achievement: 1005000, fc: 'ap')],
        plays: [netPlay('Saika', playedAt: t.subtract(day))],
      ),
    );
    final result = await write(
      exportFile(
        exportedAt: t.subtract(day),
        name: '舊名字',
        records: [
          netRecord('Saika', achievement: 980000),
          netRecord('A', achievement: 900000),
        ],
        plays: [
          netPlay('Saika', playedAt: t.subtract(day)),
          netPlay('Saika', playedAt: t.subtract(day * 2)),
        ],
      ),
    );
    expect(
      (result.plan.records, result.plan.player),
      (FileAge.older, FileAge.older),
    );
    expect(result.records, isNull);
    expect((result.plays.total, result.plays.inserted), (2, 1));

    expect(await records(), [('Saika', 1005000, 'ap')]);
    final profile = (await db.userDao.playerProfile(NetRegion.intl))!;
    expect((profile.name, profile.officialRating), ('新名字', 400));
    expect(await db.recordsDao.allSnapshots(NetRegion.intl), hasLength(1));
    expect(await db.recordsDao.recentPlays(NetRegion.intl), hasLength(2));
  });

  test('同一個檔案再匯入一次：什麼都沒多', () async {
    final file = exportFile(
      exportedAt: t,
      plays: [netPlay('Saika', playedAt: t.subtract(day))],
    );
    await write(file);
    final again = await write(file);
    expect(again.plan.records, FileAge.same);
    expect(again.records, isNull);
    expect(again.plays.inserted, 0);
    expect(await db.recordsDao.allSnapshots(NetRegion.intl), hasLength(1));
  });

  test('玩家資料和成績分開判斷新舊；別區的不算', () async {
    await db.userDao.savePlayerProfile(
      region: NetRegion.intl,
      name: '剛抓的',
      title: null,
      officialRating: 500,
      fetchedAt: t.add(day),
    );
    final file = exportFile(exportedAt: t);
    final plan = await planImport(db, file, takenAt: t);
    expect((plan.writesRecords, plan.writesPlayer), (true, false));
    expect((plan.savedPlayerName, plan.lastSync), ('剛抓的', null));

    await write(file);
    expect((await db.userDao.playerProfile(NetRegion.intl))!.name, '剛抓的');
    expect(await records(), hasLength(1));

    final jp = await planImport(
      db,
      exportFile(region: NetRegion.jp, exportedAt: t),
      takenAt: t,
    );
    expect((jp.records, jp.player), (FileAge.newer, FileAge.newer));
    expect(jp.savedPlayerName, isNull);
  });

  test('最後一步失敗：前面寫的玩家資料和成績也復原', () async {
    await db.customStatement('DROP TABLE plays');
    await expectLater(
      write(
        exportFile(
          exportedAt: t,
          plays: [netPlay('Saika', playedAt: t.subtract(day))],
        ),
      ),
      throwsA(
        isA<SyncWriteException>().having(
          (e) => e.kind,
          'kind',
          SyncWriteErrorKind.database,
        ),
      ),
    );
    expect(await db.userDao.playerProfile(NetRegion.intl), isNull);
    expect(await records(), isEmpty);
    expect(await db.recordsDao.allSnapshots(NetRegion.intl), isEmpty);
  });
}
