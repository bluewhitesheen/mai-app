// 同步 → 資料庫 → userDataProvider，以及重開 app 後（同一個資料庫檔、
// 新的 ProviderContainer）還在的資料。
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_records_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';
import '../support/net_pages.dart';

class _Fetcher implements NetPlayerFetcher, NetRecordsFetcher {
  NetPlayer player = const NetPlayer(name: 'テスト', rating: 300);
  Future<NetRecordsResult> Function() records = () async =>
      const NetRecordsResult(pages: []);

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) async => player;

  @override
  Future<NetRecordsResult> fetchRecords(
    NetSession session, {
    void Function(int index, NetRecordPageSpec spec)? onPageStart,
    void Function(NetRecordPageResult page)? onPageDone,
    bool Function()? isCancelled,
  }) => records();
}

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'n', value: 'v')],
  loggedInAt: DateTime(2026, 12, 24),
);

void main() {
  late AppDatabase db;
  late _Fetcher fetcher;
  setUp(() {
    db = openTestDatabase();
    fetcher = _Fetcher();
  });
  tearDown(() => db.close());

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(db: db),
        netPlayerFetcherProvider.overrideWithValue(fetcher),
        netRecordsFetcherProvider.overrideWithValue(fetcher),
      ],
    );
    addTearDown(c.dispose);
    // 跟畫面一樣一直聽著
    c.listen(userDataProvider, (_, _) {});
    c.listen(netRecordsProvider, (_, _) {});
    c.listen(netPlayerProvider, (_, _) {});
    return c;
  }

  void login(ProviderContainer c, NetRegion region) =>
      c.read(netSessionProvider.notifier).loggedIn(_session(region));

  void serve(int achievement) => fetcher.records = () async => NetRecordsResult(
    pages: netPages([netRecord('Saika', achievement: achievement)]),
  );

  Future<void> syncRecords(ProviderContainer c) =>
      c.read(netRecordsProvider.notifier).fetch();

  test('同步成功：寫進資料庫，userDataProvider 跟著更新', () async {
    final c = container();
    login(c, NetRegion.intl);
    expect((await c.read(userDataProvider.future)).hasRecords, isFalse);

    await c.read(netPlayerProvider.notifier).fetch();
    serve(1000000);
    await syncRecords(c);
    final state = c.read(netRecordsProvider)!;
    expect(state.running, isFalse);
    expect(state.saved!.savedCount, 1);

    final d = await c.read(userDataProvider.future);
    expect(d.bestRecords.single.achievement, 100);
    expect(d.player!.name, 'テスト');
    expect(d.ratingSnapshots.single.officialRating, 300);
    expect(d.lastSync, isNotNull);

    // 再同步一次：不重複，更新成新的成績
    serve(1005000);
    await syncRecords(c);
    final again = await c.read(userDataProvider.future);
    expect(again.bestRecords.single.achievement, 100.5);
  });

  test('中途失敗：不寫，舊資料留著，state 有錯誤', () async {
    final c = container();
    login(c, NetRegion.intl);
    serve(1000000);
    await syncRecords(c);

    for (final kind in [
      NetFetchErrorKind.parse,
      NetFetchErrorKind.sessionExpired,
    ]) {
      fetcher.records = () async => NetRecordsResult(
        pages: netPages([netRecord('Saika', achievement: 1005000)])
            .take(4)
            .toList(),
        error: NetFetchException(kind),
      );
      await syncRecords(c);
      final state = c.read(netRecordsProvider)!;
      expect(state.error!.kind, kind);
      expect(state.saved, isNull);
      final d = await c.read(userDataProvider.future);
      expect(d.bestRecords.single.achievement, 100);
      expect(d.ratingSnapshots, hasLength(1));
    }
  });

  test('抓到一半換帳號：抓完的結果不寫進任何一區', () async {
    final c = container();
    login(c, NetRegion.intl);
    final gate = Completer<NetRecordsResult>();
    fetcher.records = () => gate.future;
    final running = syncRecords(c);
    login(c, NetRegion.jp);
    gate.complete(
      NetRecordsResult(
        pages: netPages([netRecord('Saika', achievement: 1000000)]),
      ),
    );
    await running;
    for (final region in NetRegion.values) {
      expect(await db.recordsDao.hasBestRecords(region), isFalse);
      expect(await db.recordsDao.allSnapshots(region), isEmpty);
    }
  });

  test('兩區互不影響：換伺服器就換資料', () async {
    final c = container();
    login(c, NetRegion.intl);
    serve(1000000);
    await syncRecords(c);
    login(c, NetRegion.jp);
    expect((await c.read(userDataProvider.future)).hasRecords, isFalse);
    serve(970000);
    await syncRecords(c);

    var d = await c.read(userDataProvider.future);
    expect((d.region, d.bestRecords.single.achievement), (NetRegion.jp, 97));
    login(c, NetRegion.intl);
    d = await c.read(userDataProvider.future);
    expect((d.region, d.bestRecords.single.achievement), (NetRegion.intl, 100));
  });

  test('重開 app：伺服器、玩家資料、成績都還在', () async {
    final dir = Directory.systemTemp.createTempSync('mai_app_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    AppDatabase open() =>
        AppDatabase(NativeDatabase(File('${dir.path}/app.sqlite')));

    await db.close();
    db = open();
    final first = container();
    await first.read(netRegionProvider.notifier).select(NetRegion.jp);
    login(first, NetRegion.jp);
    await first.read(netPlayerProvider.notifier).fetch();
    serve(1000000);
    await syncRecords(first);
    await first.read(userDataProvider.future);
    first.dispose();
    await db.close();

    db = open();
    final second = container();
    final d = await second.read(userDataProvider.future);
    expect(second.read(netSessionProvider), isNull);
    expect(second.read(netRegionProvider), NetRegion.jp);
    expect(d.region, NetRegion.jp);
    expect(d.player!.name, 'テスト');
    expect(d.player!.officialRating, 300);
    expect(d.bestRecords.single.achievement, 100);
    // 先關檔，Windows 才刪得掉資料夾
    second.dispose();
    await db.close();
  });

  test('存下來的伺服器還沒讀完，使用者就先選了：以使用者選的為準', () async {
    await db.userDao.saveNetRegion(NetRegion.jp);
    final c = container();
    final notifier = c.read(netRegionProvider.notifier);
    // 還在讀
    expect(c.read(netRegionProvider), NetRegion.intl);
    final saving = notifier.select(NetRegion.intl);
    await notifier.restored;
    await saving;
    expect(c.read(netRegionProvider), NetRegion.intl);
    expect(await db.userDao.savedNetRegion(), NetRegion.intl);
    expect((await c.read(userDataProvider.future)).region, NetRegion.intl);
  });
}
