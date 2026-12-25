// 封面設定與背景下載：預設只用 Wi-Fi、只抓打過的歌、同步時讓路、離開 app 就停。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/providers/cover_provider.dart';
import 'package:mai_app/providers/net_job_provider.dart';
import 'package:mai_app/providers/network_provider.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';

class _Store extends FakeCoverStore {
  final requested = <String>[];
  int resumed = 0;
  bool isPaused = false;

  @override
  bool get paused => isPaused;

  @override
  void resume() => resumed++;

  @override
  CoverRequest request(String imageName) {
    requested.add(imageName);
    return CoverRequest(Future<File?>.value());
  }
}

BestRecordInput _best(String songId, {String difficulty = 'master'}) =>
    BestRecordInput(
      songId: songId,
      type: 'std',
      difficulty: difficulty,
      achievement: 1000000,
      rawTitle: songId,
    );

void main() {
  late AppDatabase db;
  late _Store store;
  late NetworkKind network;
  setUp(() {
    db = openTestDatabase();
    store = _Store();
    network = NetworkKind.wifi;
  });
  tearDown(() => db.close());

  final songs = loadCatalogSampleJson()['songs']! as List;
  String id(int i) => (songs[i] as Map)['id'] as String;
  String image(int i) => (songs[i] as Map)['imageName'] as String;

  ProviderContainer open() => ProviderContainer(
    overrides: testAppOverrides(db: db, covers: store, network: () => network),
  );

  /// 匯入歌曲、寫入兩區的成績，再開始背景下載。
  Future<ProviderContainer> start(WidgetTester tester) async {
    await fixtureImporter()(db);
    await db.recordsDao.upsertBestRecords([
      _best(id(0)),
      _best(id(0), difficulty: 'expert'),
    ], region: NetRegion.intl);
    await db.recordsDao.upsertBestRecords([_best(id(1))], region: NetRegion.jp);
    final c = open();
    c.listen(coverPrefetchProvider, (_, _) {});
    return c;
  }

  Future<void> run(WidgetTester tester, Duration time) async {
    for (var t = Duration.zero; t < time; t += const Duration(seconds: 1)) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  test('預設不用行動數據；設定會記住', () async {
    var c = open();
    addTearDown(c.dispose);
    Future<bool> allowed() => c.read(coverDownloadAllowedProvider)();
    expect(await allowed(), isTrue);
    network = NetworkKind.mobile;
    expect(await allowed(), isFalse);
    await c.read(mobileCoversProvider.notifier).select(true);
    expect(await allowed(), isTrue);
    network = NetworkKind.none;
    expect(await allowed(), isFalse);
    c = open();
    addTearDown(c.dispose);
    expect(await c.read(mobileCoversProvider.future), isTrue);
  });

  testWidgets('Wi-Fi：兩區打過的歌各抓一次', (tester) async {
    final c = await start(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(store.requested, isEmpty);
    await run(tester, const Duration(seconds: 60));
    expect(store.requested, unorderedEquals([image(0), image(1)]));
    c.dispose();
  });

  testWidgets('行動數據不抓；打開設定就馬上開始', (tester) async {
    network = NetworkKind.mobile;
    final c = await start(tester);
    await run(tester, const Duration(seconds: 40));
    expect(store.requested, isEmpty);
    expect(store.resumed, 0);
    await c.read(mobileCoversProvider.notifier).select(true);
    await run(tester, const Duration(seconds: 3));
    expect(store.requested, isNotEmpty);
    expect(store.resumed, greaterThan(0));
    c.dispose();
  });

  testWidgets('同步中、連續失敗、離開 app 時不抓，之後接著抓', (tester) async {
    final c = await start(tester);
    final jobs = c.read(netJobProvider.notifier);
    final job = jobs.begin(NetRegion.intl, NetJobKind.sync)!;
    await run(tester, const Duration(seconds: 25));
    expect(store.requested, isEmpty);
    jobs.end(job);
    store.isPaused = true;
    await run(tester, const Duration(seconds: 25));
    expect(store.requested, isEmpty);
    store.isPaused = false;

    void go(AppLifecycleState s) =>
        tester.binding.handleAppLifecycleStateChanged(s);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.hidden);
    await run(tester, const Duration(seconds: 40));
    expect(store.requested, isEmpty);
    go(AppLifecycleState.inactive);
    go(AppLifecycleState.resumed);
    await run(tester, const Duration(seconds: 5));
    expect(store.requested, hasLength(2));
    c.dispose();
  });
}
