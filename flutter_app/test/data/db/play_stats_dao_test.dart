import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/play_stats_dao.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';

import '../../support/app_overrides.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = openTestDatabase());
  tearDown(() => db.close());

  final t0 = DateTime(2026, 12, 24, 20);
  final played = DateTime.utc(2026, 12, 20, 12, 30);

  Future<void> save(
    Map<String, int> counts, {
    String songId = 'Fraq',
    String type = 'dx',
    NetRegion region = NetRegion.intl,
    DateTime? at,
  }) => db.playStatsDao.savePage(
    region: region,
    songId: songId,
    type: type,
    charts: <String, ChartPlayStatsInput>{
      for (final MapEntry(:key, :value) in counts.entries)
        key: (playCount: value, lastPlayedAt: played),
    },
    fetchedAt: at ?? t0,
  );

  Future<Set<(String, String, String, int)>> stats([
    NetRegion region = NetRegion.intl,
  ]) async => {
    for (final s in await db.playStatsDao.stats(region))
      (s.songId, s.type, s.difficulty, s.playCount),
  };

  test('存一頁：時間存絕對時間；沒列的難度沒有列，不是 0', () async {
    await save({'expert': 3, 'master': 12});
    final rows = await db.playStatsDao.stats(NetRegion.intl);
    expect(await stats(), {
      ('Fraq', 'dx', 'expert', 3),
      ('Fraq', 'dx', 'master', 12),
    });
    for (final r in rows) {
      expect(r.lastPlayedAt.isAtSameMomentAs(played), isTrue);
      expect(r.fetchedAt, t0);
    }
    final page = (await db.playStatsDao.pages(NetRegion.intl)).single;
    expect(
      (page.fetchedAt, page.scoreChanged, page.skippedAt),
      (t0, false, null),
    );
  });

  test('重抓換掉那一首的那種譜面，別首、另一種、另一區不動', () async {
    await save({'expert': 3, 'master': 12});
    await save({'master': 1}, type: 'std');
    await save({'master': 2}, songId: 'Saika');
    await save({'master': 9}, region: NetRegion.jp);
    await save({'master': 13});
    expect(await stats(), {
      ('Fraq', 'dx', 'master', 13),
      ('Fraq', 'std', 'master', 1),
      ('Saika', 'dx', 'master', 2),
    });
    expect(await stats(NetRegion.jp), {('Fraq', 'dx', 'master', 9)});
    expect(await db.playStatsDao.pages(NetRegion.intl), hasLength(3));
  });

  test('跳過：原本的次數和查詢時間留著；之後讀成功就清掉', () async {
    final later = t0.add(const Duration(days: 1));
    await save({'master': 12});
    await db.playStatsDao.markSkipped(
      region: NetRegion.intl,
      songId: 'Fraq',
      type: 'dx',
      at: later,
    );
    var page = (await db.playStatsDao.pages(NetRegion.intl)).single;
    expect((page.fetchedAt, page.skippedAt), (t0, later));
    expect(await stats(), hasLength(1));

    await save({'master': 13}, at: later);
    page = (await db.playStatsDao.pages(NetRegion.intl)).single;
    expect((page.fetchedAt, page.skippedAt), (later, null));
  });

  test('最近遊玩時間：每個譜面取最晚的；對不到歌曲資料、另一區的不算', () async {
    PlayInput play(
      DateTime at, {
      String? songId = 'Fraq',
      String difficulty = 'master',
    }) => PlayInput(
      playedAt: at,
      track: 1,
      songId: songId,
      type: 'dx',
      difficulty: difficulty,
      achievement: 1000000,
      rawTitle: 'Fraq',
    );
    final later = played.add(const Duration(hours: 1));
    await db.recordsDao.insertPlays([
      play(later),
      play(played),
      play(played, difficulty: 'expert'),
      play(later.add(const Duration(hours: 1)), songId: null),
    ], region: NetRegion.intl);
    await db.recordsDao.insertPlays([
      play(later.add(const Duration(hours: 2))),
    ], region: NetRegion.jp);
    expect(
      {
        for (final p in await db.playStatsDao.latestPlays(NetRegion.intl))
          (p.songId, p.type, p.difficulty): p.playedAt.toUtc(),
      },
      {('Fraq', 'dx', 'master'): later, ('Fraq', 'dx', 'expert'): played},
    );
  });

  group('成績變過', () {
    BestRecordInput best({
      int achievement = 1000000,
      int? dxScore = 2000,
      String? fc,
      String? fs,
      String difficulty = 'master',
      String? songId = 'Fraq',
    }) => BestRecordInput(
      songId: songId,
      type: 'dx',
      difficulty: difficulty,
      achievement: achievement,
      dxScore: dxScore,
      fc: fc,
      fs: fs,
      rawTitle: 'Fraq',
    );

    Future<bool> changedBy(
      List<BestRecordInput> inputs, {
      NetRegion region = NetRegion.intl,
    }) async {
      await db.playStatsDao.markChangedScores(inputs, region: region);
      return (await db.playStatsDao.pages(NetRegion.intl)).single.scoreChanged;
    }

    setUp(() async {
      await db.recordsDao.upsertBestRecords([best()], region: NetRegion.intl);
      await save({'master': 12});
    });

    test('一樣的、另一區的、對不到的不算', () async {
      expect(await changedBy([best()]), isFalse);
      expect(
        await changedBy([best(achievement: 1)], region: NetRegion.jp),
        isFalse,
      );
      expect(await changedBy([best(songId: null, achievement: 1)]), isFalse);
    });

    for (final (name, input) in [
      ('達成率', best(achievement: 1000001)),
      ('DX Score', best(dxScore: 2001)),
      ('FC', best(fc: 'fc')),
      ('FS', best(fs: 'sync')),
      ('新玩的難度', best(difficulty: 'expert')),
    ]) {
      test('$name不同就記下來，讀成功才清掉', () async {
        expect(await changedBy([best(), input]), isTrue);
        // 下一次同步一樣，也不會忘記
        expect(await changedBy([best()]), isTrue);
        await save({'master': 13});
        final page = (await db.playStatsDao.pages(NetRegion.intl)).single;
        expect(page.scoreChanged, isFalse);
      });
    }

    test('沒抓過單曲頁的不用記', () async {
      await db.playStatsDao.markChangedScores([
        best(songId: 'Saika'),
      ], region: NetRegion.intl);
      expect(await db.playStatsDao.pages(NetRegion.intl), hasLength(1));
    });
  });
}
