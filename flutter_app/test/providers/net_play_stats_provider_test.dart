// 抓遊玩次數接上 app：同步的最後一段、一次抓完、單首更新、停止、清除登入、兩區分開，
// 以及單曲頁讀的 playStatsProvider。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/sync/play_stats_sync.dart';
import 'package:mai_app/providers/import_provider.dart';
import 'package:mai_app/providers/net_job_provider.dart';
import 'package:mai_app/providers/net_play_stats_provider.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_records_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/net_sync_provider.dart';
import 'package:mai_app/providers/play_stats_provider.dart';
import 'package:mai_app/providers/screen_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';
import '../support/fake_music_detail.dart';
import '../support/fake_playlog_fetcher.dart';
import '../support/net_pages.dart';

class _Fetcher implements NetPlayerFetcher, NetRecordsFetcher {
  @override
  Future<String> fetchFrameImage(NetSession session) async {
    if (frameFails) {
      throw const NetFetchException(NetFetchErrorKind.parse);
    }
    return '/frame.png';
  }

  bool frameFails = false;
  int recordsCalls = 0;

  List<NetRecord> masters = const [];

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) async =>
      const NetPlayer(name: 'テスト', rating: 300);

  @override
  Future<NetRecordsResult> fetchRecords(
    NetSession session, {
    void Function(int index, NetRecordPageSpec spec)? onPageStart,
    void Function(NetRecordPageResult page)? onPageDone,
    bool Function()? isCancelled,
  }) async {
    recordsCalls++;
    return NetRecordsResult(pages: netPages(masters, utage: true));
  }
}

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'n', value: 'v')],
  loggedInAt: DateTime(2026, 12, 24),
);

