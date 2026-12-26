// 線上更新歌曲資料：比新舊、ETag、壞資料保留原本的、目前版本的門檻、HTTP。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/songs/catalog_update.dart';

import '../../support/catalog_fixture.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final sample = loadCatalogSample();

  /// data_sample.json，日期換成 [date]。
  Uint8List data(String date, {void Function(Map<String, Object?>)? edit}) {
    final json =
        jsonDecode(dataSampleFile.readAsStringSync()) as Map<String, Object?>;
    json['updateTime'] = '${date}T00:00:00.000Z';
    edit?.call(json);
    return utf8.encode(jsonEncode(json));
  }

  final sentEtags = <String?>[];
  setUp(sentEtags.clear);

  Future<CatalogUpdateStatus> run(Uint8List? bytes, {String etag = 'e1'}) =>
      updateCatalog(
        db,
        fetch: (sent) async {
          sentEtags.add(sent);
          return bytes == null ? null : (bytes: bytes, etag: etag);
        },
        // sample 只有 16 首，用不了正式的門檻。
        convert: (bytes, installed) async =>
            convertRemoteCatalog(bytes, installed, minVersionSongs: 1),
      );

  test('比較新就換掉，記成下載的；之後帶 ETag，沒變就不動', () async {
    await db.catalogDao.replaceCatalog(sample);
    expect(await run(data('2027-01-05')), CatalogUpdateStatus.updated);
    final meta = (await db.catalogDao.currentMeta())!;
    expect(meta.sourceDate, '2027-01-05');
    expect(meta.source, CatalogSource.downloaded);
    expect(meta.songCount, sample.songs.length);

    expect(await run(null), CatalogUpdateStatus.upToDate);
    expect(sentEtags, [null, 'e1']);
    expect(await db.catalogDao.currentMeta(), meta);
  });

  test('比較舊、或內容一樣就不換，但記下 ETag', () async {
    await db.catalogDao.replaceCatalog(sample);
    final before = await db.catalogDao.currentMeta();
    expect(await run(data('2020-01-01')), CatalogUpdateStatus.upToDate);
    expect(
      await run(dataSampleFile.readAsBytesSync(), etag: 'e2'),
      CatalogUpdateStatus.upToDate,
    );
    expect(await run(null), CatalogUpdateStatus.upToDate);
    expect(sentEtags, [null, 'e1', 'e2']);
    expect(await db.catalogDao.currentMeta(), before);
  });

  test('裝著的換成別份之後不帶舊的 ETag', () async {
    await db.catalogDao.replaceCatalog(sample);
    await run(data('2027-01-05'));
    await db.catalogDao.replaceCatalog(modifiedCatalog(sample));
    await run(null);
    expect(sentEtags, [null, null]);
  });

  test('下載失敗、格式不對、歌少太多：保留原本的，也不記 ETag', () async {
    await db.catalogDao.replaceCatalog(sample);
    final before = await db.catalogDao.currentMeta();
    expect(
      await updateCatalog(
        db,
        fetch: (_) async => throw const SocketException('offline'),
      ),
      CatalogUpdateStatus.failed,
    );
    for (final bytes in [
      utf8.encode('<html>'),
      Uint8List.fromList([0xff]),
      data('2027-01-05', edit: (j) => j['songs'] = 'x'),
      data('2027-01-05', edit: (j) => j['songs'] = <Object?>[]),
      data('2027-01-05', edit: (j) => (j['songs']! as List).removeRange(0, 3)),
    ]) {
      expect(await run(bytes), CatalogUpdateStatus.failed);
    }
    expect(sentEtags, everyElement(isNull));
    expect(await db.catalogDao.currentMeta(), before);
  });

  test('目前版本：歌太少的新版本先不算', () {
    CatalogChart chart(String song, int version, [String diff = 'master']) =>
        CatalogChart(
          songId: song,
          type: 'dx',
          difficulty: diff,
          levelJp: '13',
          constantJp: 13,
          versionJpId: version,
          inJp: true,
          levelIntl: '13',
          constantIntl: 13,
          versionIntlId: version,
          inIntl: true,
        );
    final charts = [
      for (var i = 0; i < 10; i++) chart('old$i', 4),
      // 同一首的譜面再多也只算一首
      for (final d in DifficultyCode.all) chart('new', 5, d),
    ];
    int? current(List<CatalogChart> charts, int min) =>
        currentVersionOf(charts, intl: false, minSongs: min);
    expect(current(charts, 1), 5);
    expect(current(charts, 10), 4);
    expect(
      current([...charts, for (var i = 0; i < 9; i++) chart('n$i', 5)], 10),
      5,
    );
  });

  test('正式的門檻和 isolate：完整資料的結果跟電腦轉的一樣', () async {
    final file = File('../../mai-bot/data.json');
    if (!file.existsSync()) return markTestSkipped('沒有 mai-bot clone');
    final catalog = (await convertRemoteCatalogInBackground(
      file.readAsBytesSync(),
      null,
    ))!;
    final bundled = loadBundledCatalogFile();
    if (catalog.sourceDate != bundled.sourceDate) {
      return markTestSkipped('mai-bot clone 跟內建資料不是同一天');
    }
    expect(catalog.dataVersion, bundled.dataVersion);
  });

  test('HTTP：200 帶回內容和 ETag、304 是 null、其他狀態碼丟例外', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path != '/data.json') {
        response.statusCode = 404;
      } else if (request.headers.value('if-none-match') == 'W/"a"') {
        response.statusCode = 304;
      } else {
        response.headers
          ..set('etag', 'W/"a"')
          ..set('content-encoding', 'gzip');
        response.add(gzip.encode(utf8.encode('{}')));
      }
      await response.close();
    });
    final base = Uri.parse('http://127.0.0.1:${server.port}');
    final uri = base.resolve('/data.json');
    final got = (await fetchRemoteCatalog(null, uri: uri))!;
    expect(utf8.decode(got.bytes), '{}');
    expect(got.etag, 'W/"a"');
    expect(await fetchRemoteCatalog(got.etag, uri: uri), isNull);
    await expectLater(
      fetchRemoteCatalog(null, uri: base.resolve('/no')),
      throwsA(isA<HttpException>()),
    );
  });
}
