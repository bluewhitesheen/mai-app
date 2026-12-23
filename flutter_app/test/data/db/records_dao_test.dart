import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';

import '../../support/catalog_fixture.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  final t0 = DateTime.utc(2026, 12, 20, 9, 30);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.catalogDao.replaceCatalog(loadCatalogSample(), source: 'bundled');
  });
  tearDown(() => db.close());

  group('最佳成績', () {
    test('同一個譜面再寫一次是更新，不會多一筆', () async {
      const first = BestRecordInput(
        songId: 'Fraq',
        type: 'dx',
        difficulty: 'master',
        achievement: 995000,
        dxScore: 2000,
        dxScoreMax: 2400,
        fc: 'fc',
        rawTitle: 'Fraq',
        rawLevel: '13+',
      );
      await db.recordsDao.upsertBestRecords([first], now: t0);
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Fraq',
          type: 'dx',
          difficulty: 'master',
          achievement: 1005113,
          dxScore: 2300,
          dxScoreMax: 2400,
          fc: 'ap',
          fs: 'fsp',
          rawTitle: 'Fraq',
          rawLevel: '13+',
        ),
      ], now: t0.add(const Duration(hours: 1)));

      final rows = await db.recordsDao.bestRecordsWithCharts();
      expect(rows, hasLength(1));
      final r = rows.single;
      expect(r.record.achievement, 1005113);
      expect(r.record.fc, 'ap');
      expect(r.record.fs, 'fsp');
      expect(r.record.updatedAt.toUtc(), t0.add(const Duration(hours: 1)));
      final chart = r.forRegion(NetRegion.intl)!;
      expect(chart.constant, 13.7);
      expect(chart.level, '13+');
      expect(chart.isNew, isFalse);
      expect(r.song!.title, 'Fraq');
    });

    test('未對應的成績：用原始曲名＋類別更新；之後對上了會取代未對應的那筆', () async {
      const unmatched = BestRecordInput(
        songId: null,
        type: 'std',
        difficulty: 'master',
        achievement: 980000,
        rawTitle: 'Link',
      );
      await db.recordsDao.upsertBestRecords([unmatched]);
      await db.recordsDao.upsertBestRecords([unmatched]);
      // 類別不同視為不同的歌
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: null,
          type: 'std',
          difficulty: 'master',
          achievement: 970000,
          rawTitle: 'Link',
          rawCategory: 'maimai',
        ),
      ]);
      expect(await db.recordsDao.unmatchedBestRecords(), hasLength(2));

      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Link',
          type: 'std',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'Link',
          rawCategory: 'maimai',
        ),
      ]);
      final rows = await db.recordsDao.bestRecordsWithCharts();
      expect(rows, hasLength(2));
      expect(await db.recordsDao.unmatchedBestRecords(), hasLength(1));
      final matched = rows.firstWhere((r) => r.record.songId != null);
      expect(matched.record.songId, 'Link');
      expect(matched.record.achievement, 990000);
      expect(matched.chart!.constantIntl, 12.5);
    });

    test('重新對應時兩筆撞到同一個譜面，留達成率高的', () async {
      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Fraq',
          type: 'dx',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'Fraq',
        ),
        // 舊資料留下來的未對應紀錄（類別不同所以沒被取代）
        const BestRecordInput(
          songId: null,
          type: 'dx',
          difficulty: 'master',
          achievement: 1000000,
          rawTitle: 'Fraq',
          rawCategory: 'maimai',
        ),
      ]);
      expect(await db.recordsDao.rematchRecords(), 1);
      final rows = await db.recordsDao.bestRecordsWithCharts();
      expect(rows, hasLength(1));
      expect(rows.single.record.achievement, 1000000);
      expect(rows.single.record.songId, 'Fraq');
    });
  });

  group('遊玩紀錄', () {
    PlayInput play(DateTime at, int track, String title, int ach) => PlayInput(
      playedAt: at,
      track: track,
      songId: title,
      type: 'dx',
      difficulty: 'master',
      achievement: ach,
      rawTitle: title,
      constantAtPlay: 13.7,
    );

    test('同一批重複寫入不會重複', () async {
      final batch = [
        play(t0, 1, 'Fraq', 1000000),
        play(t0.add(const Duration(minutes: 3)), 2, 'Trust', 990000),
        play(t0.add(const Duration(minutes: 6)), 3, 'Fraq', 1005000),
      ];
      expect(await db.recordsDao.insertPlays(batch), 3);
      expect(await db.recordsDao.insertPlays(batch), 0);
      // 第二次同步：舊的 2 筆 + 新的 1 筆
      expect(
        await db.recordsDao.insertPlays([
          ...batch.skip(1),
          play(t0.add(const Duration(minutes: 9)), 4, 'Trust', 1001000),
        ]),
        1,
      );
      final plays = await db.recordsDao.recentPlays();
      expect(plays, hasLength(4));
      expect(plays.first.track, 4);
      expect(plays.last.track, 1);
      expect(plays.first.constantAtPlay, 13.7);
    });

    test('同一分鐘、同一首歌，track 不同算不同的遊玩', () async {
      expect(
        await db.recordsDao.insertPlays([
          play(t0, 1, 'Fraq', 1000000),
          play(t0, 2, 'Fraq', 1000000),
        ]),
        2,
      );
      expect(await db.recordsDao.recentPlays(limit: 1), hasLength(1));
    });

    test('未對應的遊玩紀錄換資料後會對上', () async {
      await db.recordsDao.insertPlays([
        PlayInput(
          playedAt: t0,
          track: 1,
          songId: null,
          type: 'std',
          difficulty: 'master',
          achievement: 1000000,
          rawTitle: 'TRUST',
        ),
      ]);
      expect(await db.recordsDao.rematchRecords(), 1);
      expect((await db.recordsDao.recentPlays()).single.songId, 'TRUST');
    });
  });

  test('Rating 快照：新的在前、限制筆數', () async {
    for (var i = 0; i < 5; i++) {
      await db.recordsDao.addRatingSnapshot(
        takenAt: t0.add(Duration(days: i)),
        total: 15000 + i,
        newTotal: 4000,
        oldTotal: 11000 + i,
        officialRating: i == 4 ? 15004 : null,
        catalogUpdateTime: '2026-12-04T13:15:27.784Z',
      );
    }
    // 時間相同時，後寫的在前
    await db.recordsDao.addRatingSnapshot(
      takenAt: t0.add(const Duration(days: 4)),
      total: 15100,
      newTotal: 4100,
      oldTotal: 11000,
    );
    final latest = await db.recordsDao.latestSnapshots(3);
    expect(latest.map((s) => s.total), [15100, 15004, 15003]);
    expect(latest[1].officialRating, 15004);
    expect(latest[1].takenAt.toUtc(), t0.add(const Duration(days: 4)));
    expect(await db.recordsDao.latestSnapshots(100), hasLength(6));
  });
}
