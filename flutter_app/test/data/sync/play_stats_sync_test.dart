// 抓遊玩次數的流程：順序、間隔、時間上限、停止、接續、各種錯誤、兩區分開。
import 'dart:io';

import 'package:mai_app/data/net/net_music_detail_parser.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/sync/play_stats_sync.dart';
import 'package:mai_app/data/sync/sync_writer.dart';

import '../../support/app_overrides.dart';
import '../../support/catalog_fixture.dart';
import '../../support/fake_music_detail.dart';

const _link2 = 'Link（niconico＆ボーカロイド）';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late FakeMusicDetailSource site;

  setUp(() async {
    db = openTestDatabase();
    await db.catalogDao.replaceCatalog(loadCatalogSample());
    clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
    site = FakeMusicDetailSource(clock: clock);
  });
  tearDown(() => db.close());

  /// 有成績的歌，達成率照順序變低，所以抓的順序就是傳入的順序。
  Future<List<NetRecord>> played(
    List<String> songIds, {
    NetRegion region = NetRegion.intl,
  }) async {
    final songs = {for (final s in loadCatalogSample().songs) s.id: s};
    final charts = loadCatalogSample().charts;
    final rows = <NetRecord>[];
    final inputs = <BestRecordInput>[];
    for (final (i, id) in songIds.indexed) {
      final song = songs[id]!;
      final type = charts.firstWhere((c) => c.songId == id).type;
      final achievement = 500000 - i;
      inputs.add(
        BestRecordInput(
          songId: id,
          type: type,
          difficulty: 'master',
          achievement: achievement,
          rawTitle: song.title,
        ),
      );
      rows.add(
        listRow(
          song.title,
          type: type,
          category: song.category,
          achievement: achievement,
        ),
      );
    }
    await db.recordsDao.upsertBestRecords(inputs, region: region);
    site.list = (_) => rows;
    return rows;
  }

  final progress = <PlayStatsProgress>[];
  setUp(progress.clear);

  Future<PlayStatsRunResult> run({
    NetRegion region = NetRegion.intl,
    Iterable<NetRecord>? listed,
    Duration? timeLimit,
    bool Function()? stop,
    bool Function()? cancelled,
  }) => fetchPlayStats(
    db,
    region: region,
    open: () async => site,
    now: clock.now,
    wait: clock.wait,
    listed: listed,
    timeLimit: timeLimit,
    stopRequested: stop ?? () => false,
    isCancelled: cancelled ?? () => false,
    onProgress: progress.add,
  );

  Future<Set<String>> saved([NetRegion region = NetRegion.intl]) async => {
    for (final s in await db.playStatsDao.stats(region)) s.songId,
  };

  void expectResult(
    PlayStatsRunResult r,
    PlayStatsStop stop, {
    int done = 0,
    int skipped = 0,
    int remaining = 0,
  }) => expect(
    (r.stop, r.progress.done, r.progress.skipped, r.progress.remaining),
    (stop, done, skipped, remaining),
  );

  test('沒抓宴時不標跳過，單獨補抓從宴清單取 idx', () async {
    await db.catalogDao.replaceCatalog(loadBundledCatalogFile());
    const title = '[協]ラグトレイン';
    await db.recordsDao.upsertBestRecords([
      const BestRecordInput(
        songId: title,
        type: 'utage',
        difficulty: 'utage',
        achievement: 1999999,
        rawTitle: title,
      ),
    ], region: NetRegion.intl);
    site.list = (_) => [listRow(title, type: 'utage', difficulty: 'utage')];
    site.detail = (_) async => parseNetMusicDetail(
      File('test/fixtures/music_detail_intl_utage.html').readAsStringSync(),
    );
    expectResult(await run(listed: []), PlayStatsStop.finished);
    expect(site.requests, isEmpty);
    expectResult(await run(), PlayStatsStop.finished, done: 1);
    expect(site.requests.first, 'list 99 10');
    expect(await saved(), {title});
  });

  for (final broken in ['讀不懂', '沒有 idx']) {
    test('宴的清單$broken：一般歌曲照抓，宴不標跳過，最後回報錯誤', () async {
      await db.catalogDao.replaceCatalog(loadBundledCatalogFile());
      const utage = ['[協]ラグトレイン', '[宴]Oshama Scramble!'];
      final rows = await played(['Fraq', 'Saika']);
      await db.recordsDao.upsertBestRecords([
        for (final title in utage)
          BestRecordInput(
            songId: title,
            type: 'utage',
            difficulty: 'utage',
            achievement: 1005000,
            rawTitle: title,
          ),
      ], region: NetRegion.intl);
      site.list = (spec) => spec != netUtagePage
          ? rows
          : broken == '讀不懂'
          ? throw const NetFetchException(NetFetchErrorKind.parse)
          : [];
      final r = await run();
      expectResult(r, PlayStatsStop.error, done: 2, remaining: utage.length);
      expect(site.requests.where((x) => x == 'list 99 10'), hasLength(1));
      expect(await saved(), {'Fraq', 'Saika'});
    });
  }

  const songs = ['Fraq', 'Saika', 'TRUST', 'Trust', '\u3000'];

  test('一次抓完：先抓 MASTER 清單，再依序抓；單曲頁間隔 0.5 秒；最後關連線', () async {
    await played(songs);
    final r = await run();
    expectResult(r, PlayStatsStop.finished, done: 5);
    expect(site.requests.first, 'list 99 3');
    expect(site.details, ['Fraq', 'Saika', 'TRUST', 'Trust', '\u3000']);
    expect(clock.waits, List.filled(5, playStatsPageInterval));
    expect(playStatsPageInterval, const Duration(milliseconds: 500));
    expect(site.closed, 1);
    expect(await saved(), songs.toSet());
    expect(progress.first.total, 5);
    expect(progress.map((p) => p.done).toSet(), {0, 1, 2, 3, 4, 5});

    // 都抓過了：不再送請求
    site.requests.clear();
    expectResult(await run(), PlayStatsStop.finished);
    expect(site.requests, isEmpty);
  });

  test('同步的最後一段：用剛抓到的清單，不再抓；第一頁之前也等', () async {
    final rows = await played(songs);
    final r = await run(listed: rows, timeLimit: playStatsSyncLimit);
    expectResult(r, PlayStatsStop.finished, done: 5);
    expect(site.requests.where((x) => x.startsWith('list')), isEmpty);
    expect(clock.waits, List.filled(5, playStatsPageInterval));
  });

  test('一首歌列了好幾個難度：只抓一次', () async {
    final rows = await played(['Fraq']);
    await run(
      listed: [
        ...rows,
        listRow('Fraq', difficulty: 'expert'),
        listRow('Fraq', difficulty: 'basic', achievement: null),
      ],
    );
    expect(site.details, ['Fraq']);
  });

  test('時間上限：剛好到就不再送；沒抓到的下次接著抓', () async {
    final rows = await played(songs);
    // 每首 0.5 秒間隔、不花時間：第 3 首等完剛好 1.5 秒
    final r = await run(
      listed: rows,
      timeLimit: const Duration(milliseconds: 1500),
    );
    expectResult(r, PlayStatsStop.timeUp, done: 2, remaining: 3);
    expect(site.details, ['Fraq', 'Saika']);
    expect(r.errorMessage, isNull);

    // 差一點到還可以送
    site.requests.clear();
    final next = await run(
      listed: rows,
      timeLimit: const Duration(milliseconds: 1501),
    );
    expectResult(next, PlayStatsStop.finished, done: 3);
    expect(site.details, ['TRUST', 'Trust', '\u3000']);
  });

  test('停止：等待中按就不送；正在抓的那頁會存；之後接著抓', () async {
    final rows = await played(songs);
    var stop = false;
    site.detail = (song) async {
      if (song.startsWith('Saika')) stop = true;
      return null;
    };
    final r = await run(listed: rows, stop: () => stop);
    expectResult(r, PlayStatsStop.stopped, done: 2, remaining: 3);
    expect(await saved(), {'Fraq', 'Saika'});

    site.requests.clear();
    expectResult(await run(), PlayStatsStop.finished, done: 3);
    expect(site.details, ['TRUST', 'Trust', '\u3000']);
  });

  test('登入被清掉：正在抓的那頁不存', () async {
    final rows = await played(songs);
    var cancelled = false;
    site.detail = (song) async {
      if (song.startsWith('Saika')) cancelled = true;
      return null;
    };
    final r = await run(listed: rows, cancelled: () => cancelled);
    expect(r.stop, PlayStatsStop.stopped);
    expect(await saved(), {'Fraq'});
    expect(site.requests, hasLength(2));
    expect(site.closed, 1);
  });

  group('錯誤', () {
    for (final kind in [
      NetFetchErrorKind.sessionExpired,
      NetFetchErrorKind.network,
      NetFetchErrorKind.http,
    ]) {
      test('${kind.name}：馬上停，不重試，已經抓好的留著', () async {
        final rows = await played(songs);
        site.detail = (song) async {
          if (song.startsWith('Saika')) throw NetFetchException(kind);
          return null;
        };
        final r = await run(listed: rows);
        expectResult(r, PlayStatsStop.error, done: 1, remaining: 4);
        expect((r.error! as NetFetchException).kind, kind);
        expect(r.errorMessage, NetFetchException(kind).message);
        expect(site.details, ['Fraq', 'Saika']);
        expect(await saved(), {'Fraq'});

        // 不是那首歌的問題，下次還是從它開始
        site
          ..detail = null
          ..requests.clear();
        await run(listed: rows);
        expect(site.details.first, 'Saika');
      });
    }

    test('清單抓失敗：停', () async {
      await played(songs);
      site.list = (_) =>
          throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      expectResult(await run(), PlayStatsStop.error, remaining: 5);
      expect(site.details, isEmpty);
      expect(site.closed, 1);
    });

    test('清單上全部沒有 idx：當作讀不懂，不會把每首都記成跳過', () async {
      final rows = await played(songs);
      final r = await run(
        listed: [
          for (final x in rows)
            NetRecord(
              title: x.title,
              difficulty: x.difficulty,
              type: x.type,
              level: x.level,
              category: x.category,
              achievement: x.achievement,
            ),
        ],
      );
      expectResult(r, PlayStatsStop.error, remaining: 5);
      expect(r.errorMessage, contains('讀不懂成績清單頁'));
      expect(await db.playStatsDao.pages(NetRegion.intl), isEmpty);
    });

    test('沒料到的例外：不往外丟，log 不含內容', () async {
      final rows = await played(songs);
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add('$message');
      addTearDown(() => debugPrint = original);
      site.detail = (song) => throw StateError('idx:$song');
      final r = await run(listed: rows);
      expectResult(r, PlayStatsStop.error, remaining: 5);
      expect(
        '${logs.join()}${r.errorMessage}${r.error}',
        isNot(contains('Fraq')),
      );
    });

    test('資料庫壞掉：停，訊息不含內容', () async {
      final rows = await played(songs);
      await db.customStatement('DROP TABLE chart_play_stats');
      final r = await run(listed: rows);
      expect(r.stop, PlayStatsStop.error);
      expect(r.error, isA<SyncWriteException>());
      expect(r.errorMessage, isNot(contains('SQL')));
    });
  });

  group('讀不懂', () {
    /// 這些曲名的單曲頁讀不懂。
    void unreadable(Set<String> titles) => site.detail = (song) async {
      if (titles.contains(song.split('|').first)) throw unreadablePage;
      return null;
    };

    test('單一首：跳過、記下來；下次不會先卡在它，7 天後才再試', () async {
      final rows = await played(songs);
      unreadable({'Fraq'});
      expectResult(
        await run(listed: rows),
        PlayStatsStop.finished,
        done: 4,
        skipped: 1,
      );

      // 有別的要抓時也不會排在前面
      await played([...songs, 'Love You']);
      site.requests.clear();
      unreadable({});
      await run();
      expect(site.details, ['Love You']);
      final plan = await loadPlayStatsPlan(
        db,
        NetRegion.intl,
        now: clock.now(),
      );
      expect((plan.targets.length, plan.skippedCount), (0, 1));

      clock.time = clock.time.add(const Duration(days: 7));
      site.requests.clear();
      expectResult(await run(), PlayStatsStop.finished, done: 1);
      expect(site.details, ['Fraq']);
    });

    test('連續 3 首就停；中間有一首讀得懂就重新算', () async {
      final rows = await played([...songs, 'Love You']);
      unreadable({'Fraq', 'Saika', 'Trust', '\u3000', 'Love You'});
      final r = await run(listed: rows);
      // Fraq、Saika 之後 TRUST 讀得懂，再連續 3 首
      expectResult(r, PlayStatsStop.unreadable, done: 1, skipped: 5);
      expect(r.errorMessage, contains('連續 3 首讀不懂'));
    });

    test('停下來之後，下次從後面的開始，不會每次都卡在同樣 3 首', () async {
      final rows = await played(songs);
      unreadable({'Fraq', 'Saika', 'TRUST'});
      expectResult(
        await run(listed: rows),
        PlayStatsStop.unreadable,
        skipped: 3,
        remaining: 2,
      );
      site.requests.clear();
      expectResult(await run(listed: rows), PlayStatsStop.finished, done: 2);
      expect(site.details, ['Trust', '\u3000']);
    });

    test('回來的是別首歌、另一種譜面、少了有成績的難度：不存', () async {
      for (final wrong in [
        musicDetail('Saika'),
        musicDetail('Fraq', type: 'std'),
        musicDetail('ない曲'),
        musicDetail('Fraq', difficulties: ['expert']),
        musicDetail('Fraq', difficulties: []),
      ]) {
        await db.delete(db.musicDetailPages).go();
        final rows = await played(['Fraq']);
        site.detail = (_) async => wrong;
        expectResult(
          await run(listed: rows),
          PlayStatsStop.finished,
          skipped: 1,
        );
        expect(await saved(), isEmpty, reason: '$wrong');
      }
    });

    test('清單上那個難度沒玩過、但 app 裡有別的難度的成績：一個都沒列就是讀錯', () async {
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Fraq',
          type: 'dx',
          difficulty: 'expert',
          achievement: 1000000,
          rawTitle: 'Fraq',
        ),
      ], region: NetRegion.intl);
      site.list = (_) => [listRow('Fraq', achievement: null)];
      site.detail = (_) async => musicDetail('Fraq', difficulties: []);
      expectResult(await run(), PlayStatsStop.finished, skipped: 1);
      await db.delete(db.musicDetailPages).go();
      site.detail = (_) async => musicDetail('Fraq', difficulties: ['expert']);
      expectResult(await run(), PlayStatsStop.finished, done: 1);
    });
  });

  test('同名歌 Link：兩首各抓各的，存進各自的 song_id', () async {
    final rows = await played(['Link', _link2]);
    site.detail = (song) async => musicDetail(
      'Link',
      type: 'std',
      // 國際版頁面的寫法
      category: song.contains('maimai') ? 'maimai' : 'niconico＆VOCALOID™',
      playCount: song.contains('maimai') ? 3 : 8,
    );
    expectResult(await run(listed: rows), PlayStatsStop.finished, done: 2);
    expect(
      {
        for (final s in await db.playStatsDao.stats(NetRegion.intl))
          s.songId: s.playCount,
      },
      {'Link': 3, _link2: 8},
    );

    // 要的是 maimai 那首，回來的是 niconico 那首
    await db.delete(db.musicDetailPages).go();
    site.detail = (_) async =>
        musicDetail('Link', type: 'std', category: 'niconico＆VOCALOID™');
    expectResult(
      await run(listed: rows),
      PlayStatsStop.finished,
      done: 1,
      skipped: 1,
    );
  });

  test('對不到歌曲資料的成績：不抓也不當掉；官方清單裡沒有的：跳過，不送請求', () async {
    final rows = await played(['Fraq', 'Saika']);
    await db.recordsDao.upsertBestRecords([
      const BestRecordInput(
        songId: null,
        type: 'dx',
        difficulty: 'master',
        achievement: 1000000,
        rawTitle: 'ない曲',
      ),
    ], region: NetRegion.intl);
    final r = await run(listed: [listRow('ない曲'), rows.last]);
    expectResult(r, PlayStatsStop.finished, done: 1, skipped: 1);
    expect(site.details, ['Saika']);
  });

  test('一份清單最多用 3 分鐘，超過就重抓一份', () async {
    await played(songs);
    // 每個請求 59.5 秒＋間隔 0.5 秒 = 1 分鐘
    site = FakeMusicDetailSource(
      clock: clock,
      requestTime: const Duration(milliseconds: 59500),
    )..list = site.list;
    expectResult(await run(), PlayStatsStop.finished, done: 5);
    expect(
      [for (final r in site.requests) r.split(' ').first],
      ['list', 'detail', 'detail', 'detail', 'list', 'detail', 'detail'],
    );
    // 成績清單很大，之前照樣等 2 秒
    expect(clock.waits[3], netRecordPageInterval);
  });

  test('兩區分開：抓國際版不動日版', () async {
    await played(['Fraq'], region: NetRegion.jp);
    final rows = await played(['Fraq', 'Saika']);
    await run(listed: rows);
    expect(await saved(NetRegion.jp), isEmpty);
    expect(await db.playStatsDao.pages(NetRegion.jp), isEmpty);
    expectResult(
      await run(region: NetRegion.jp),
      PlayStatsStop.finished,
      done: 1,
    );
    expect(await saved(NetRegion.jp), {'Fraq'});
  });

  test('又玩過的在最前面；B50 和定數有帶進來', () async {
    // 讓 Fraq、Saika 先抓過
    final first = await played(['Fraq', 'Saika']);
    await run(listed: first);
    site.requests.clear();
    final rows = await played(['TRUST', 'Trust', 'Fraq', 'Saika']);
    await db.recordsDao.insertPlays([
      PlayInput(
        playedAt: DateTime.utc(2026, 12, 24, 11),
        track: 1,
        songId: 'Saika',
        type: 'dx',
        difficulty: 'master',
        achievement: 400000,
        rawTitle: 'Saika',
      ),
    ], region: NetRegion.intl);
    final plan = await loadPlayStatsPlan(db, NetRegion.intl, now: clock.now());
    // 不到 50 首，全部都在 B50
    expect(plan.targets.map((s) => s.inB50), everyElement(isTrue));
    expect(plan.targets.last.constant, 13.6);
    await run(listed: rows);
    expect(site.details, ['Saika', 'TRUST', 'Trust']);
  });

  group('單首更新', () {
    final steps = <PlayStatsRefreshStep>[];
    setUp(steps.clear);

    Future<void> refresh(
      String songId, {
      String type = 'dx',
      bool Function()? cancelled,
    }) => refreshPlayStats(
      db,
      region: NetRegion.intl,
      songId: songId,
      type: type,
      open: () async => site,
      now: clock.now,
      wait: clock.wait,
      isCancelled: cancelled ?? () => false,
      onStep: steps.add,
    );

    test('抓那個類別的清單，再抓單曲頁', () async {
      site.list = (_) => [listRow('Saika', category: 'GAME＆VARIETY')];
      await refresh('Saika');
      expect(site.requests, ['list 104 3', 'detail Saika|GAME＆VARIETY|dx']);
      expect(clock.waits, [playStatsPageInterval]);
      expect(steps, [PlayStatsRefreshStep.list, PlayStatsRefreshStep.detail]);
      expect(await saved(), {'Saika'});
      expect(site.closed, 1);
    });

    test('那個類別裡沒有、或那一頁出錯：改抓全部類別', () async {
      for (final wrong in <List<NetRecord> Function()>[
        () => [listRow('Fraq')],
        () => throw const NetFetchException(NetFetchErrorKind.sessionExpired),
        () => throw const NetFetchException(NetFetchErrorKind.parse),
        () => throw const NetFetchException(NetFetchErrorKind.http),
      ]) {
        site.requests.clear();
        site.list = (spec) => spec.genre == '99' ? [listRow('Saika')] : wrong();
        await refresh('Saika');
        expect(
          [for (final r in site.requests) r.split('|').first],
          ['list 104 3', 'list 99 3', 'detail Saika'],
        );
      }
    });

    test('連不上：不再試別的清單；登入真的失效：全部類別那頁的錯誤往外丟', () async {
      Matcher fails(NetFetchErrorKind kind) =>
          throwsA(isA<NetFetchException>().having((e) => e.kind, 'kind', kind));
      site.list = (_) =>
          throw const NetFetchException(NetFetchErrorKind.network);
      await expectLater(refresh('Saika'), fails(NetFetchErrorKind.network));
      expect(site.requests, hasLength(1));
      site.list = (_) =>
          throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      await expectLater(
        refresh('Saika'),
        fails(NetFetchErrorKind.sessionExpired),
      );
      expect(site.requests, hasLength(3));
      expect(site.closed, 2);
    });

    test('哪裡都找不到；讀不懂：記下來，丟錯', () async {
      site.list = (_) => [listRow('Fraq')];
      await expectLater(
        refresh('Saika'),
        throwsA(isA<PlayStatsNotListedException>()),
      );
      site.list = (_) => [listRow('Saika')];
      site.detail = (_) async => musicDetail('Fraq');
      await expectLater(
        refresh('Saika'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.message,
            'message',
            contains('單曲頁'),
          ),
        ),
      );
      expect(await saved(), isEmpty);
      final page = (await db.playStatsDao.pages(NetRegion.intl)).single;
      expect((page.songId, page.fetchedAt), ('Saika', null));
    });

    test('沒玩過的歌：記下查過了，沒有次數', () async {
      site.list = (_) => [listRow('Saika', achievement: null)];
      site.detail = (_) async => musicDetail('Saika', difficulties: []);
      await refresh('Saika');
      expect(await saved(), isEmpty);
      final page = (await db.playStatsDao.pages(NetRegion.intl)).single;
      expect(page.fetchedAt, isNotNull);
    });

    test('途中登入被清掉：不再送請求、不存', () async {
      site.list = (_) => [listRow('Saika')];
      await refresh('Saika', cancelled: () => site.requests.isNotEmpty);
      expect(site.requests, hasLength(1));
      expect(await db.playStatsDao.pages(NetRegion.intl), isEmpty);
    });
  });

  test('預估時間：一首約 0.75 秒', () {
    expect(
      estimatePlayStatsTime(1600),
      const Duration(minutes: 25, seconds: 20),
    );
  });

  test('idx 不進資料庫', () async {
    final rows = await played(songs);
    site.detail = (song) async =>
        song.startsWith('Fraq') ? throw unreadablePage : null;
    await run(listed: rows);
    for (final table in db.allTables) {
      for (final row in await db.select(table).get()) {
        expect('$row', isNot(contains('idx:')), reason: table.actualTableName);
      }
    }
  });
}
