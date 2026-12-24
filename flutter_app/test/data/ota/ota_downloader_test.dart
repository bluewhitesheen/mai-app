// 下載版本檔與歌曲資料、驗證，以及接上 importCatalogIfChanged。
// 伺服器是本機的 HttpServer，不連外網。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/songs/bundled_catalog.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_downloader.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';

import '../../support/catalog_fixture.dart';
import '../../support/ota_support.dart';

void main() {
  final sampleBytes = File('test/fixtures/catalog_sample.json')
      .readAsBytesSync();
  final sample = loadCatalogSample();

  /// [bytes] 對應的版本檔項目；可以個別改成不符的值
  OtaCatalogEntry entryFor(
    Uint8List bytes, {
    Uri? url,
    int formatVersion = catalogFormatVersion,
    String? dataVersion,
    String? sourceDate,
    String? hash,
    int? size,
    int? songs,
    int? charts,
  }) => OtaCatalogEntry(
    formatVersion: formatVersion,
    dataVersion: dataVersion ?? sample.dataVersion,
    sourceDate: sourceDate ?? sample.sourceDate!,
    url: url ?? Uri.parse('https://p.example/c.json'),
    sha256: hash ?? '${sha256.convert(bytes)}',
    bytes: size ?? bytes.length,
    songCount: songs ?? sample.songs.length,
    chartCount: charts ?? sample.charts.length,
  );

  group('verifyCatalogBytes', () {
    test('全部相符', () {
      final c = verifyCatalogBytes(sampleBytes, entryFor(sampleBytes));
      expect(c.dataVersion, sample.dataVersion);
      expect(c.charts, hasLength(sample.charts.length));
    });

    test('sha256 不符', () {
      expect(
        () => verifyCatalogBytes(
          sampleBytes,
          entryFor(sampleBytes, hash: '0' * 64),
        ),
        throwsOta(OtaErrorKind.hashMismatch),
      );
      final broken = Uint8List.fromList(sampleBytes)..[100] ^= 1;
      expect(
        () => verifyCatalogBytes(broken, entryFor(sampleBytes)),
        throwsOta(OtaErrorKind.hashMismatch),
      );
    });

    test('大小、資料版本、日期、歌曲數、譜面數任一不符', () {
      for (final entry in [
        entryFor(sampleBytes, size: sampleBytes.length + 1),
        entryFor(sampleBytes, dataVersion: 'other'),
        entryFor(sampleBytes, sourceDate: '2026-12-12'),
        entryFor(sampleBytes, songs: sample.songs.length + 1),
        entryFor(sampleBytes, charts: sample.charts.length - 1),
      ]) {
        expect(
          () => verifyCatalogBytes(sampleBytes, entry),
          throwsOta(OtaErrorKind.invalidContent),
        );
      }
    });

    test('雜湊對但內容讀不懂，或檔案的格式版本和版本檔不同', () {
      for (final text in [
        'not json',
        '{}',
        jsonEncode(loadCatalogSampleJson()..['formatVersion'] = 2),
      ]) {
        final bytes = utf8.encode(text);
        expect(
          () => verifyCatalogBytes(bytes, entryFor(bytes)),
          throwsOta(OtaErrorKind.invalidContent),
          reason: text.substring(0, 2),
        );
      }
    });
  });

  group('連本機伺服器', () {
    late HttpServer server;
    late OtaClient client;
    late OtaDownloader downloader;
    late List<String> hits;
    late int catalogStatus;
    late Map<String, Object?> manifest;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      hits = [];
      catalogStatus = 200;
      final base = 'http://127.0.0.1:${server.port}';
      manifest = sampleManifestJson()
        ..['catalog'] = {
          'formatVersion': 1,
          'dataVersion': sample.dataVersion,
          'sourceDate': sample.sourceDate,
          'url': '$base/catalog.json',
          'sha256': '${sha256.convert(sampleBytes)}',
          'bytes': sampleBytes.length,
          'songCount': sample.songs.length,
          'chartCount': sample.charts.length,
        }
        ..['covers'] = {'baseUrl': '$base/covers/'};
      server.listen((r) {
        hits.add(r.uri.path);
        // Hosting 會壓縮；大小和雜湊都以解壓後的內容為準
        r.response.headers.set('content-encoding', 'gzip');
        if (r.uri.path == '/manifest.json') {
          r.response.add(gzip.encode(utf8.encode(jsonEncode(manifest))));
        } else {
          r.response
            ..statusCode = catalogStatus
            ..add(gzip.encode(sampleBytes));
        }
        r.response.close();
      });
      client = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
      downloader = OtaDownloader(client);
    });
    tearDown(() async {
      client.close();
      await server.close(force: true);
    });

    Future<OtaManifest> fetchManifest() => downloader.fetchManifest(
      Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
    );

    test('版本檔超過大小上限', () async {
      manifest['padding'] = 'x' * otaMaxManifestBytes;
      await expectLater(fetchManifest(), throwsOta(OtaErrorKind.tooLarge));
    });

    test('格式版本不支援、寫的大小超過上限：不下載', () async {
      await expectLater(
        downloader.fetchCatalogBytes(entryFor(sampleBytes, formatVersion: 2)),
        throwsOta(OtaErrorKind.unsupportedVersion),
      );
      await expectLater(
        downloader.fetchCatalogBytes(
          entryFor(sampleBytes, size: otaMaxCatalogBytes + 1),
        ),
        throwsOta(OtaErrorKind.tooLarge),
      );
      expect(hits, isEmpty);
    });

    test('實際內容比版本檔寫的大：中斷', () async {
      await expectLater(
        downloader.fetchCatalogBytes(
          entryFor(
            sampleBytes,
            url: Uri.parse('http://127.0.0.1:${server.port}/catalog.json'),
            size: sampleBytes.length - 1,
          ),
        ),
        throwsOta(OtaErrorKind.tooLarge),
      );
    });

    group('接上 importCatalogIfChanged', () {
      late AppDatabase db;
      setUp(() => db = AppDatabase(NativeDatabase.memory()));
      tearDown(() => db.close());

      Future<CatalogImportResult> update() async {
        final entry = (await fetchManifest()).catalog;
        return importCatalogIfChanged(
          db,
          source: CatalogSource.ota,
          loadBytes: () => downloader.fetchCatalogBytes(entry),
          decode: verifyingCatalogDecoder(entry),
        );
      }

      test('下載、在別的 isolate 驗證、匯入；再來一次不用換', () async {
        final first = await update();
        expect(first.error, isNull);
        expect(first.status, CatalogImportStatus.imported);
        final meta = (await db.catalogDao.currentMeta())!;
        expect(meta.source, CatalogSource.ota);
        expect(meta.dataVersion, sample.dataVersion);
        expect(meta.songCount, sample.songs.length);

        expect((await update()).status, CatalogImportStatus.upToDate);
      });

      test('404、雜湊不符：錯誤種類帶得出來，資料庫不動', () async {
        Matcher failedWith(OtaErrorKind kind) => isA<CatalogImportResult>()
            .having((r) => r.status, 'status', CatalogImportStatus.failed)
            .having((r) => (r.error! as OtaException).kind, 'kind', kind);

        catalogStatus = 404;
        expect(await update(), failedWith(OtaErrorKind.http));
        catalogStatus = 200;
        (manifest['catalog']! as Map<String, Object?>)['sha256'] = '0' * 64;
        expect(await update(), failedWith(OtaErrorKind.hashMismatch));
        expect(await db.catalogDao.currentMeta(), isNull);
      });
    });
  });
}
