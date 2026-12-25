import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/sync/play_detail_sync.dart';
import 'package:mai_app/domain/play_detail.dart';

import '../../support/play_detail_fixture.dart';
import '../../support/app_overrides.dart';

class _Source implements NetPlayDetailSource {
  _Source(this.answer);

  final PlayDetail Function(NetPlay play) answer;
  final asked = <int>[];
  var closed = false;

  @override
  Future<PlayDetail> fetch(NetPlay play) async {
    asked.add(play.track);
    return answer(play);
  }

  @override
  void close() => closed = true;
}

void main() {
  const region = NetRegion.intl;
  late AppDatabase db;
  setUp(() => db = openTestDatabase());
  tearDown(() => db.close());

  // 跟官方頁面一樣新的在前。
  final plays = [
    for (var track = 4; track >= 1; track--)
      NetPlay(
        playedAt: DateTime.utc(2001, 9, 9, 1, 40 + track, 7),
        track: track,
        title: 'Fraq',
        type: 'dx',
        difficulty: 'master',
        level: '13+',
        achievement: 974095,
        idx: '$track,1000000000',
      ),
  ];

  Future<void> insert() => db.recordsDao.insertPlays([
    for (final p in plays)
      PlayInput(
        playedAt: p.playedAt,
        track: p.track,
        songId: null,
        type: p.type,
        difficulty: p.difficulty,
        achievement: p.achievement,
        rawTitle: p.title,
      ),
  ], region: region);

  Future<PlayDetailRun> run(
    _Source source, {
    List<Duration>? waits,
    bool Function()? isCancelled,
  }) => fetchPlayDetails(
    db,
    region: region,
    plays: plays,
    open: () async => source,
    wait: (d) async => waits?.add(d),
    now: () => DateTime(2026),
    isCancelled: isCancelled,
  );

  NetFetchException error(NetFetchErrorKind kind) => NetFetchException(kind);

  test('舊的先抓、每頁間隔 0.5 秒、抓完就存；第二次不再抓', () async {
    await insert();
    final source = _Source((_) => examplePlayDetail);
    final waits = <Duration>[];
    final result = await run(source, waits: waits);
    expect((result.total, result.saved, result.error), (4, 4, null));
    expect(source.asked, [1, 2, 3, 4]);
    expect(source.closed, isTrue);
    expect(waits, List.filled(4, const Duration(milliseconds: 500)));
    for (final p in await db.recordsDao.recentPlays(region)) {
      expect(await db.recordsDao.playDetail(p.id), examplePlayDetail);
    }

    final again = _Source((_) => fail('不該再抓'));
    expect((await run(again)).total, 0);
  });

  test('別區的同一筆不算有明細', () async {
    await insert();
    await run(_Source((_) => examplePlayDetail));
    expect(await db.recordsDao.playIdsWithoutDetail(NetRegion.jp), isEmpty);
    expect(await db.recordsDao.playIdsWithoutDetail(region), isEmpty);
  });

  test('一筆讀不懂就跳過，下次再試', () async {
    await insert();
    final result = await run(
      _Source(
        (p) => p.track == 2
            ? throw error(NetFetchErrorKind.parse)
            : examplePlayDetail,
      ),
    );
    expect((result.saved, result.skipped, result.error), (3, 1, null));
    final source = _Source((_) => examplePlayDetail);
    await run(source);
    expect(source.asked, [2]);
  });

  test('連續 3 筆讀不懂就停', () async {
    await insert();
    final source = _Source((_) => throw error(NetFetchErrorKind.parse));
    final result = await run(source);
    expect(source.asked, [1, 2, 3]);
    expect(result.error?.kind, NetFetchErrorKind.parse);
  });

  test('登入失效、官方錯誤馬上停，已抓的留著', () async {
    await insert();
    final source = _Source(
      (p) => p.track == 3
          ? throw error(NetFetchErrorKind.http)
          : examplePlayDetail,
    );
    final result = await run(source);
    expect(source.asked, [1, 2, 3]);
    expect((result.saved, result.error?.kind), (2, NetFetchErrorKind.http));
    expect(await db.recordsDao.playIdsWithoutDetail(region), hasLength(2));
  });

  test('取消後不再送請求', () async {
    await insert();
    final source = _Source((_) => examplePlayDetail);
    await run(source, isCancelled: () => source.asked.length >= 2);
    expect(source.asked, [1, 2]);
  });
}
