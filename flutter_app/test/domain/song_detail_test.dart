import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/sessions.dart';
import 'package:mai_app/domain/song_detail.dart';

Chart _chart(
  ChartType type,
  Difficulty difficulty, {
  String songId = 'S',
  double constant = 13,
  bool isNew = false,
}) => Chart(
  id: '$songId/${type.name}/${difficulty.name}',
  songId: songId,
  title: songId,
  type: type,
  difficulty: difficulty,
  constant: constant,
  isNew: isNew,
);

SongInfo _info(List<SongChart> charts) =>
    SongInfo(id: 'S', title: 'S', artist: 'A', category: 'C', charts: charts);

SongDetail _detail(
  List<SongChart> charts, {
  List<BestRecord> records = const [],
  List<Play> plays = const [],
}) => buildSongDetail(
  _info(charts),
  bestRecords: records,
  plays: plays,
  hasRecords: records.isNotEmpty,
);

void main() {
  const dx = ChartType.dx, std = ChartType.std;
  final stdMaster = _chart(std, Difficulty.master);
  final stdReMaster = _chart(std, Difficulty.reMaster);
  final dxExpert = _chart(dx, Difficulty.expert);
  final dxMaster = _chart(dx, Difficulty.master);
  SongChart listed(Chart c) => SongChart(chart: c, isListed: true);

  group('SongDetail.chartAt', () {
    final d = _detail([
      for (final c in [stdMaster, stdReMaster, dxExpert, dxMaster]) listed(c),
    ]);

    test('排序 DX → STD、難度由低到高；有的譜面直接給', () {
      expect(d.types, [dx, std]);
      expect(
        [for (final c in d.charts) c.chart],
        [dxExpert, dxMaster, stdMaster, stdReMaster],
      );
      expect(d.chartAt(std, Difficulty.reMaster)!.chart, stdReMaster);
    });

    test('沒有的難度用低一點的，再沒有就用最低的；沒有的類型用另一種', () {
      expect(d.chartAt(dx, Difficulty.reMaster)!.chart, dxMaster);
      expect(d.chartAt(dx, Difficulty.basic)!.chart, dxExpert);
      expect(d.chartAt(null, Difficulty.master)!.chart, dxMaster);
      final stdOnly = _detail([listed(stdMaster)]);
      expect(stdOnly.types, [std]);
      expect(stdOnly.chartAt(dx, Difficulty.master)!.chart, stdMaster);
      expect(_detail(const []).chartAt(dx, Difficulty.master), isNull);
    });
  });

  test('沒收錄的譜面：有成績或遊玩紀錄才列', () {
    SongChart unlisted(Chart c) => SongChart(chart: c, isListed: false);
    final d = _detail(
      [unlisted(stdMaster), unlisted(stdReMaster), unlisted(dxMaster)],
      records: [BestRecord(chart: stdMaster, achievement: 100)],
      plays: [Play(playedAt: DateTime(2026), chart: dxMaster, achievement: 99)],
    );
    expect([for (final c in d.charts) c.chart], [dxMaster, stdMaster]);
    expect(d.charts.first.record, isNull);
  });

  test('B50 名次和 computeB50 的順序一致，分新曲舊曲；擠不進去是 null', () {
    final fresh = _chart(dx, Difficulty.master, isNew: true);
    final others = [
      for (var i = 0; i < 35; i++)
        BestRecord(
          chart: _chart(std, Difficulty.master, songId: 'o$i', constant: 14),
          achievement: 100,
        ),
    ];
    final mine = [
      BestRecord(chart: fresh, achievement: 100),
      BestRecord(
        chart: _chart(std, Difficulty.master, constant: 14.5),
        achievement: 100,
      ),
      BestRecord(chart: stdReMaster, achievement: 97),
    ];
    final d = _detail(
      [for (final r in mine) listed(r.chart)],
      records: [...others, ...mine],
    );
    final [dxNew, first, out] = d.charts;
    expect((dxNew.b50Place!.isNew, dxNew.b50Place!.number), (true, 1));
    expect((first.b50Place!.isNew, first.b50Place!.number), (false, 1));
    expect(out.b50Place, isNull);
    expect(out.record!.rating, chartRating(13, 97));
  });

  test('遊玩紀錄：只有這首歌的這個譜面，新的在前', () {
    Play play(Chart? c, int day) => Play(
      playedAt: DateTime(2026, 12, day),
      chart: c,
      title: 'x',
      achievement: 99,
    );
    final d = _detail(
      [listed(stdMaster), listed(dxMaster)],
      plays: [
        play(stdMaster, 1),
        play(stdMaster, 3),
        play(stdMaster, 2),
        play(dxMaster, 4),
        play(_chart(std, Difficulty.master, songId: 'other'), 5),
        play(null, 6),
      ],
    );
    expect(
      [
        for (final p in d.chartAt(std, Difficulty.master)!.plays)
          p.playedAt.day,
      ],
      [3, 2, 1],
    );
    expect(d.chartAt(dx, Difficulty.master)!.plays, hasLength(1));
  });
}
