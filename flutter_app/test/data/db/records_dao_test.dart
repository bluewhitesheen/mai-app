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
  const intl = NetRegion.intl;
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
      await db.recordsDao.upsertBestRecords([first], region: intl, now: t0);
      await db.recordsDao.upsertBestRecords(
        [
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
        ],
        region: intl,
        now: t0.add(const Duration(hours: 1)),
      );

      final rows = await db.recordsDao.bestRecordsWithCharts(intl);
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
      await db.recordsDao.upsertBestRecords([unmatched], region: intl);
      await db.recordsDao.upsertBestRecords([unmatched], region: intl);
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
      ], region: intl);
      expect(await db.recordsDao.unmatchedBestRecords(intl), hasLength(2));

      await db.recordsDao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Link',
          type: 'std',
          difficulty: 'master',
          achievement: 990000,
          rawTitle: 'Link',
          rawCategory: 'maimai',
        ),
      ], region: intl);
      final rows = await db.recordsDao.bestRecordsWithCharts(intl);
      expect(rows, hasLength(2));
      expect(await db.recordsDao.unmatchedBestRecords(intl), hasLength(1));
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
      ], region: intl);
      expect(await db.recordsDao.rematchRecords(), 1);
      final rows = await db.recordsDao.bestRecordsWithCharts(intl);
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
      expect(await db.recordsDao.insertPlays(batch, region: intl), 3);
      expect(await db.recordsDao.insertPlays(batch, region: intl), 0);
      // 第二次同步：舊的 2 筆 + 新的 1 筆
      expect(
        await db.recordsDao.insertPlays([
          ...batch.skip(1),
          play(t0.add(const Duration(minutes: 9)), 4, 'Trust', 1001000),
        ], region: intl),
        1,
      );
      final plays = await db.recordsDao.recentPlays(intl);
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
        ], region: intl),
        2,
      );
      expect(await db.recordsDao.recentPlays(intl, limit: 1), hasLength(1));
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
      ], region: intl);
      expect(await db.recordsDao.rematchRecords(), 1);
      expect((await db.recordsDao.recentPlays(intl)).single.songId, 'TRUST');
    });
  });

  test('Rating 快照：新的在前、限制筆數', () async {
    for (var i = 0; i < 5; i++) {
      await db.recordsDao.addRatingSnapshot(
        region: intl,
        takenAt: t0.add(Duration(days: i)),
        total: 15000 + i,
        newTotal: 4000,
        oldTotal: 11000 + i,
        officialRating: i == 4 ? 15004 : null,
        catalogDataVersion: '2026-12-11+b2f5ecf34b94',
      );
    }
    // 時間相同時，後寫的在前
    await db.recordsDao.addRatingSnapshot(
      region: intl,
      takenAt: t0.add(const Duration(days: 4)),
      total: 15100,
      newTotal: 4100,
      oldTotal: 11000,
    );
    final latest = await db.recordsDao.latestSnapshots(intl, 3);
    expect(latest.map((s) => s.total), [15100, 15004, 15003]);
    expect(latest[1].officialRating, 15004);
    expect(latest[1].takenAt.toUtc(), t0.add(const Duration(days: 4)));
    expect(await db.recordsDao.latestSnapshots(intl, 100), hasLength(6));
  });

  group('兩區互不影響', () {
    const record = BestRecordInput(
      songId: 'Fraq',
      type: 'dx',
      difficulty: 'master',
      achievement: 990000,
      rawTitle: 'Fraq',
    );

    test('最佳成績：同一個譜面兩區各一筆，更新只動自己那區', () async {
      final dao = db.recordsDao;
      await dao.upsertBestRecords([record], region: NetRegion.intl);
      expect(await dao.hasBestRecords(NetRegion.intl), isTrue);
      expect(await dao.hasBestRecords(NetRegion.jp), isFalse);
      expect(await dao.bestRecordsWithCharts(NetRegion.jp), isEmpty);

      await dao.upsertBestRecords([
        const BestRecordInput(
          songId: 'Fraq',
          type: 'dx',
          difficulty: 'master',
          achievement: 700000,
          rawTitle: 'Fraq',
        ),
      ], region: NetRegion.jp);
      Future<int> achievement(NetRegion r) async =>
          (await dao.bestRecordsWithCharts(r)).single.record.achievement;
      expect(await achievement(NetRegion.intl), 990000);
      expect(await achievement(NetRegion.jp), 700000);
    });

    test('未對應的成績：一區對上了，不會刪掉另一區未對應的', () async {
      const unmatched = BestRecordInput(
        songId: null,
        type: 'dx',
        difficulty: 'master',
        achievement: 980000,
        rawTitle: 'Fraq',
      );
      final dao = db.recordsDao;
      await dao.upsertBestRecords([unmatched], region: NetRegion.intl);
      await dao.upsertBestRecords([unmatched], region: NetRegion.jp);
      await dao.upsertBestRecords([record], region: NetRegion.jp);
      expect(await dao.unmatchedBestRecords(NetRegion.intl), hasLength(1));
      expect(await dao.unmatchedBestRecords(NetRegion.jp), isEmpty);

      // 重新對應時，也不會跟另一區同一個譜面的成績撞在一起
      expect(await dao.rematchRecords(), 1);
      for (final r in NetRegion.values) {
        final row = (await dao.bestRecordsWithCharts(r)).single.record;
        expect(row.songId, 'Fraq');
        expect(row.achievement, r == NetRegion.jp ? 990000 : 980000);
      }
    });

    test('遊玩紀錄、快照', () async {
      final play = PlayInput(
        playedAt: t0,
        track: 1,
        songId: 'Fraq',
        type: 'dx',
        difficulty: 'master',
        achievement: 990000,
        rawTitle: 'Fraq',
      );
      final dao = db.recordsDao;
      // 去重複的鍵包含地區
      expect(await dao.insertPlays([play], region: NetRegion.intl), 1);
      expect(await dao.insertPlays([play], region: NetRegion.jp), 1);
      expect(await dao.recentPlays(NetRegion.jp), hasLength(1));

      await dao.addRatingSnapshot(
        region: NetRegion.jp,
        takenAt: t0,
        total: 1,
        newTotal: 0,
        oldTotal: 1,
      );
      expect(await dao.allSnapshots(NetRegion.intl), isEmpty);
      expect(await dao.latestSnapshots(NetRegion.intl, 5), isEmpty);
      expect(await dao.allSnapshots(NetRegion.jp), hasLength(1));
    });
  });
}
