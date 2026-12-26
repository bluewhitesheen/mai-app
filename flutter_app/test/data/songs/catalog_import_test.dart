// 啟動時匯入歌曲資料：第一次匯入、版本相同不重匯、版本不同重匯、壞檔不當掉、
// 空目錄拒絕、真的在別的 isolate 解析。
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/songs/catalog_import.dart';

import '../../support/catalog_fixture.dart';

Uint8List _bytesOf(Map<String, Object?> json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

/// sample 的 JSON，`dataVersion`（和 [edit]）改掉
Uint8List _sampleWith(
  String dataVersion, {
  void Function(Map<String, Object?> json)? edit,
}) {
  final json = loadCatalogSampleJson()..['dataVersion'] = dataVersion;
  edit?.call(json);
  return _bytesOf(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final sampleBytes = File('test/fixtures/catalog_sample.json')
      .readAsBytesSync();
  final sample = loadCatalogSample();

  Future<CatalogImportResult> run(
    Uint8List bytes, {
    CatalogDecoder decode = decodeCatalogInline,
    DateTime? now,
  }) => importCatalogIfChanged(
    db,
    loadBytes: () async => bytes,
    decode: decode,
    now: now,
  );

  group('decodeCatalogIfChanged', () {
    final InstalledCatalog same = (
      dataVersion: sample.dataVersion,
      formatVersion: sample.formatVersion,
      sourceDate: sample.sourceDate,
      downloaded: false,
    );

    test('版本一樣回傳 null，不一樣才完整解析', () {
      expect(decodeCatalogIfChanged(sampleBytes, same), isNull);
      final parsed = decodeCatalogIfChanged(sampleBytes, null)!;
      expect(parsed.dataVersion, sample.dataVersion);
      expect(parsed.songs, hasLength(sample.songs.length));
      expect(parsed.charts, hasLength(sample.charts.length));
    });

    test('壞檔丟 FormatException（JSON 壞掉、格式版本不對、欄位型別錯）', () {
      expect(
        () => decodeCatalogIfChanged(
          Uint8List.fromList(utf8.encode('{"formatVersion":1,')),
          null,
        ),
        throwsFormatException,
      );
      expect(
        () => decodeCatalogIfChanged(
          _sampleWith('v2', edit: (j) => j['formatVersion'] = 2),
          null,
        ),
        throwsA(isA<UnsupportedCatalogFormatException>()),
      );
      expect(
        () => decodeCatalogIfChanged(
          _sampleWith('v2', edit: (j) => j['songs'] = 'oops'),
          null,
        ),
        throwsFormatException,
      );
      // 不是 UTF-8
      expect(
        () => decodeCatalogIfChanged(Uint8List.fromList([0xff, 0xfe]), null),
        throwsFormatException,
      );
    });

    test('格式版本不對時，dataVersion 一樣也不會當成「已是最新」', () {
      final bytes = _sampleWith(
        sample.dataVersion,
        edit: (j) => j['formatVersion'] = 2,
      );
      expect(
        () => decodeCatalogIfChanged(bytes, same),
        throwsA(isA<UnsupportedCatalogFormatException>()),
      );
    });

    test('decodeCatalogInBackground 在別的 isolate 解析，結果一樣', () async {
      final parsed = (await decodeCatalogInBackground(sampleBytes, null))!;
      expect(parsed.dataVersion, sample.dataVersion);
      expect(parsed.charts, hasLength(sample.charts.length));
      expect(await decodeCatalogInBackground(sampleBytes, same), isNull);
    });

    test('別的 isolate 裡的錯誤會傳回來（呼叫端接得到）', () async {
      await expectLater(
        decodeCatalogInBackground(Uint8List.fromList([0x7b]), null),
        throwsFormatException,
      );
    });
  });

  group('importCatalogIfChanged', () {
    test('第一次匯入：寫進資料庫、meta 記內建來源', () async {
      final t0 = DateTime(2026, 12, 23, 10);
      final r = await run(sampleBytes, now: t0);
      expect(r.status, CatalogImportStatus.imported);
      expect(r.dataVersion, sample.dataVersion);
      expect(r.hasCatalog, isTrue);
      expect(r.replaced!.songs, sample.songs.length);
      expect(r.replaced!.charts, sample.charts.length);

      final meta = (await db.catalogDao.currentMeta())!;
      expect(meta.dataVersion, sample.dataVersion);
      expect(meta.source, 'bundled');
      expect(meta.importedAt, t0);
      expect(
        await db.catalogDao.chartsForRegion(NetRegion.intl),
        hasLength(sample.charts.where((c) => c.inIntl).length),
      );
    });

    test('版本相同不重匯：meta 的匯入時間不變', () async {
      final t0 = DateTime(2026, 12, 23, 10);
      await run(sampleBytes, now: t0);
      var decoded = 0;
      final r = await run(
        sampleBytes,
        now: DateTime(2026, 12, 24),
        decode: (bytes, installed) {
          decoded++;
          return decodeCatalogInline(bytes, installed);
        },
      );
      expect(decoded, 1);
      expect(r.status, CatalogImportStatus.upToDate);
      expect(r.dataVersion, sample.dataVersion);
      expect(r.replaced, isNull);
      expect((await db.catalogDao.currentMeta())!.importedAt, t0);
    });

    test('版本不同重匯：換成新資料，成績不動', () async {
      await run(sampleBytes);
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Saika',
          type: 'dx',
          difficulty: 'master',
          achievement: 1004000,
          rawTitle: 'Saika',
        ),
      ], region: NetRegion.intl);

      // 新版：Saika MASTER 國際版定數改了、拿掉 TRUST
      final next = _sampleWith(
        '2027-01-01+000000000000',
        edit: (j) {
          final songs = (j['songs']! as List).cast<Map<String, Object?>>();
          songs.removeWhere((s) => s['id'] == 'TRUST');
          final saika = songs.firstWhere((s) => s['id'] == 'Saika');
          final master = (saika['charts']! as List)
              .cast<Map<String, Object?>>()
              .firstWhere((c) => c['difficulty'] == 'master');
          master['intl'] = ['12+', 12.9, 14, true];
        },
      );
      final r = await run(next);
      expect(r.status, CatalogImportStatus.imported);
      expect(r.dataVersion, '2027-01-01+000000000000');
      expect(r.replaced!.removedSongs, 1);

      final meta = (await db.catalogDao.currentMeta())!;
      expect(meta.dataVersion, '2027-01-01+000000000000');
      final saika = (await db.catalogDao.chartByKey('Saika', 'dx', 'master'))!;
      expect(saika.constantIntl, 12.9);
      final records = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
      expect(records, hasLength(1));
      expect(records.single.record.achievement, 1004000);
      expect(records.single.chart!.constantIntl, 12.9);
    });

    test('壞檔不當掉：回傳 failed，舊資料照用', () async {
      await run(sampleBytes);
      final broken = <String, Uint8List>{
        'JSON 壞掉': Uint8List.fromList(utf8.encode('{"formatVersion":1,')),
        '格式版本不對': _sampleWith('v2', edit: (j) => j['formatVersion'] = 2),
        '譜面的值型別錯': _sampleWith(
          'v3',
          edit: (j) {
            final songs = (j['songs']! as List).cast<Map<String, Object?>>();
            (songs.first['charts']! as List)
                .cast<Map<String, Object?>>()
                .first['jp'] = [
              '13',
              'x',
              0,
              true,
            ];
          },
        ),
        '空檔': Uint8List(0),
      };
      for (final MapEntry(key: name, value: bytes) in broken.entries) {
        final r = await run(bytes);
        expect(r.status, CatalogImportStatus.failed, reason: name);
        expect(r.error, isA<FormatException>(), reason: name);
        expect(r.dataVersion, sample.dataVersion, reason: name);
        expect(r.hasCatalog, isTrue, reason: name);
        expect(
          (await db.catalogDao.currentMeta())!.dataVersion,
          sample.dataVersion,
          reason: name,
        );
        expect(
          await db.catalogDao.chartsForRegion(NetRegion.intl),
          hasLength(sample.charts.where((c) => c.inIntl).length),
          reason: name,
        );
      }
    });

    test('第一次就是壞檔：failed、資料庫沒有歌曲資料，不丟例外', () async {
      final r = await run(Uint8List.fromList(utf8.encode('not json')));
      expect(r.status, CatalogImportStatus.failed);
      expect(r.hasCatalog, isFalse);
      expect(await db.catalogDao.currentMeta(), isNull);
    });

    test('讀檔失敗、解析途中丟別的錯誤也不當掉', () async {
      final r1 = await importCatalogIfChanged(
        db,
        loadBytes: () async => throw const FileSystemException('no asset'),
        decode: decodeCatalogInline,
      );
      expect(r1.status, CatalogImportStatus.failed);
      expect(r1.error, isA<FileSystemException>());

      final r2 = await importCatalogIfChanged(
        db,
        loadBytes: () async => sampleBytes,
        decode: (_, _) async => throw StateError('boom'),
      );
      expect(r2.status, CatalogImportStatus.failed);
      expect(r2.error, isA<StateError>());
    });

    test('已安裝的格式版本不同：dataVersion 一樣也用內建的換掉', () async {
      await run(sampleBytes);
      await db
          .update(db.catalogMeta)
          .write(
            const CatalogMetaCompanion(
              formatVersion: Value(catalogFormatVersion + 1),
            ),
          );
      final r = await run(sampleBytes);
      expect(r.status, CatalogImportStatus.imported);
      expect(
        (await db.catalogDao.currentMeta())!.formatVersion,
        catalogFormatVersion,
      );
    });

    test('裝著下載的：內建的比較舊或同一天都不蓋掉，比較新才換', () async {
      await db.catalogDao.replaceCatalog(
        modifiedCatalog(sample, sourceDate: '2027-01-01'),
        source: CatalogSource.downloaded,
      );
      for (final (date, status) in [
        ('2026-12-31', CatalogImportStatus.upToDate),
        ('2027-01-01', CatalogImportStatus.upToDate),
        ('2027-01-02', CatalogImportStatus.imported),
      ]) {
        final r = await run(
          _sampleWith('v-$date', edit: (j) => j['sourceDate'] = date),
        );
        expect(r.status, status, reason: date);
      }
      expect((await db.catalogDao.currentMeta())!.source, 'bundled');
    });

    test('空目錄不匯入，歌曲數變少仍可匯入', () async {
      await run(sampleBytes, now: DateTime(2026, 12, 23, 10));
      Future<List<Object>> dump() async => [
        (await db.catalogDao.currentMeta())!,
        ...await db.select(db.versions).get(),
        ...await db.select(db.songs).get(),
        ...await db.select(db.charts).get(),
      ];
      final before = await dump();

      final empty = await run(_sampleWith('v2', edit: (j) => j['songs'] = []));
      expect(empty.status, CatalogImportStatus.failed);
      expect(empty.error, isA<CatalogRejectedException>());
      expect(empty.dataVersion, sample.dataVersion);
      expect(await dump(), before);

      void fewer(Map<String, Object?> j) =>
          (j['songs']! as List).removeRange(0, 2);
      final r = await run(_sampleWith('v2', edit: fewer));
      expect(r.status, CatalogImportStatus.imported);
    });

    test('第一次就是空目錄：failed，資料庫還是空的', () async {
      final r = await run(
        _sampleWith('v2', edit: (j) => j['songs'] = <Object?>[]),
      );
      expect(r.status, CatalogImportStatus.failed);
      expect(r.hasCatalog, isFalse);
      expect(await db.catalogDao.currentMeta(), isNull);
      expect(await db.select(db.versions).get(), isEmpty);
    });

    test('內建資料（真的 asset、真的 isolate）：第一次匯入，第二次不重匯', () async {
      final r = await importBundledCatalog(db);
      final file = loadBundledCatalogFile();
      expect(r.status, CatalogImportStatus.imported);
      expect(r.dataVersion, file.dataVersion);
      expect(r.replaced!.songs, file.songs.length);
      expect(r.replaced!.charts, file.charts.length);

      final again = await importBundledCatalog(db);
      expect(again.status, CatalogImportStatus.upToDate);
      expect(again.dataVersion, file.dataVersion);
    });
  });
}
