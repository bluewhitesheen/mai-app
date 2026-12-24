// 啟動時的 OTA 檢查：沒設定就什麼都不做、等內建匯入、換上後畫面用的 provider 重讀。
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/ota/cover_store.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';
import 'package:mai_app/data/ota/ota_updater.dart';
import 'package:mai_app/data/sync/sync_writer.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/database_provider.dart';
import 'package:mai_app/providers/ota_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';
import '../support/net_pages.dart';
import '../support/ota_support.dart';

void main() {
  late AppDatabase db;
  late FakeOtaSite site;
  late Directory root;
  setUp(() async {
    root = Directory.systemTemp.createTempSync('mai_ota_provider_test');
    db = openTestDatabase();
    site = await FakeOtaSite.start();
  });
  tearDown(() async {
    await site.close();
    await db.close();
    root.deleteSync(recursive: true);
  });

  ProviderContainer container({String? url, CatalogImporter? importer}) {
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(db: db, importer: importer),
        otaManifestUrlProvider.overrideWithValue(url ?? '${site.manifestUrl}'),
        otaClientProvider.overrideWith((ref) {
          final client = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
          ref.onDispose(client.close);
          return client;
        }),
        coverStoreProvider.overrideWith(
          (ref) => CoverStore(
            client: ref.watch(otaClientProvider),
            openDirectory: () async => Directory('${root.path}/covers'),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('沒設定網址（預設）：不建 client、不碰資料庫', () async {
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) => fail('碰了資料庫')),
        otaClientProvider.overrideWith((ref) => fail('建了 client')),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(otaManifestUrlProvider), isEmpty);
    expect(await c.read(otaCheckProvider.future), isNull);
    expect(await c.read(otaCoversProvider.future), isNull);
  });

  test('網址不能用：失敗，不丟例外、不影響資料', () async {
    for (final (i, bad) in ['http://p.example/x', 'abc', '::'].indexed) {
      final c = container(url: bad);
      final r = await c.read(otaCheckProvider.future);
      // 第一個用掉今天的檢查；'::' 連解析都不行
      expect(
        r?.status,
        [OtaCheckStatus.failed, OtaCheckStatus.notDue, null][i],
        reason: bad,
      );
      expect(
        await c.read(regionChartsProvider(NetRegion.intl).future),
        isNotEmpty,
      );
    }
  });

  test('正式的 client：只收 https，拆掉時關閉', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final client = c.read(otaClientProvider);
    await expectLater(
      client.getBytes(site.manifestUrl, maxBytes: 100),
      throwsOta(OtaErrorKind.badUrl),
    );
    expect(site.hits, isEmpty);
    c.dispose();
    // 已經關閉，不會真的連線
    await expectLater(
      client.getBytes(Uri.parse('https://127.0.0.1:1/'), maxBytes: 100),
      throwsA(
        isA<OtaException>().having(
          (e) => e.message,
          'message',
          contains('已關閉'),
        ),
      ),
    );
  });

  group('封面設定', () {
    final name = '${'0' * 64}.png';
    late File file;
    setUp(() {
      file = File('${root.path}/covers/$name')..createSync(recursive: true);
    });

    /// 等封面檔的刪除做完
    Future<void> deleted() async {
      for (var i = 0; i < 200 && file.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(file.existsSync(), isFalse);
    }

    test('還沒收過版本檔：不連線，也不刪', () async {
      final c = container();
      expect(await c.read(otaCoversProvider.future), isNull);
      expect(await c.read(coverStoreProvider).fileOf(name), isNull);
      expect(file.existsSync(), isTrue);
      expect(site.hits, isEmpty);
    });

    test('啟動時套用上次存的；停用的話再刪一次', () async {
      await db.userDao.saveOtaCovers(
        OtaCovers(baseUrl: Uri.parse('https://p.example/covers/')),
      );
      final enabled = container();
      expect(
        '${(await enabled.read(otaCoversProvider.future))?.baseUrl}',
        'https://p.example/covers/',
      );
      expect(await enabled.read(coverStoreProvider).fileOf(name), isNotNull);

      await db.userDao.saveOtaCovers(null);
      expect(await container().read(otaCoversProvider.future), isNull);
      await deleted();
    });

    test('收到新的版本檔立刻生效，不等歌曲資料下載', () async {
      final arrived = Completer<void>();
      final gate = Completer<void>();
      site.overrides[FakeOtaSite.catalogPath] = (r) async {
        arrived.complete();
        await gate.future;
        r.response.statusCode = 503;
        return r.response.close();
      };
      final c = container();
      final result = c.read(otaCheckProvider.future);
      await arrived.future;
      expect(
        '${c.read(otaCoversProvider).value?.baseUrl}',
        '${site.base}/covers/',
      );
      expect(await c.read(coverStoreProvider).fileOf(name), isNotNull);
      gate.complete();
      expect((await result)!.status, OtaCheckStatus.failed);
      expect(c.read(otaCoversProvider).value, isNotNull);
    });

    test('版本檔的 covers 變成 null：刪掉已下載的', () async {
      await db.userDao.saveOtaCovers(
        OtaCovers(baseUrl: Uri.parse('https://p.example/covers/')),
      );
      site.manifest['covers'] = null;
      final c = container();
      expect(await c.read(otaCoversProvider.future), isNotNull);
      await c.read(otaCheckProvider.future);
      expect(c.read(otaCoversProvider).value, isNull);
      await deleted();
    });
  });

  test('等內建匯入完才檢查', () async {
    final gate = Completer<void>();
    final c = container(
      importer: (db) async {
        await gate.future;
        return fixtureImporter()(db);
      },
    );
    final result = c.read(otaCheckProvider.future);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(site.hits, isEmpty);
    expect(await db.select(db.appSettings).get(), isEmpty);
    gate.complete();
    expect((await result)!.status, OtaCheckStatus.imported);
  });

  test('換上新資料：歌曲、日期、成績都重讀；重讀時舊資料還在畫面上', () async {
    await fixtureImporter()(db);
    await writeSyncedRecords(
      db,
      region: NetRegion.intl,
      pages: netPages([netRecord('Saika', achievement: 1005000)]),
      syncedAt: DateTime(2026, 12, 24),
    );
    site.publish(
      publishedCatalogJson(
        edit: (songs) =>
            songs.firstWhere((s) => s['id'] == 'Saika')['title'] = 'saika',
      ),
    );
    // 歌曲資料先卡住，讓畫面用的 provider 先讀到舊的
    final gate = Completer<void>();
    site.overrides[FakeOtaSite.catalogPath] = (r) async {
      await gate.future;
      site.overrides.clear();
      return r.response.redirect(Uri.parse('${site.base}${r.uri.path}'));
    };

    final c = container();
    final lostValue = <Object>[];
    for (final p in <ProviderListenable<AsyncValue<Object?>>>[
      regionChartsProvider(NetRegion.intl),
      catalogMetaProvider,
      userDataProvider,
    ]) {
      c.listen(p, (previous, next) {
        if (previous?.value != null && next.value == null) lostValue.add(p);
      });
    }
    final result = c.read(otaCheckProvider.future);

    String titleIn(UserData d) => d.bestRecords.single.chart.title;
    final sample = loadCatalogSample();
    expect(
      (await c.read(catalogMetaProvider.future))!.dataVersion,
      sample.dataVersion,
    );
    expect(titleIn(await readUserData(c)), 'Saika');

    gate.complete();
    expect((await result)!.status, OtaCheckStatus.imported);
    final meta = (await c.read(catalogMetaProvider.future))!;
    expect((meta.dataVersion, meta.sourceDate), ('new', '2026-12-19'));
    final charts = await c.read(regionChartsProvider(NetRegion.intl).future);
    expect(charts.where((x) => x.title == 'saika'), isNotEmpty);
    expect(charts.where((x) => x.title == 'Saika'), isEmpty);
    final user = await readUserData(c);
    expect(titleIn(user), 'saika');
    expect(user.charts, same(charts));
    expect(lostValue, isEmpty);
  });

  test('重複讀只檢查一次；重開 app（新的 container）24 小時內不再連線', () async {
    final c = container();
    await Future.wait([
      c.read(otaCheckProvider.future),
      c.read(otaCheckProvider.future),
    ]);
    expect(site.hits, hasLength(2));
    final again = await container().read(otaCheckProvider.future);
    expect(again!.status, OtaCheckStatus.notDue);
    expect(site.hits, hasLength(2));
  });

  test('下載到一半 app 結束：中斷下載，沒有未處理的例外', () async {
    final arrived = Completer<void>();
    final gate = Completer<void>();
    site.overrides[FakeOtaSite.catalogPath] = (r) async {
      arrived.complete();
      await gate.future;
      return r.response.close();
    };
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (m, {wrapWidth}) => logs.add('$m');
    addTearDown(() => debugPrint = original);
    bool stopped() => logs.any(
      (m) => m.contains('import ota failed') && m.contains('network'),
    );

    final c = container();
    c.listen(otaCheckProvider, (_, _) {});
    await arrived.future;
    expect(stopped(), isFalse);
    c.dispose();
    // 伺服器還沒回應；要靠 dispose 時的 close 才會停
    for (var i = 0; i < 100 && !stopped(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(stopped(), isTrue, reason: '$logs');
    gate.complete();
    expect(
      (await db.catalogDao.currentMeta())!.dataVersion,
      loadCatalogSample().dataVersion,
    );
  });
}
