// 啟動時匯入歌曲資料：第一次匯入、版本相同不重匯、版本不同重匯、壞檔不當掉、
// OTA 和內建資料互換的規則、空目錄與數量大減拒絕、真的在別的 isolate 解析。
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
    String source = CatalogSource.bundled,
    DateTime? now,
  }) => importCatalogIfChanged(
    db,
    loadBytes: () async => bytes,
    decode: decode,
    source: source,
    now: now,
  );

  group('shouldImportCatalog', () {
    const bundled = CatalogSource.bundled, ota = CatalogSource.ota;
    const day = '2026-12-11', earlier = '2026-12-10', later = '2026-12-12';

    // 已安裝的是 v1；新來的預設是 v2
    bool should(
      String? from,
      String to, {
      String? installedDate = day,
      String? date = day,
      String dataVersion = 'v2',
      int formatVersion = catalogFormatVersion,
    }) => shouldImportCatalog(
      source: to,
      dataVersion: dataVersion,
      sourceDate: date,
      installed: from == null
          ? null
          : (
              dataVersion: 'v1',
              source: from,
              sourceDate: installedDate,
              formatVersion: formatVersion,
              songCount: 10,
              chartCount: 40,
            ),
    );

    test('資料庫是空的：任何來源都換，沒有日期也換', () {
      expect(should(null, bundled, date: null), isTrue);
      expect(should(null, ota, date: null), isTrue);
    });

    test('dataVersion 一樣：四種來源組合都不換', () {
      for (final from in [bundled, ota]) {
        for (final to in [bundled, ota]) {
          expect(
            should(from, to, dataVersion: 'v1', date: later),
            isFalse,
            reason: '$from → $to',
          );
        }
      }
    });

    test('OTA → OTA：不看日期（同日修正版、Roll back、沒有日期都換）', () {
      expect(should(ota, ota, date: later), isTrue);
      expect(should(ota, ota), isTrue);
      expect(should(ota, ota, date: earlier), isTrue);
      expect(should(ota, ota, date: null), isTrue);
      expect(should(ota, ota, installedDate: null), isTrue);
    });

    test('內建 → OTA：日期不早於內建才換，日期缺一個就不換', () {
      expect(should(bundled, ota, date: later), isTrue);
      expect(should(bundled, ota), isTrue);
      expect(should(bundled, ota, date: earlier), isFalse);
      expect(should(bundled, ota, date: null), isFalse);
      expect(should(bundled, ota, installedDate: null), isFalse);
    });

    test('OTA → 內建：日期嚴格較新才換，日期缺一個就不換', () {
      expect(should(ota, bundled, date: later), isTrue);
      expect(should(ota, bundled), isFalse);
      expect(should(ota, bundled, date: earlier), isFalse);
      expect(should(ota, bundled, date: null), isFalse);
      expect(should(ota, bundled, installedDate: null), isFalse);
    });

    test('內建 → 內建：不看日期', () {
      expect(should(bundled, bundled), isTrue);
      expect(should(bundled, bundled, date: earlier), isTrue);
      expect(should(bundled, bundled, date: null), isTrue);
    });

    test('已安裝的格式版本不同：內建直接換，OTA 照一般規則', () {
      const other = catalogFormatVersion + 1;
      for (final from in [bundled, ota]) {
        expect(
          should(
            from,
            bundled,
            formatVersion: other,
            dataVersion: 'v1',
            date: earlier,
          ),
          isTrue,
          reason: from,
        );
      }
      expect(
        should(bundled, ota, formatVersion: other, date: earlier),
        isFalse,
      );
      expect(should(ota, ota, formatVersion: other), isTrue);
    });
  });

  group('checkCatalogContent', () {
    // 只看數量，內容重複沒關係
    Catalog sized(int songs, int charts) => Catalog(
      dataVersion: 'v2',
      versions: const [],
      songs: List.filled(songs, sample.songs.first),
      charts: List.filled(charts, sample.charts.first),
      currentVersionJp: null,
      currentVersionIntl: null,
    );
    const InstalledCatalog installed = (
      dataVersion: 'v1',
      source: CatalogSource.ota,
      sourceDate: null,
      formatVersion: catalogFormatVersion,
      songCount: 100,
      chartCount: 1000,
    );
    void check(
      int songs,
      int charts, {
      String source = CatalogSource.ota,
      InstalledCatalog? before = installed,
    }) => checkCatalogContent(
      sized(songs, charts),
      source: source,
      installed: before,
    );
    final rejected = throwsA(isA<CatalogRejectedException>());

    test('沒有歌曲或沒有譜面：不管來源、資料庫是不是空的都拒絕', () {
      for (final source in [CatalogSource.bundled, CatalogSource.ota]) {
        for (final before in [installed, null]) {
          for (final (songs, charts) in [(0, 0), (0, 1000), (100, 0)]) {
            expect(
              () => check(songs, charts, source: source, before: before),
              rejected,
              reason: '$source $before $songs/$charts',
            );
          }
        }
      }
    });

    test('OTA：少 9% 可以，剛好 10% 拒絕（歌曲數、譜面數分開看）', () {
      check(91, 910);
      check(120, 1200);
      check(100, 901);
      expect(() => check(90, 1000), rejected);
      expect(() => check(100, 900), rejected);
      expect(() => check(50, 500), rejected);
    });

    test('內建的、資料庫是空的：不比數量', () {
      check(1, 1, source: CatalogSource.bundled);
      check(1, 1, before: null);
    });
  });

  group('decodeCatalogIfChanged', () {
    const bundled = CatalogSource.bundled;
    final InstalledCatalog same = (
      dataVersion: sample.dataVersion,
      source: bundled,
      sourceDate: sample.sourceDate,
      formatVersion: sample.formatVersion,
      songCount: sample.songs.length,
      chartCount: sample.charts.length,
    );

    test('版本一樣回傳 null，不一樣才完整解析', () {
      expect(decodeCatalogIfChanged(sampleBytes, same, bundled), isNull);
      final parsed = decodeCatalogIfChanged(sampleBytes, null, bundled)!;
      expect(parsed.dataVersion, sample.dataVersion);
      expect(parsed.songs, hasLength(sample.songs.length));
      expect(parsed.charts, hasLength(sample.charts.length));
    });

    test('壞檔丟 FormatException（JSON 壞掉、格式版本不對、欄位型別錯）', () {
      expect(
        () => decodeCatalogIfChanged(
          Uint8List.fromList(utf8.encode('{"formatVersion":1,')),
          null,
          bundled,
        ),
        throwsFormatException,
      );
      expect(
        () => decodeCatalogIfChanged(
          _sampleWith('v2', edit: (j) => j['formatVersion'] = 2),
          null,
          bundled,
        ),
        throwsA(isA<UnsupportedCatalogFormatException>()),
      );
      expect(
        () => decodeCatalogIfChanged(
          _sampleWith('v2', edit: (j) => j['songs'] = 'oops'),
          null,
          bundled,
        ),
        throwsFormatException,
      );
      // 不是 UTF-8
      expect(
        () => decodeCatalogIfChanged(
          Uint8List.fromList([0xff, 0xfe]),
          null,
          bundled,
        ),
        throwsFormatException,
      );
    });

    test('格式版本不對時，dataVersion 一樣也不會當成「已是最新」', () {
      final bytes = _sampleWith(
        sample.dataVersion,
        edit: (j) => j['formatVersion'] = 2,
      );
      expect(
        () => decodeCatalogIfChanged(bytes, same, bundled),
        throwsA(isA<UnsupportedCatalogFormatException>()),
      );
    });

    test('decodeCatalogInBackground 在別的 isolate 解析，結果一樣', () async {
      final parsed = (await decodeCatalogInBackground(
        sampleBytes,
        null,
        bundled,
      ))!;
      expect(parsed.dataVersion, sample.dataVersion);
      expect(parsed.charts, hasLength(sample.charts.length));
      expect(
        await decodeCatalogInBackground(sampleBytes, same, bundled),
        isNull,
      );
    });

    test('別的 isolate 裡的錯誤會傳回來（呼叫端接得到）', () async {
      await expectLater(
        decodeCatalogInBackground(
          Uint8List.fromList([0x7b]),
          null,
          bundled,
        ),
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
        decode: (bytes, installed, source) {
          decoded++;
          return decodeCatalogInline(bytes, installed, source);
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
        decode: (_, _, _) async => throw StateError('boom'),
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

    test('OTA：同日修正版、Roll back 到較舊日期都會換，source 記 ota', () async {
      await run(sampleBytes);
      final day = sample.sourceDate!;
      for (final (version, date) in [
        ('ota-same-day', day),
        ('ota-new', '2099-01-01'),
        ('ota-rollback', '2000-01-01'),
      ]) {
        final r = await run(
          _sampleWith(version, edit: (j) => j['sourceDate'] = date),
          source: CatalogSource.ota,
        );
        expect(r.status, CatalogImportStatus.imported, reason: version);
        final meta = (await db.catalogDao.currentMeta())!;
        expect(meta.dataVersion, version);
        expect(meta.sourceDate, date);
        expect(meta.source, CatalogSource.ota);
      }
      // 已知例外：Roll back 的日期比內建舊，下次啟動改用內建，之後不再來回換
      expect((await run(sampleBytes)).status, CatalogImportStatus.imported);
      final again = await run(
        _sampleWith('ota-rollback', edit: (j) => j['sourceDate'] = '2000-01-01'),
        source: CatalogSource.ota,
      );
      expect(again.status, CatalogImportStatus.upToDate);
      expect(again.dataVersion, sample.dataVersion);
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

    test('空目錄、OTA 數量大減：failed，資料庫完全不變', () async {
      await run(sampleBytes, now: DateTime(2026, 12, 23, 10));
      Future<List<Object>> dump() async => [
        (await db.catalogDao.currentMeta())!,
        ...await db.select(db.versions).get(),
        ...await db.select(db.songs).get(),
        ...await db.select(db.charts).get(),
      ];
      final before = await dump();

      void empty(Map<String, Object?> j) => j['songs'] = <Object?>[];
      // 16 首拿掉 2 首（12.5%）
      void fewer(Map<String, Object?> j) =>
          (j['songs']! as List).removeRange(0, 2);
      for (final (name, source, edit) in [
        ('內建空目錄', CatalogSource.bundled, empty),
        ('OTA 空目錄', CatalogSource.ota, empty),
        ('OTA 少太多', CatalogSource.ota, fewer),
      ]) {
        final r = await run(_sampleWith('v2', edit: edit), source: source);
        expect(r.status, CatalogImportStatus.failed, reason: name);
        expect(r.error, isA<CatalogRejectedException>(), reason: name);
        expect(r.dataVersion, sample.dataVersion, reason: name);
        expect(await dump(), before, reason: name);
      }

      // 內建的少一樣多可以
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
