// 檢查一次 OTA 的完整流程：檢查間隔、covers、換不換歌曲資料、失敗、和同步同時寫入。
// 伺服器是本機的 HttpServer，不連外網。
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/user_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_updater.dart';
import 'package:mai_app/data/songs/bundled_catalog.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/data/sync/sync_writer.dart';
import 'package:mai_app/domain/rating.dart';

import '../../support/app_overrides.dart';
import '../../support/catalog_fixture.dart';
import '../../support/net_pages.dart';
import '../../support/ota_support.dart';

void main() {
  late AppDatabase db;
  late FakeOtaSite site;
  late OtaClient client;
  late DateTime now;
  final sample = loadCatalogSample(); // 內建的，日期 2026-12-11

  setUp(() async {
    db = openTestDatabase();
    await db.catalogDao.replaceCatalog(sample, source: CatalogSource.bundled);
    site = await FakeOtaSite.start();
    client = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
    now = DateTime(2026, 12, 24, 21);
  });
  tearDown(() async {
    client.close();
    await site.close();
    await db.close();
  });

  Future<OtaCheckResult> check() =>
      checkOta(db, client: client, manifestUrl: site.manifestUrl, now: () => now);

  /// 隔天再檢查一次
  Future<OtaCheckResult> checkNextDay() {
    now = now.add(const Duration(days: 1));
    return check();
  }

  Future<(String, String)> installed() async {
    final meta = (await db.catalogDao.currentMeta())!;
    return (meta.source, meta.dataVersion);
  }

  final bundled = (CatalogSource.bundled, sample.dataVersion);

  Future<String?> coversUrl() async =>
      '${(await db.userDao.savedOtaCovers())?.covers?.baseUrl}';

  Matcher failed([OtaErrorKind? kind]) => isA<OtaCheckResult>()
      .having((r) => r.status, 'status', OtaCheckStatus.failed)
      .having(
        (r) => switch (r.error) {
          OtaException(:final kind) => kind,
          _ => null,
        },
        'kind',
        kind,
      );

  group('換不換歌曲資料', () {
    test('有新版：下載換上，source 是 ota；沒新版：只抓版本檔', () async {
      expect((await check()).status, OtaCheckStatus.imported);
      expect(await installed(), (CatalogSource.ota, 'new'));
      expect((await db.catalogDao.currentMeta())!.sourceDate, '2026-12-19');
      expect(site.hits, [FakeOtaSite.manifestPath, FakeOtaSite.catalogPath]);

      site.hits.clear();
      expect((await checkNextDay()).status, OtaCheckStatus.upToDate);
      expect(site.hits, [FakeOtaSite.manifestPath]);
    });

    test('同日修正版、Roll back 到較舊日期都會換', () async {
      await check();
      for (final (version, date) in [
        ('fixed', '2026-12-19'),
        ('older', '2026-12-01'),
      ]) {
        site.publish(
          publishedCatalogJson(dataVersion: version, sourceDate: date),
        );
        expect((await checkNextDay()).status, OtaCheckStatus.imported);
        expect(await installed(), (CatalogSource.ota, version));
      }
    });

    test('內建較新：不下載，封面設定照樣存', () async {
      site.publish(publishedCatalogJson(sourceDate: '2026-12-10'));
      expect((await check()).status, OtaCheckStatus.upToDate);
      expect(site.hits, [FakeOtaSite.manifestPath]);
      expect(await installed(), bundled);
      expect(await coversUrl(), '${site.base}/covers/');
    });

    test('資料庫沒有歌曲資料（內建匯入失敗）：用線上的補上', () async {
      final empty = openTestDatabase();
      addTearDown(empty.close);
      final r = await checkOta(
        empty,
        client: client,
        manifestUrl: site.manifestUrl,
      );
      expect(r.status, OtaCheckStatus.imported);
      expect((await empty.catalogDao.currentMeta())!.dataVersion, 'new');
    });
  });

  group('covers', () {
    test('dataVersion 相同但 covers 改變、變 null：照樣存', () async {
      expect(await db.userDao.savedOtaCovers(), isNull); // 還沒收過
      await check();
      expect(await coversUrl(), '${site.base}/covers/');

      site.manifest['covers'] = {'baseUrl': 'https://moved.example/c'};
      expect((await checkNextDay()).status, OtaCheckStatus.upToDate);
      expect(await coversUrl(), 'https://moved.example/c/');

      site.manifest['covers'] = null;
      expect((await checkNextDay()).status, OtaCheckStatus.upToDate);
      expect(await db.userDao.savedOtaCovers(), (covers: null));
    });

    test('版本檔抓不到或不合格：上次的封面設定不變，不會變成停用', () async {
      await check();
      final saved = await coversUrl();
      expect(saved, '${site.base}/covers/');
      site.failWith(FakeOtaSite.manifestPath, 404);
      expect(await checkNextDay(), failed(OtaErrorKind.http));
      expect(await coversUrl(), saved);
      site.overrides.clear();
      site.manifest.remove('covers');
      expect(await checkNextDay(), failed(OtaErrorKind.invalidContent));
      expect(await coversUrl(), saved);
    });

    test('歌曲資料下載失敗：封面設定已經存好', () async {
      site.failWith(FakeOtaSite.catalogPath, 404);
      site.manifest['covers'] = null;
      expect(await check(), failed(OtaErrorKind.http));
      expect(await db.userDao.savedOtaCovers(), (covers: null));
    });
  });

  group('失敗：不丟例外，歌曲資料不變', () {
    for (final (name, breakIt, kind) in <(
      String,
      void Function(FakeOtaSite),
      OtaErrorKind?,
    )>[
      (
        '壞 sha256',
        (s) => s.entry['sha256'] = '0' * 64,
        OtaErrorKind.hashMismatch,
      ),
      (
        '歌曲數不符',
        (s) => s.entry['songCount'] = 17,
        OtaErrorKind.invalidContent,
      ),
      (
        '譜面數不符',
        (s) => s.entry['chartCount'] = 1,
        OtaErrorKind.invalidContent,
      ),
      (
        '空目錄（版本檔也寫 0）',
        (s) => s.publish(publishedCatalogJson(edit: (songs) => songs.clear())),
        OtaErrorKind.invalidContent,
      ),
      (
        '空目錄（版本檔寫的數量不是 0）',
        (s) => s
          ..publish(publishedCatalogJson(edit: (songs) => songs.clear()))
          ..entry['songCount'] = 16
          ..entry['chartCount'] = 70,
        OtaErrorKind.invalidContent,
      ),
      (
        '歌曲格式版本不支援',
        (s) => s.publish(publishedCatalogJson()..['formatVersion'] = 2),
        OtaErrorKind.unsupportedVersion,
      ),
      (
        '版本檔的版本不支援',
        (s) => s.manifest['manifestVersion'] = 2,
        OtaErrorKind.unsupportedVersion,
      ),
      for (final status in [403, 404, 429, 500, 503, 509]) ...[
        (
          '版本檔 $status',
          (s) => s.failWith(FakeOtaSite.manifestPath, status),
          OtaErrorKind.http,
        ),
        (
          '歌曲資料 $status',
          (s) => s.failWith(FakeOtaSite.catalogPath, status),
          OtaErrorKind.http,
        ),
      ],
      (
        '抓版本檔時斷線',
        (s) => s.disconnect(FakeOtaSite.manifestPath),
        OtaErrorKind.network,
      ),
      (
        '抓歌曲資料時斷線',
        (s) => s.disconnect(FakeOtaSite.catalogPath),
        OtaErrorKind.network,
      ),
      for (final path in [FakeOtaSite.manifestPath, FakeOtaSite.catalogPath])
        (
          '$path 轉到非 https',
          (s) => s.overrides[path] = (r) =>
              r.response.redirect(Uri.parse('http://evil.example/x')),
          OtaErrorKind.badUrl,
        ),
    ]) {
      test(name, () async {
        breakIt(site);
        expect(await check(), failed(kind));
        expect(await installed(), bundled);
        final charts = await db.catalogDao.chartsForRegion(NetRegion.jp);
        expect(charts, hasLength(sample.charts.where((c) => c.inJp).length));
        // 不重試
        expect(site.hits.toSet(), hasLength(site.hits.length));
      });
    }

    test('數量大減', () async {
      site.publish(
        publishedCatalogJson(edit: (songs) => songs.removeRange(0, 2)),
      );
      final r = await check();
      expect(r.status, OtaCheckStatus.failed);
      expect(r.error, isA<CatalogRejectedException>());
      expect(await installed(), bundled);
    });

    test('格式版本不支援時不下載', () async {
      site.publish(publishedCatalogJson()..['formatVersion'] = 2);
      await check();
      expect(site.hits, [FakeOtaSite.manifestPath]);
    });

    test('資料庫壞掉也不丟例外，log 只印型別', () async {
      final logs = <String?>[];
      final original = debugPrint;
      debugPrint = (m, {wrapWidth}) => logs.add(m);
      addTearDown(() => debugPrint = original);
      final broken = openTestDatabase();
      addTearDown(broken.close);
      await broken.customStatement('DROP TABLE app_settings');
      final r = await checkOta(
        broken,
        client: client,
        manifestUrl: site.manifestUrl,
      );
      expect(r.status, OtaCheckStatus.failed);
      expect(site.hits, isEmpty);
      expect(logs, ['[ota] check failed: SqliteException']);
    });
  });

  group('24 小時最多一次', () {
    test('滿 24 小時才再檢查', () async {
      await check();
      site.hits.clear();
      now = now.add(const Duration(hours: 23, minutes: 59));
      expect((await check()).status, OtaCheckStatus.notDue);
      expect(site.hits, isEmpty);
      now = now.add(const Duration(minutes: 1));
      expect((await check()).status, OtaCheckStatus.upToDate);
    });

    test('失敗也算檢查過，隔天再試', () async {
      site.failWith(FakeOtaSite.manifestPath, 503);
      expect(await check(), failed(OtaErrorKind.http));
      site.overrides.clear();
      expect((await check()).status, OtaCheckStatus.notDue);
      expect(site.hits, hasLength(1));
      expect((await checkNextDay()).status, OtaCheckStatus.imported);
    });

    test('時鐘被往回調：照樣檢查，之後從新的時間算', () async {
      now = DateTime(2030);
      await check();
      now = DateTime(2026, 12, 24);
      expect((await check()).status, OtaCheckStatus.upToDate);
      now = now.add(const Duration(hours: 1));
      expect((await check()).status, OtaCheckStatus.notDue);
    });

    test('存的時間讀不懂：當作沒檢查過', () async {
      await db
          .into(db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: SettingKey.otaCheckedAt,
              value: '???',
            ),
          );
      expect((await check()).status, OtaCheckStatus.imported);
    });

    test('同時呼叫兩次：只有一次連線', () async {
      final results = await Future.wait([check(), check()]);
      expect(results.map((r) => r.status), [
        OtaCheckStatus.imported,
        OtaCheckStatus.notDue,
      ]);
      expect(site.hits, [FakeOtaSite.manifestPath, FakeOtaSite.catalogPath]);
    });
  });

  test('換歌曲資料時一直在同步：兩邊都成功，成績不重複，Rating 和當時的資料一致', () async {
    // 新版：Saika MASTER 國際版定數 12.7 → 13.5，Fraq 換了 id
    site.publish(
      publishedCatalogJson(
        edit: (songs) {
          final saika = songs.firstWhere((s) => s['id'] == 'Saika');
          for (final c in (saika['charts']! as List).cast<Map>()) {
            if (c['type'] == 'dx' && c['difficulty'] == 'master') {
              (c['intl'] as List)[1] = 13.5;
            }
          }
          songs.firstWhere((s) => s['id'] == 'Fraq')['id'] = 'Fraq#2';
        },
      ),
    );
    var syncs = 0;
    Future<void> sync() async {
      final r = await writeSyncedRecords(
        db,
        region: NetRegion.intl,
        pages: netPages([
          netRecord('Saika', achievement: 1005000),
          netRecord('Fraq', achievement: 0),
        ]),
        syncedAt: now.add(Duration(minutes: ++syncs)),
      );
      expect(r.unmatched, isEmpty);
    }

    var done = false;
    final update = check().whenComplete(() => done = true);
    while (!done) {
      await Future.wait([sync(), sync()]);
      await Future<void>.delayed(Duration.zero);
    }
    expect((await update).status, OtaCheckStatus.imported);
    await sync();

    final rows = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
    expect({for (final r in rows) r.record.songId}, {'Saika', 'Fraq#2'});
    expect(rows, hasLength(2));
    final snapshots = await db.recordsDao.allSnapshots(NetRegion.intl);
    expect(snapshots, hasLength(syncs));
    final expected = {
      sample.dataVersion: chartRating(12.7, 100.5),
      'new': chartRating(13.5, 100.5),
    };
    expect({for (final s in snapshots) s.catalogDataVersion}, expected.keys);
    for (final s in snapshots) {
      expect(s.total, expected[s.catalogDataVersion]);
    }
  });

  test('匯入時資料庫出錯：log 不印內容，整個復原', () async {
    // 對不到的成績在換資料時會重新對應；這時讓更新失敗
    await writeSyncedRecords(
      db,
      region: NetRegion.intl,
      pages: netPages([netRecord('秘密の曲', achievement: 990000)]),
      syncedAt: now,
    );
    await db.customStatement(
      'CREATE TRIGGER fail BEFORE UPDATE ON best_records '
      "BEGIN SELECT RAISE(ABORT, 'boom'); END",
    );
    site.publish(
      publishedCatalogJson(
        edit: (songs) =>
            songs.firstWhere((s) => s['id'] == 'Saika')
              ..['id'] = '秘密の曲'
              ..['title'] = '秘密の曲',
      ),
    );
    final logs = <String?>[];
    final original = debugPrint;
    debugPrint = (m, {wrapWidth}) => logs.add(m);
    addTearDown(() => debugPrint = original);

    expect((await check()).status, OtaCheckStatus.failed);
    expect(logs, isNotEmpty);
    expect(logs.join(), isNot(contains('秘密の曲')));
    expect(await installed(), bundled);
    expect(
      (await (db.select(db.songs)..where((s) => s.id.equals('Saika'))).get())
          .single
          .removed,
      isFalse,
    );
  });
}
