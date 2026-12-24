// 啟動時匯入歌曲資料：第一次匯入、版本相同不重匯、版本不同重匯、壞檔不當掉、
// OTA 資料不被內建的舊資料蓋掉、真的在別的 isolate 解析。
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/bundled_catalog.dart';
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

  group('shouldImportCatalog', () {
    InstalledCatalog installed(
      String dataVersion, {
      String source = CatalogSource.bundled,
      String? sourceDate = '2026-12-11',
    }) => (dataVersion: dataVersion, source: source, sourceDate: sourceDate);

    test('資料庫是空的：要', () {
      expect(
        shouldImportCatalog(
          dataVersion: 'a',
          sourceDate: null,
          installed: null,
        ),
        isTrue,
      );
    });

    test('dataVersion 一樣：不要；不一樣：要（不比大小）', () {
      expect(
        shouldImportCatalog(
          dataVersion: 'v1',
          sourceDate: '2026-12-11',
          installed: installed('v1'),
        ),
        isFalse,
      );
      expect(
        shouldImportCatalog(
          dataVersion: '2026-01-01+aaaaaaaaaaaa',
          sourceDate: '2026-01-01',
          installed: installed('2026-12-11+bbbbbbbbbbbb'),
        ),
        isTrue,
      );
    });

    test('資料庫是 OTA 的：只有日期比較新才要，日期缺一個就不要', () {
      final ota = installed('v-ota', source: CatalogSource.ota);
      expect(
        shouldImportCatalog(
          dataVersion: 'v-old',
          sourceDate: '2026-12-01',
          installed: ota,
        ),
        isFalse,
      );
      expect(
        shouldImportCatalog(
          dataVersion: 'v-same-day',
          sourceDate: '2026-12-11',
          installed: ota,
        ),
        isFalse,
      );
      expect(
        shouldImportCatalog(
          dataVersion: 'v-new',
          sourceDate: '2027-01-08',
          installed: ota,
        ),
        isTrue,
      );
      expect(
        shouldImportCatalog(
          dataVersion: 'v-new',
          sourceDate: null,
          installed: ota,
        ),
        isFalse,
      );
      expect(
        shouldImportCatalog(
          dataVersion: 'v-new',
          sourceDate: '2027-01-08',
          installed: installed(
            'v-ota',
            source: CatalogSource.ota,
            sourceDate: null,
          ),
        ),
        isFalse,
      );
    });
  });

  group('decodeCatalogIfChanged', () {
    test('版本一樣回傳 null，不一樣才完整解析', () {
      final same = (
        dataVersion: sample.dataVersion,
        source: CatalogSource.bundled,
        sourceDate: sample.sourceDate,
      );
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
      final same = (
        dataVersion: sample.dataVersion,
        source: CatalogSource.bundled,
        sourceDate: sample.sourceDate,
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
      expect(
        await decodeCatalogInBackground(sampleBytes, (
          dataVersion: sample.dataVersion,
          source: CatalogSource.bundled,
          sourceDate: sample.sourceDate,
        )),
        isNull,
      );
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
      expect(meta.source, CatalogSource.bundled);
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

    test('資料庫裡是比較新的 OTA 資料：內建的不蓋過去', () async {
      final ota = modifiedCatalog(
        sample,
        dataVersion: '2027-02-01+ffffffffffff',
        sourceDate: '2027-02-01',
      );
      await db.catalogDao.replaceCatalog(ota, source: CatalogSource.ota);
      final r = await run(sampleBytes);
      expect(r.status, CatalogImportStatus.upToDate);
      expect(r.dataVersion, '2027-02-01+ffffffffffff');
      final meta = (await db.catalogDao.currentMeta())!;
      expect(meta.source, CatalogSource.ota);
      expect(meta.dataVersion, '2027-02-01+ffffffffffff');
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
