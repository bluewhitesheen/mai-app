// 同步 → 資料庫 → userDataProvider，以及重開 app 後（同一個資料庫檔、
// 新的 ProviderContainer）還在的資料。
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/providers/net_job_provider.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_records_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/player_images_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';
import '../support/fake_playlog_fetcher.dart';
import '../support/image_fixture.dart';
import '../support/net_pages.dart';

class _Fetcher implements NetPlayerFetcher, NetRecordsFetcher {
  @override
  Future<String> fetchFrameImage(NetSession session) async =>
      throw const NetFetchException(NetFetchErrorKind.parse);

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
  late FakePlaylogFetcher playlog;
  setUp(() {
    playlog = FakePlaylogFetcher();
    db = openTestDatabase();
    fetcher = _Fetcher();
  });
  tearDown(() => db.close());

  ProviderContainer container({PlayerImageStore? images}) {
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(db: db, images: images),
        netPlayerFetcherProvider.overrideWithValue(fetcher),
        netRecordsFetcherProvider.overrideWithValue(fetcher),
        netPlaylogFetcherProvider.overrideWithValue(playlog),
      ],
    );
    addTearDown(c.dispose);
    // 跟畫面一樣一直聽著
    c.listen(userDataProvider, (_, _) {});
    for (final region in NetRegion.values) {
      c.listen(netRecordsProvider(region), (_, _) {});
      c.listen(netPlayerProvider(region), (_, _) {});
    }
    return c;
  }

  void login(ProviderContainer c, NetRegion region) =>
      c.read(netSessionProvider(region).notifier).loggedIn(_session(region));

  void serve(int achievement) => fetcher.records = () async => NetRecordsResult(
    pages: netPages([netRecord('Saika', achievement: achievement)]),
  );

  Future<void> syncRecords(
    ProviderContainer c, [
    NetRegion region = NetRegion.intl,
  ]) => c.read(netRecordsProvider(region).notifier).fetch();

  test('玩家資料存好後更新圖片，畫面重讀', () async {
    final store = FakePlayerImageStore();
    final c = container(images: store);
    const region = NetRegion.intl;
    c.listen(playerImagesProvider(region), (_, _) {});
    expect((await c.read(playerImagesProvider(region).future)).icon, isNull);
    login(c, region);
    store.images = PlayerImages(icon: samplePng());
    await c.read(netPlayerProvider(region).notifier).fetch();
    expect(store.updated.single, (region, fetcher.player));
    expect((await c.read(playerImagesProvider(region).future)).icon, isNotNull);
  });

  test('同步成功：寫進資料庫，userDataProvider 跟著更新', () async {
    final c = container();
    login(c, NetRegion.intl);
    expect((await readUserData(c)).hasRecords, isFalse);

    await c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
    serve(1000000);
    await syncRecords(c);
    final state = c.read(netRecordsProvider(NetRegion.intl))!;
    expect(state.running, isFalse);
    expect(state.saved!.savedCount, 1);

    final d = await readUserData(c);
    expect(d.bestRecords.single.achievement, 100);
    expect(d.player!.name, 'テスト');
    expect(d.ratingSnapshots.single.officialRating, 300);
    expect(d.lastSync, isNotNull);

    // 再同步一次：不重複，更新成新的成績
    serve(1005000);
    await syncRecords(c);
    final again = await readUserData(c);
    expect(again.bestRecords.single.achievement, 100.5);
  });

  group('遊玩紀錄', () {
    final played = DateTime.utc(2026, 12, 20, 12);
    final plays = [
      netPlay('Saika', track: 2, isNewBest: true, playedAt: played),
      netPlay(
        '[宴]テスト',
        type: 'utage',
        difficulty: 'utage',
        playedAt: played.subtract(const Duration(minutes: 5)),
      ),
    ];

    test('寫進資料庫、畫面的資料跟著更新；重複同步不增加；宴也算一次遊玩', () async {
      final c = container();
      login(c, NetRegion.intl);
      serve(1000000);
      playlog.respond = () async {
        // 比成績先抓，而且算在執行中（別的按鈕不能按）
        final s = c.read(netRecordsProvider(NetRegion.intl))!;
        expect((s.running, s.saved), (true, null));
        return plays;
      };
      for (final inserted in [2, 0]) {
        await syncRecords(c);
        final s = c.read(netRecordsProvider(NetRegion.intl))!;
        expect(s.running, isFalse);
        expect(s.plays!.saved!.inserted, inserted);
      }
      final d = await readUserData(c);
      expect(d.plays, hasLength(2));
      final saika = d.plays.firstWhere((p) => p.title == 'Saika');
      expect(saika.isNewBest, isTrue);
      expect(saika.playedAt.isAtSameMomentAs(played), isTrue);
      expect(saika.playedAt.isUtc, isFalse);
      expect(
        d.plays.firstWhere((p) => p.title == '[宴]テスト').chart?.isUtage,
        isTrue,
      );
    });

    test('遊玩紀錄失敗：成績還在，錯誤分開記', () async {
      final c = container();
      login(c, NetRegion.intl);
      serve(1000000);
      for (final (error, kind) in <(Object, NetFetchErrorKind)>[
        (
          const NetFetchException(NetFetchErrorKind.parse),
          NetFetchErrorKind.parse,
        ),
        (StateError('x'), NetFetchErrorKind.unexpected),
      ]) {
        playlog.respond = () => Future.error(error);
        await syncRecords(c);
        final s = c.read(netRecordsProvider(NetRegion.intl))!;
        expect((s.running, s.error, s.saveError), (false, null, null));
        expect(s.saved!.savedCount, 1);
        expect(s.plays!.error!.kind, kind);
      }
      final d = await readUserData(c);
      expect(d.bestRecords, hasLength(1));
      expect(d.plays, isEmpty);
    });

    test('成績沒抓完就不存遊玩紀錄，下次照樣抓成績', () async {
      final c = container();
      login(c, NetRegion.intl);
      fetcher.records = () async => const NetRecordsResult(
        pages: [],
        error: NetFetchException(NetFetchErrorKind.network),
      );
      playlog.respond = () async => plays;
      await syncRecords(c);
      expect(c.read(netRecordsProvider(NetRegion.intl))!.plays, isNull);
      expect(await db.recordsDao.recentPlays(NetRegion.intl), isEmpty);

      serve(1000000);
      await syncRecords(c);
      final s = c.read(netRecordsProvider(NetRegion.intl))!;
      expect((s.unchanged, s.saved?.savedCount), (false, 1));
    });

    test('跟上次一樣就不抓成績；有新的遊玩、換一區、清掉紀錄都會抓', () async {
      final c = container();
      var fetched = 0;
      fetcher.records = () async {
        fetched++;
        return NetRecordsResult(
          pages: netPages([
            netRecord('Saika', achievement: 1000000),
          ], utage: true),
        );
      };
      Future<bool> skipped([NetRegion region = NetRegion.intl]) async {
        final before = fetched;
        await syncRecords(c, region);
        final s = c.read(netRecordsProvider(region))!;
        expect((s.running, s.error), (false, null));
        expect(s.unchanged, fetched == before);
        return s.unchanged;
      }

      login(c, NetRegion.intl);
      login(c, NetRegion.jp);
      playlog.respond = () async => plays;
      expect(await skipped(), isFalse);
      expect(await skipped(), isTrue);
      expect(await skipped(NetRegion.jp), isFalse);
      playlog.respond = () async => [
        netPlay('Saika', playedAt: played.add(const Duration(hours: 1))),
        ...plays,
      ];
      expect(await skipped(), isFalse);
      expect(await skipped(), isTrue);
      await db.userDao.saveSyncedPlaylog(NetRegion.intl, null);
      expect(await skipped(), isFalse);

      // 沒有任何遊玩紀錄就沒辦法判斷，照樣抓
      playlog.respond = null;
      expect(await skipped(), isFalse);
      expect(await skipped(), isFalse);
    });

    test('宴的頁面沒抓到：下次還是抓成績', () async {
      final c = container();
      login(c, NetRegion.intl);
      playlog.respond = () async => plays;
      serve(1000000);
      for (var i = 0; i < 2; i++) {
        await syncRecords(c);
        expect(c.read(netRecordsProvider(NetRegion.intl))!.unchanged, isFalse);
      }
    });

    test('抓遊玩紀錄時重新登入：什麼都不寫進任何一區', () async {
      final c = container();
      login(c, NetRegion.intl);
      serve(1000000);
      playlog.respond = () async {
        login(c, NetRegion.intl);
        expect(playlog.isCancelled!(), isTrue);
        return plays;
      };
      await syncRecords(c);
      expect(c.read(netRecordsProvider(NetRegion.intl)), isNull);
      for (final region in NetRegion.values) {
        expect(await db.recordsDao.recentPlays(region), isEmpty);
        expect(await db.recordsDao.hasBestRecords(region), isFalse);
      }
    });
  });

  test('對不到的：log 只印類別的原始寫法和筆數', () async {
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add('$message');
    addTearDown(() => debugPrint = original);
    final c = container();
    login(c, NetRegion.intl);
    await c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
    fetcher.records = () async => NetRecordsResult(
      pages: netPages([
        netRecord('ない曲1', category: 'NEW & GENRE™', achievement: 987654),
        netRecord('ない曲2', category: 'NEW & GENRE™'),
        netRecord('ない曲3'),
      ]),
    );
    await syncRecords(c);
    expect(logs.where((l) => l.contains('unmatched category')), [
      '[sync] unmatched category: "NEW & GENRE™" x2',
      '[sync] unmatched category: "null" x1',
    ]);
    for (final secret in ['ない曲', '987654', 'テスト']) {
      expect(logs.join('\n'), isNot(contains(secret)));
    }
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
      final state = c.read(netRecordsProvider(NetRegion.intl))!;
      expect(state.error!.kind, kind);
      expect(state.saved, isNull);
      final d = await readUserData(c);
      expect(d.bestRecords.single.achievement, 100);
      expect(d.ratingSnapshots, hasLength(1));
    }
  });

  test('抓到一半重新登入：抓完的結果不寫進任何一區', () async {
    final c = container();
    login(c, NetRegion.intl);
    final gate = Completer<NetRecordsResult>();
    fetcher.records = () => gate.future;
    final running = syncRecords(c);
    login(c, NetRegion.intl);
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
    // 登入不會切換正在看的區域
    expect((await readUserData(c)).region, NetRegion.intl);
    await c.read(netRegionProvider.notifier).select(NetRegion.jp);
    expect((await readUserData(c)).hasRecords, isFalse);
    serve(970000);
    await syncRecords(c, NetRegion.jp);

    var d = await readUserData(c);
    expect((d.region, d.bestRecords.single.achievement), (NetRegion.jp, 97));
    // 切回來馬上就是國際版，不會先拿到日版的
    unawaited(c.read(netRegionProvider.notifier).select(NetRegion.intl));
    expect(c.read(userDataProvider).value!.region, NetRegion.intl);
    d = await readUserData(c);
    expect((d.region, d.bestRecords.single.achievement), (NetRegion.intl, 100));
  });

  test('同步途中切換區域、登入另一區：跑完寫進原本那一區，那一區的資料重讀', () async {
    final c = container();
    login(c, NetRegion.intl);
    // 先讀過，之後要靠 invalidate 才會更新
    expect((await readUserData(c)).hasRecords, isFalse);
    final gate = Completer<NetRecordsResult>();
    fetcher.records = () => gate.future;
    final running = syncRecords(c);
    await c.read(netRegionProvider.notifier).select(NetRegion.jp);
    login(c, NetRegion.jp);
    expect((await readUserData(c)).hasRecords, isFalse);
    // 日版這時候不能開始
    expect(c.read(netJobProvider)!.region, NetRegion.intl);
    await c.read(netPlayerProvider(NetRegion.jp).notifier).fetch();
    expect(c.read(netPlayerProvider(NetRegion.jp)), isNull);

    gate.complete(
      NetRecordsResult(
        pages: netPages([netRecord('Saika', achievement: 1000000)]),
      ),
    );
    await running;
    expect(c.read(netJobProvider), isNull);
    expect(c.read(netRecordsProvider(NetRegion.jp)), isNull);
    expect(await db.recordsDao.hasBestRecords(NetRegion.jp), isFalse);
    expect((await readUserData(c)).region, NetRegion.jp);
    await c.read(netRegionProvider.notifier).select(NetRegion.intl);
    expect((await readUserData(c)).bestRecords.single.achievement, 100);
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
    await first.read(netPlayerProvider(NetRegion.jp).notifier).fetch();
    serve(1000000);
    await syncRecords(first, NetRegion.jp);
    await readUserData(first);
    first.dispose();
    await db.close();

    db = open();
    final second = container();
    final d = await readUserData(second);
    expect(second.read(netSessionProvider(NetRegion.jp)), isNull);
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
    expect((await readUserData(c)).region, NetRegion.intl);
  });
}
