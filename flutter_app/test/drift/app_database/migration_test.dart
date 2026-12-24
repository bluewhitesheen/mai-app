// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('v1 → v2：歌曲資料原封不動，看不出地區的舊使用者資料清掉', () async {
    // 用 v1 的 schema（手機上舊版 app 的資料庫）放一點資料再升級。
    const imported = 1766500000; // drift 的 DateTime 存 unix 秒數
    final oldBest = v1.BestRecordsData(
      id: 1,
      songId: 'Fraq',
      type: 'dx',
      difficulty: 'master',
      achievement: 1000000,
      rawTitle: 'Fraq',
      updatedAt: imported,
    );
    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.songs,
          v1.SongsData(
            id: 'Fraq',
            title: 'Fraq',
            artist: 'a',
            category: 'maimai',
            imageName: 'x.png',
            versionId: 0,
            isLocked: 0,
            isUtage: 0,
            removed: 1,
          ),
        );
        batch.insert(
          oldDb.charts,
          v1.ChartsData(
            songId: 'Fraq',
            type: 'dx',
            difficulty: 'master',
            levelJp: '13+',
            constantJp: 13.8,
            inJp: 1,
            levelIntl: '13+',
            constantIntl: 13.7,
            inIntl: 1,
            isNewJp: 0,
            isNewIntl: 1,
            removed: 0,
          ),
        );
        batch.insert(
          oldDb.versions,
          const v1.VersionsData(id: 0, name: 'maimai'),
        );
        batch.insert(
          oldDb.catalogMeta,
          const v1.CatalogMetaData(
            id: 1,
            dataVersion: '2026-12-11+000000000000',
            formatVersion: 1,
            sourceDate: '2026-12-11',
            source: 'bundled',
            importedAt: imported,
            songCount: 1,
            chartCount: 1,
          ),
        );
        batch.insert(oldDb.bestRecords, oldBest);
        batch.insert(
          oldDb.ratingSnapshots,
          const v1.RatingSnapshotsData(
            id: 1,
            takenAt: imported,
            total: 1,
            newTotal: 0,
            oldTotal: 1,
          ),
        );
      },
      validateItems: (newDb) async {
        final song = (await newDb.select(newDb.songs).get()).single;
        expect((song.id, song.artist, song.removed), ('Fraq', 'a', 1));
        final chart = (await newDb.select(newDb.charts).get()).single;
        expect((chart.constantJp, chart.constantIntl), (13.8, 13.7));
        expect((chart.isNewJp, chart.isNewIntl), (0, 1));
        expect(
          (await newDb.select(newDb.versions).get()).single.name,
          'maimai',
        );
        final meta = (await newDb.select(newDb.catalogMeta).get()).single;
        expect(meta.dataVersion, '2026-12-11+000000000000');
        expect(meta.sourceDate, '2026-12-11');

        expect(await newDb.select(newDb.bestRecords).get(), isEmpty);
        expect(await newDb.select(newDb.plays).get(), isEmpty);
        expect(await newDb.select(newDb.ratingSnapshots).get(), isEmpty);
      },
    );
  });

  test('升級上來的資料庫可以照常用：兩區各寫一筆同一個譜面', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    const record = BestRecordInput(
      songId: 'Fraq',
      type: 'dx',
      difficulty: 'master',
      achievement: 1000000,
      rawTitle: 'Fraq',
    );
    for (final region in NetRegion.values) {
      await db.recordsDao.upsertBestRecords([record], region: region);
      expect(await db.recordsDao.hasBestRecords(region), isTrue);
    }
    await db.userDao.saveNetRegion(NetRegion.jp);
    expect(await db.userDao.savedNetRegion(), NetRegion.jp);
  });
}