void main() {
  const intl = NetRegion.intl;
  const jp = NetRegion.jp;
  late AppDatabase db;
  late FakeClock clock;
  late FakeMusicDetailSource site;
  late _Fetcher fetcher;
  late FakePlaylogFetcher playlog;
  late List<bool> screen;
  late ProviderContainer c;
  late FakePlayerImageStore images;

  setUp(() {
    db = openTestDatabase();
    clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
    site = FakeMusicDetailSource(clock: clock);
    fetcher = _Fetcher();
    playlog = FakePlaylogFetcher();
    screen = [];
    images = FakePlayerImageStore();
    c = ProviderContainer(
      overrides: [
        ...testAppOverrides(db: db, images: images),
        netPlayerFetcherProvider.overrideWithValue(fetcher),
        netRecordsFetcherProvider.overrideWithValue(fetcher),
        netPlaylogFetcherProvider.overrideWithValue(playlog),
        netMusicDetailOpenerProvider.overrideWithValue((_) async => site),
        playStatsClockProvider.overrideWithValue(clock.now),
        netSyncWaitProvider.overrideWithValue(clock.wait),
        keepScreenOnProvider.overrideWithValue(screen.add),
      ],
    );
    // 跟畫面一樣一直聽著
    for (final region in NetRegion.values) {
      c.listen(netRecordsProvider(region), (_, _) {});
      c.listen(netPlayStatsProvider(region), (_, _) {});
      c.listen(playStatsRefreshProvider(region), (_, _) {});
    }
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  void login(NetRegion region) =>
      c.read(netSessionProvider(region).notifier).loggedIn(_session(region));

  void serve(List<NetRecord> rows) {
    fetcher.masters = rows;
    site.list = (_) => rows;
  }

  Future<void> sync([NetRegion region = intl]) =>
      c.read(netSyncProvider(region).notifier).sync();

  NetPlayStatsState? state([NetRegion region = intl]) =>
      c.read(netPlayStatsProvider(region));

  Future<Set<String>> saved([NetRegion region = intl]) async => {
    for (final s in await db.playStatsDao.stats(region)) s.songId,
  };

  final rows = [
    listRow('Fraq', achievement: 1005000),
    listRow('Saika', achievement: 1000000),
    listRow('Trust', achievement: 990000),
  ];

  group('同步的最後一段', () {
    test('成績、遊玩紀錄存好後才開始；用同一次的清單；螢幕保持開啟', () async {
      login(intl);
      serve(rows);
      site.detail = (_) async {
        final records = c.read(netRecordsProvider(intl))!;
        expect((records.running, records.saved?.savedCount), (false, 3));
        expect(records.plays!.saved, isNotNull);
        expect(state()!.duringSync, isTrue);
        // 還算在同一件工作裡
        expect(c.read(netJobProvider)!.kind, NetJobKind.sync);
        expect(c.read(syncBusyProvider), isTrue);
        expect(screen, [true]);
        return null;
      };
      await sync();
      expect(site.details, ['Fraq', 'Saika', 'Trust']);
      expect(site.requests.where((r) => r.startsWith('list')), isEmpty);
      expect(state()!.result!.stop, PlayStatsStop.finished);
      expect(await saved(), {'Fraq', 'Saika', 'Trust'});
      expect(c.read(netJobProvider), isNull);
      expect(c.read(netSyncProvider(intl)), isFalse);
      expect(screen, [true, false]);
    });

    test('Frame 在遊玩次數之前更新；抓不到不影響遊玩次數', () async {
      login(intl);
      serve(rows);
      site.detail = (_) async {
        expect(images.frames, [(intl, '/frame.png')]);
        return null;
      };
      await sync();
      expect(state()!.result!.stop, PlayStatsStop.finished);

      fetcher.frameFails = true;
      await sync();
      expect(images.frames, hasLength(1));
      expect(state()!.result!.stop, PlayStatsStop.finished);
    });

    test('再同步：沒玩的不重抓；成績變了的重抓；這次沒跑到的下次還記得', () async {
      login(intl);
      serve(rows);
      await sync();
      site.requests.clear();
      await sync();
      expect(site.requests, isEmpty);

      // Saika 的成績變了，但單曲頁連不上
      serve([rows[0], listRow('Saika', achievement: 1002000), rows[2]]);
      site.detail = (_) =>
          throw const NetFetchException(NetFetchErrorKind.network);
      await sync();
      expect(site.details, ['Saika']);
      expect(state()!.result!.progress.remaining, 1);

      // 下次同步的成績跟資料庫一樣了，還是要補抓 Saika
      site
        ..detail = null
        ..playCount = 6
        ..requests.clear();
      await sync();
      expect(site.details, ['Saika']);
      final stats = await db.playStatsDao.stats(intl);
      expect(stats.firstWhere((s) => s.songId == 'Saika').playCount, 6);
    });

    test('新的遊玩紀錄比官方時間晚：重抓那一首', () async {
      login(intl);
      serve(rows);
      await sync();
      site.requests.clear();
      playlog.respond = () async => [
        netPlay('Trust', playedAt: DateTime.utc(2026, 12, 24, 11)),
      ];
      site.lastPlayedAt = DateTime.utc(2026, 12, 24, 11, 8);
      await sync();
      expect(site.details, ['Trust']);
      site.requests.clear();
      await sync();
      expect(site.requests, isEmpty);
    });

    test('最多 3 分鐘；失敗不影響成績', () async {
      login(intl);
      serve(rows);
      site = FakeMusicDetailSource(
        clock: clock,
        requestTime: const Duration(seconds: 100),
      );
      await sync();
      expect(state()!.result!.stop, PlayStatsStop.timeUp);
      expect(state()!.result!.progress.done, 2);

      site.detail = (_) =>
          throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      await sync();
      expect(state()!.result!.stop, PlayStatsStop.error);
      final records = c.read(netRecordsProvider(intl))!;
      expect((records.error, records.saveError), (null, null));
      expect(records.saved!.savedCount, 3);
      expect(records.plays!.saved, isNotNull);
    });

    test('沒有再玩：不抓成績和遊玩次數，照樣更新玩家資料和 Frame', () async {
      login(intl);
      serve(rows);
      playlog.respond = () async => [
        netPlay('Saika', playedAt: DateTime.utc(2026, 12, 23)),
      ];
      await sync();
      expect(await saved(), hasLength(3));
      site.requests.clear();
      images.frames.clear();
      images.updated.clear();
      fetcher.recordsCalls = 0;

      await sync();
      expect(fetcher.recordsCalls, 0);
      expect(site.requests, isEmpty);
      expect(images.updated, hasLength(1));
      expect(images.frames, hasLength(1));
      expect(c.read(netRecordsProvider(intl))!.unchanged, isTrue);
      expect(c.read(netJobProvider), isNull);
    });

    test('遊玩紀錄連不上就不補；只是讀不懂還是補', () async {
      login(intl);
      serve(rows);
      playlog.respond = () =>
          Future.error(const NetFetchException(NetFetchErrorKind.network));
      await sync();
      expect(state(), isNull);
      expect(site.requests, isEmpty);
      playlog.respond = () =>
          Future.error(const NetFetchException(NetFetchErrorKind.parse));
      await sync();
      expect(await saved(), hasLength(3));
    });

    test('抓到一半清除登入：停、不存、狀態清掉；等請求回來才放開工作', () async {
      login(intl);
      serve(rows);
      final gate = Completer<void>();
      final started = Completer<void>();
      site.detail = (_) async {
        started.complete();
        await gate.future;
        return null;
      };
      final running = sync();
      await started.future;
      c.read(netSessionProvider(intl).notifier).clear();
      expect(state(), isNull);
      expect(c.read(netJobProvider), isNotNull);
      login(intl);
      gate.complete();
      await running;
      expect(state(), isNull);
      expect(site.requests, hasLength(1));
      expect(await saved(), isEmpty);
      expect(c.read(netJobProvider), isNull);
      expect(screen, [true, false]);
    });
  });

  group('一次抓完', () {
    /// 只有成績、沒抓過遊玩次數。
    Future<void> onlyScores() async {
      login(intl);
      serve(rows);
      site.detail = (_) =>
          throw const NetFetchException(NetFetchErrorKind.network);
      await sync();
      site
        ..detail = null
        ..requests.clear();
      screen.clear();
    }

    Future<int> left() async {
      final sub = c.listen(playStatsPlanProvider(intl), (_, _) {});
      final plan = await c.read(playStatsPlanProvider(intl).future);
      sub.close();
      return plan.targets.length;
    }

    test('停止後剩下的首數變少，再開始從剩下的接著抓', () async {
      await onlyScores();
      expect(await left(), 3);
      final notifier = c.read(netPlayStatsProvider(intl).notifier);
      site.detail = (_) async {
        expect(c.read(netJobProvider)!.kind, NetJobKind.playStats);
        notifier.stop();
        expect((state()!.running, state()!.stopping), (true, true));
        return null;
      };
      await notifier.fetchAll();
      expect(state()!.duringSync, isFalse);
      expect(state()!.result!.stop, PlayStatsStop.stopped);
      expect(await saved(), {'Fraq'});
      expect(await left(), 2);
      expect(screen, [true, false]);

      site
        ..detail = null
        ..requests.clear();
      await notifier.fetchAll();
      expect(site.details, ['Saika', 'Trust']);
      expect(await left(), 0);
      // 結束後按停止沒作用
      notifier.stop();
      expect(state()!.result!.stop, PlayStatsStop.finished);
    });

    test('沒登入、正在匯入、別的工作在跑：什麼都不做', () async {
      await onlyScores();
      final notifier = c.read(netPlayStatsProvider(intl).notifier);
      final before = state();
      Future<void> nothing() async {
        await notifier.fetchAll();
        await c
            .read(playStatsRefreshProvider(intl).notifier)
            .refreshSong('Fraq', 'dx');
        expect(site.requests, isEmpty);
        expect(c.read(playStatsRefreshProvider(intl)), isNull);
      }

      c.read(importWritingProvider.notifier).set(true);
      await nothing();
      c.read(importWritingProvider.notifier).set(false);
      final jobs = c.read(netJobProvider.notifier);
      final job = jobs.begin(jp, NetJobKind.sync)!;
      await nothing();
      expect(state(), same(before));
      jobs.end(job);
      c.read(netSessionProvider(intl).notifier).clear();
      await c.read(netPlayStatsProvider(intl).notifier).fetchAll();
      expect(site.requests, isEmpty);
      expect(state(), isNull);
      expect(screen, isEmpty);
    });

    test('兩區分開：抓日版不動國際版；清除國際版不影響日版', () async {
      await onlyScores();
      login(jp);
      serve([listRow('Fraq')]);
      site.detail = (_) async {
        c.read(netSessionProvider(intl).notifier).clear();
        return null;
      };
      await sync(jp);
      expect(await saved(jp), {'Fraq'});
      expect(await saved(), isEmpty);
      expect(state(jp)!.result!.stop, PlayStatsStop.finished);
      expect(state(), isNull);
    });
  });

  group('playStatsProvider', () {
    test('讀資料庫；每存一頁就更新，不重讀成績', () async {
      login(intl);
      serve(rows);
      final loads = <Object?>[];
      final updates = <int>[];
      c.listen(playStatsProvider(intl), (_, next) {
        if (next.value case final v?) updates.add(v.charts.length);
      });
      expect((await c.read(playStatsProvider(intl).future)).charts, isEmpty);
      site.detail = (song) async {
        // 成績存好後才開始算
        if (song.startsWith('Fraq')) {
          await c.read(regionUserDataProvider(intl).future);
          c.listen(regionUserDataProvider(intl), (_, n) => loads.add(n));
        }
        return null;
      };
      await sync();
      expect(updates, containsAllInOrder([1, 2, 3]));
      expect(loads, isEmpty);

      final stats = c.read(playStatsProvider(intl)).value!;
      final fraq = stats.of('Fraq', 'dx', 'master')!;
      expect(fraq.playCount, 5);
      expect(fraq.lastPlayedAt.isUtc, isFalse);
      expect(fraq.lastPlayedAt.isAtSameMomentAs(site.lastPlayedAt), isTrue);
      // 查過、但官方沒列出的難度；沒查過的歌
      expect(stats.of('Fraq', 'dx', 'expert'), isNull);
      expect(stats.fetchedAtOf('Fraq', 'dx'), isNotNull);
      expect(stats.fetchedAtOf('Fraq', 'std'), isNull);
      expect(stats.fetchedAtOf('KNØCK ØUT!!', 'dx'), isNull);

      // 重新讀資料庫也一樣
      c.invalidate(playStatsProvider(intl));
      final again = await c.read(playStatsProvider(intl).future);
      expect(again.charts.keys.toSet(), stats.charts.keys.toSet());
      expect(again.of('Fraq', 'dx', 'master')!.lastPlayedAt, fraq.lastPlayedAt);
      expect((await c.read(playStatsProvider(jp).future)).charts, isEmpty);
    });

    test('同一首重抓：官方不再列的難度拿掉', () async {
      final notifier = c.read(playStatsProvider(intl).notifier);
      c.listen(playStatsProvider(intl), (_, _) {});
      await c.read(playStatsProvider(intl).future);
      login(intl);
      site.list = (_) => [listRow('Fraq')];
      site.detail = (_) async =>
          musicDetail('Fraq', difficulties: ['expert', 'master']);
      final refresh = c.read(playStatsRefreshProvider(intl).notifier);
      await refresh.refreshSong('Fraq', 'dx');
      expect(c.read(playStatsProvider(intl)).value!.charts, hasLength(2));
      site.detail = null;
      await refresh.refreshSong('Fraq', 'dx');
      expect(c.read(playStatsProvider(intl)).value!.charts, hasLength(1));
      expect(notifier.region, intl);
    });
  });

  group('單首更新', () {
    test('進度 → 完成；失敗有訊息；狀態記得是哪一首', () async {
      login(intl);
      final states = <PlayStatsRefreshState?>[];
      c.listen(playStatsRefreshProvider(intl), (_, s) => states.add(s));
      site.list = (_) => [listRow('Fraq')];
      final notifier = c.read(playStatsRefreshProvider(intl).notifier);
      await notifier.refreshSong('Fraq', 'dx');
      expect(states.map((s) => s!.step).toSet().toList(), [
        PlayStatsRefreshStep.list,
        PlayStatsRefreshStep.detail,
        null,
      ]);
      final done = c.read(playStatsRefreshProvider(intl))!;
      expect((done.running, done.error), (false, null));
      expect(done.isFor('Fraq', 'dx'), isTrue);
      expect(done.isFor('Fraq', 'std'), isFalse);
      expect(await saved(), {'Fraq'});
      expect(c.read(netJobProvider), isNull);

      await notifier.refreshSong('Saika', 'dx');
      final missing = c.read(playStatsRefreshProvider(intl))!;
      expect(missing.isFor('Saika', 'dx'), isTrue);
      expect(missing.error, '官方的成績清單裡找不到這首歌。');

      site.list = (_) =>
          throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      await notifier.refreshSong('Fraq', 'dx');
      expect(c.read(playStatsRefreshProvider(intl))!.error, contains('登入已失效'));
      expect(c.read(netJobProvider), isNull);
    });

    test('途中清除登入：不存，狀態清掉', () async {
      login(intl);
      site.list = (_) {
        c.read(netSessionProvider(intl).notifier).clear();
        return [listRow('Fraq')];
      };
      await c
          .read(playStatsRefreshProvider(intl).notifier)
          .refreshSong('Fraq', 'dx');
      expect(c.read(playStatsRefreshProvider(intl)), isNull);
      expect(site.requests, hasLength(1));
      expect(await saved(), isEmpty);
      expect(c.read(netJobProvider), isNull);
    });
  });
}
