// 同步寫入（不綁來源的部分）：完整才寫、一個交易、兩區分開。
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/song_matcher.dart';
import 'package:mai_app/data/sync/sync_writer.dart';
import 'package:mai_app/domain/rating.dart';

import '../../support/app_overrides.dart';
import '../../support/catalog_fixture.dart';
import '../../support/fake_playlog_fetcher.dart';
import '../../support/net_pages.dart';

void main() {
  late AppDatabase db;
  final t0 = DateTime(2026, 12, 24, 21);
  final sample = loadCatalogSample();

  setUp(() async {
    db = openTestDatabase();
    await db.catalogDao.replaceCatalog(sample);
  });
  tearDown(() => db.close());

  Matcher throwsKind(SyncWriteErrorKind kind) =>
      throwsA(isA<SyncWriteException>().having((e) => e.kind, 'kind', kind));

  test('宴清單依等級對應，換目錄補對遊玩紀錄，缺宴頁保留舊成績', () async {
    const region = NetRegion.intl;
    final rows = parseNetRecordPage(
      File('test/fixtures/record_intl_utage.html').readAsStringSync(),
      difficulty: 'utage',
    ).records;
    expect(rows, hasLength(9));
    expect(rows[2].achievement, 1999999);
    final wars = rows.where((r) => r.title.contains('Wonderland')).toList();
    expect(wars, hasLength(5));
    final play = wars.first;
    final first = await writeSyncedPlays(
      db,
      region: region,
      syncedAt: t0,
      plays: [
        NetPlay(
          playedAt: t0,
          track: 1,
          title: play.title,
          type: play.type,
          difficulty: play.difficulty,
          level: play.level,
          achievement: 999999,
        ),
      ],
    );
    expect(first.unmatchedCount, 1);
    await db.recordsDao.upsertBestRecords([
      for (final r in wars)
        BestRecordInput(
          songId: null,
          type: r.type,
          difficulty: r.difficulty,
          achievement: 500000,
          rawTitle: r.title,
          rawLevel: r.level,
        ),
    ], region: region);
    await db.catalogDao.replaceCatalog(loadBundledCatalogFile());
    final rematched = await db.select(db.bestRecords).get();
    expect(rematched.map((r) => r.songId).toSet(), {
      for (final r in wars) '${r.title}（${r.level}）',
    });
    expect(
      (await db.select(db.plays).getSingle()).songId,
      '${play.title}（${play.level}）',
    );
    final matcher = await db.recordsDao.buildSongMatcher();
    for (final r in wars) {
      expect(
        matcher.match(
          rawTitle: r.title,
          type: r.type,
          difficulty: r.difficulty,
          rawLevel: r.level,
          rawCategory: r.category,
        ),
        '${r.title}（${r.level}）',
      );
    }
    final result = await writeSyncedRecords(
      db,
      region: region,
      syncedAt: t0,
      pages: [
        ...netPages([]),
        NetRecordPageResult(spec: netUtagePage, records: rows),
      ],
    );
    expect(result.unmatched, isEmpty);
    expect(result.b50.old, isEmpty);
    final next = await writeSyncedRecords(
      db,
      region: region,
      syncedAt: t0.add(const Duration(hours: 1)),
      pages: netPages([netRecord('Fraq', achievement: 999999)]),
    );
    expect(next.savedCount, 1);
    expect(
      (await db.select(db.bestRecords).get()).where((r) => r.type == 'utage'),
      hasLength(7),
    );
  });
  group('遊玩紀錄', () {
    final page = parseNetPlaylog(
      File('test/fixtures/playlog_intl.html').readAsStringSync(),
    );
    final t = DateTime.utc(2026, 12, 20, 12);

    Future<SyncPlaysResult> write(
      List<NetPlay> plays, {
      NetRegion region = NetRegion.intl,
      bool Function()? isCancelled,
    }) => writeSyncedPlays(
      db,
      region: region,
      plays: plays,
      syncedAt: t0,
      isCancelled: isCancelled,
    );

    test('整頁寫進去；重複同步不增加；兩區分開', () async {
      final first = await write(page);
      expect((first.total, first.inserted), (8, 8));
      // 兩首 Link（假封面，分不出來）、不在 sample 目錄的、不存在的曲
      expect(first.unmatchedCount, 4);
      final again = await write(page);
      expect((again.total, again.inserted), (8, 0));

      final rows = await db.recordsDao.recentPlays(NetRegion.intl);
      expect(rows, hasLength(8));
      expect(rows.first.songId, 'Fraq');
      expect(rows.first.playedAt.isAtSameMomentAs(page.first.playedAt), isTrue);
      expect(rows.first.rawImageName, '0000000000000001.png');
      expect(rows.where((r) => r.isNewBest), hasLength(3));

      expect(await db.recordsDao.recentPlays(NetRegion.jp), isEmpty);
      expect((await write(page, region: NetRegion.jp)).inserted, 8);
    });

    test('之後的同步只新增沒存過的', () async {
      await write(page.sublist(3));
      expect((await write(page)).inserted, 3);
      expect(await db.recordsDao.recentPlays(NetRegion.intl), hasLength(8));
    });

    test('同一分鐘、同一首、同一個 TRACK，差幾秒就是不同筆', () async {
      final plays = [
        for (final s in [5, 40])
          netPlay('Fraq', playedAt: t.add(Duration(seconds: s))),
      ];
      expect((await write(plays)).inserted, 2);
      expect((await write(plays)).inserted, 0);
    });

    test('同名歌 Link 用封面對；分不出來的未對應，換歌曲資料後再對一次', () async {
      const file = '0000000000000002.png';
      final plays = [
        netPlay('Link', type: 'std', playedAt: t, imageName: file),
      ];
      expect((await write(plays)).unmatchedCount, 1);
      expect(
        (await db.recordsDao.recentPlays(NetRegion.intl)).single.songId,
        isNull,
      );

      await (db.update(db.songs)..where((s) => s.id.equals('Link'))).write(
        SongsCompanion(imageName: Value(catalogImageName(file)!)),
      );
      expect(await db.recordsDao.rematchRecords(), 1);
      expect(
        (await db.recordsDao.recentPlays(NetRegion.intl)).single.songId,
        'Link',
      );
      // 直接寫也對得到；重新對應後鍵沒變，不會重複
      final again = await write(plays);
      expect((again.inserted, again.unmatchedCount), (0, 0));
    });

    test('對不到的宴也算進未對應', () async {
      final r = await write([
        netPlay('[宴]テスト', type: 'utage', difficulty: 'utage', playedAt: t),
      ]);
      expect((r.inserted, r.unmatchedCount), (1, 1));
    });

    test('取消、沒有歌曲資料：什麼都沒寫', () async {
      await expectLater(
        write(page, isCancelled: () => true),
        throwsKind(SyncWriteErrorKind.cancelled),
      );
      // 寫完、提交前才取消
      var checks = 0;
      await expectLater(
        write(page, isCancelled: () => ++checks > 1),
        throwsKind(SyncWriteErrorKind.cancelled),
      );
      expect(await db.recordsDao.recentPlays(NetRegion.intl), isEmpty);

      final empty = openTestDatabase();
      addTearDown(empty.close);
      await expectLater(
        writeSyncedPlays(
          empty,
          region: NetRegion.intl,
          plays: page,
          syncedAt: t0,
        ),
        throwsKind(SyncWriteErrorKind.noCatalog),
      );
    });
  });

  test('寫入成績和 snapshot（含官方 Rating、資料版本）；沒玩過的不寫', () async {
    final result = await writeSyncedRecords(
      db,
      region: NetRegion.intl,
      pages: netPages([
        netRecord('Saika', achievement: 1005000, fc: 'ap'),
        netRecord('Fraq'),
        netRecord('どこにもない曲', achievement: 990000),
        netRecord('これもない曲'),
      ]),
      syncedAt: t0,
      officialRating: 300,
    );
    final rating = chartRating(12.7, 100.5);
    expect(result.savedCount, 2);
    expect(result.unmatched, hasLength(2));
    expect(result.unmatchedSavedCount, 1);
    expect(result.b50.total, rating);

    final rows = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
    expect(rows.map((r) => r.record.rawTitle), ['Saika', 'どこにもない曲']);
    expect(rows.first.record.songId, 'Saika');
    expect(rows.first.record.fc, 'ap');
    expect(rows.first.record.updatedAt, t0);
    expect(rows.last.record.songId, isNull);

    final s = (await db.recordsDao.allSnapshots(NetRegion.intl)).single;
    expect((s.total, s.officialRating, s.takenAt), (rating, 300, t0));
    expect(s.newTotal + s.oldTotal, s.total);
    expect(s.catalogDataVersion, sample.dataVersion);
  });

  test('重複同步：成績更新、不重複；沒列出來的舊成績留著', () async {
    Future<void> sync(List<int?> achievements, int hours) => writeSyncedRecords(
      db,
      region: NetRegion.intl,
      pages: netPages([
        netRecord('Saika', achievement: achievements[0]),
        netRecord('Fraq', achievement: achievements[1]),
        netRecord('どこにもない曲', achievement: achievements[2]),
      ]),
      syncedAt: t0.add(Duration(hours: hours)),
    );
    await sync([1000000, 990000, 980000], 0);
    await sync([1000000, 990000, 980000], 1);
    await sync([1005000, null, 985000], 2);
    final rows = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
    expect(
      {for (final r in rows) r.record.rawTitle: r.record.achievement},
      {'Saika': 1005000, 'Fraq': 990000, 'どこにもない曲': 985000},
    );
    expect(rows, hasLength(3));
    // 每次同步各一筆 snapshot
    expect(await db.recordsDao.allSnapshots(NetRegion.intl), hasLength(3));
  });

  test('以前沒對到的 Link：重新同步後換成對到的，不重複', () async {
    const category = 'niconico＆VOCALOID™';
    // 舊版 app 存下來的樣子：四個難度都沒有 song_id
    await db.recordsDao.upsertBestRecords([
      for (final d in ['basic', 'advanced', 'expert', 'master'])
        BestRecordInput(
          songId: null,
          type: 'std',
          difficulty: d,
          achievement: 990000,
          rawTitle: 'Link',
          rawCategory: category,
        ),
    ], region: NetRegion.intl);

    // 頁面上兩首 Link 都有
    final pages = [
      for (final spec in netRecordPages)
        NetRecordPageResult(
          spec: spec,
          records: [
            if (spec.difficulty != 'remaster')
              for (final (c, achievement) in [
                (category, 1000000),
                ('maimai', 970000),
              ])
                NetRecord(
                  title: 'Link',
                  difficulty: spec.difficulty,
                  type: 'std',
                  level: '12',
                  category: c,
                  achievement: achievement,
                ),
          ],
        ),
    ];
    for (var i = 0; i < 2; i++) {
      final result = await writeSyncedRecords(
        db,
        region: NetRegion.intl,
        pages: pages,
        syncedAt: t0.add(Duration(hours: i)),
      );
      expect(result.unmatched, isEmpty);
      expect(await db.recordsDao.unmatchedBestRecords(NetRegion.intl), isEmpty);
      final rows = await db.recordsDao.bestRecordsWithCharts(NetRegion.intl);
      expect(rows, hasLength(8));
      expect(
        {
          for (final r in rows)
            (r.record.songId, r.record.difficulty): r.record.achievement,
        },
        {
          for (final d in ['basic', 'advanced', 'expert', 'master']) ...{
            ('Link（niconico＆ボーカロイド）', d): 1000000,
            ('Link', d): 970000,
          },
        },
      );
    }
  });

  test('兩區分開：同一首歌各自一筆，Rating 用各自的定數', () async {
    // 從資料裡找一首兩區定數不同的歌
    final chart = sample.charts.firstWhere(
      (c) =>
          c.difficulty == 'master' &&
          c.inJp &&
          c.inIntl &&
          c.constantJp != null &&
          c.constantIntl != null &&
          c.constantJp != c.constantIntl,
    );
    final song = sample.songs.firstWhere((s) => s.id == chart.songId);
    Future<SyncWriteResult> sync(NetRegion region, int achievement) =>
        writeSyncedRecords(
          db,
          region: region,
          pages: netPages([
            netRecord(
              song.title,
              type: chart.type,
              category: song.category,
              achievement: achievement,
            ),
          ]),
          syncedAt: t0,
        );
    final intl = await sync(NetRegion.intl, 1000000);
    final jp = await sync(NetRegion.jp, 970000);
    expect(intl.b50.total, chartRating(chart.constantIntl!, 100));
    expect(jp.b50.total, chartRating(chart.constantJp!, 97));
    for (final (region, achievement) in [
      (NetRegion.intl, 1000000),
      (NetRegion.jp, 970000),
    ]) {
      final row = (await db.recordsDao.bestRecordsWithCharts(region)).single;
      expect(row.record.achievement, achievement);
      expect(await db.recordsDao.allSnapshots(region), hasLength(1));
    }
  });

  group('不寫入，舊資料留著', () {
    setUp(
      () => writeSyncedRecords(
        db,
        region: NetRegion.intl,
        pages: netPages([netRecord('Saika', achievement: 1000000)]),
        syncedAt: t0,
      ),
    );

    Future<void> expectUnchanged() async {
      final row = (await db.recordsDao.bestRecordsWithCharts(NetRegion.intl))
          .single;
      expect(row.record.achievement, 1000000);
      expect(await db.recordsDao.allSnapshots(NetRegion.intl), hasLength(1));
    }

    final better = netPages([
      netRecord('Saika', achievement: 1005000),
      netRecord('Fraq', achievement: 1005000),
    ]);

    test('少一個難度', () async {
      await expectLater(
        writeSyncedRecords(
          db,
          region: NetRegion.intl,
          pages: better.take(4).toList(),
          syncedAt: t0,
        ),
        throwsKind(SyncWriteErrorKind.incomplete),
      );
      await expectUnchanged();
    });

    test('寫到一半取消：整個復原', () async {
      var checks = 0;
      await expectLater(
        writeSyncedRecords(
          db,
          region: NetRegion.intl,
          pages: better,
          syncedAt: t0,
          // 開始時沒取消，提交前才取消
          isCancelled: () => checks++ > 0,
        ),
        throwsKind(SyncWriteErrorKind.cancelled),
      );
      expect(checks, 2);
      await expectUnchanged();
    });

    test('成績寫了、snapshot 寫不進去：整個復原', () async {
      await db.customStatement(
        'CREATE TRIGGER fail BEFORE INSERT ON rating_snapshots '
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );
      await expectLater(
        writeSyncedRecords(
          db,
          region: NetRegion.intl,
          pages: better,
          syncedAt: t0,
        ),
        throwsKind(SyncWriteErrorKind.database),
      );
      await expectUnchanged();
    });
  });

  test('資料庫沒有歌曲資料：不寫', () async {
    final empty = openTestDatabase();
    addTearDown(empty.close);
    await expectLater(
      writeSyncedRecords(
        empty,
        region: NetRegion.intl,
        pages: netPages([netRecord('Saika', achievement: 1)]),
        syncedAt: t0,
      ),
      throwsKind(SyncWriteErrorKind.noCatalog),
    );
    expect(await empty.recordsDao.hasBestRecords(NetRegion.intl), isFalse);
  });

  test('玩家資料：一區一列，再抓一次會換掉（稱號變成沒有也會清掉）', () async {
    Future<void> save(NetRegion region, NetPlayer player) =>
        writeSyncedPlayer(db, region: region, player: player, fetchedAt: t0);
    await save(
      NetRegion.intl,
      const NetPlayer(name: 'A', rating: 1, title: '稱號'),
    );
    await save(NetRegion.jp, const NetPlayer(name: 'B', rating: 2));
    await save(NetRegion.intl, const NetPlayer(name: 'A', rating: 3));
    expect(
      await db.userDao.playerProfile(NetRegion.intl),
      DbPlayerProfile(
        region: 'intl',
        name: 'A',
        officialRating: 3,
        fetchedAt: t0,
      ),
    );
    expect((await db.userDao.playerProfile(NetRegion.jp))!.name, 'B');
  });

  test('認不得的地區設定當作沒存過', () async {
    await db
        .into(db.appSettings)
        .insert(
          const AppSettingsCompanion(
            key: Value('net_region'),
            value: Value('kr'),
          ),
        );
    expect(await db.userDao.savedNetRegion(), isNull);
  });
}
