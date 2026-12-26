import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/song_list.dart';

import '../support/mock_data.dart' as mock;

Chart _chart(
  String id,
  double constant, {
  String? title,
  ChartVersion? version,
  Difficulty difficulty = Difficulty.master,
}) => Chart(
  id: id,
  title: title ?? id,
  version: version,
  type: ChartType.dx,
  difficulty: difficulty,
  constant: constant,
  isNew: false,
);

BestRecord _rec(Chart c, double a, [ComboMark combo = ComboMark.none]) =>
    BestRecord(chart: c, achievement: a, combo: combo);

List<String> _ids(SongList l) => [for (final c in l.charts) c.id];

void main() {
  group('rankBucketOf', () {
    final c = _chart('c', 13.0);
    test('沒有成績是未遊玩', () {
      expect(rankBucketOf(null), RankBucket.unplayed);
    });
    test('各評價門檻', () {
      final cases = {
        100.5: RankBucket.sssPlus,
        100.4999: RankBucket.sss,
        100.0: RankBucket.sss,
        99.9999: RankBucket.ssPlus,
        99.5: RankBucket.ssPlus,
        99.0: RankBucket.ss,
        98.9999: RankBucket.sPlus,
        98.0: RankBucket.sPlus,
        97.0: RankBucket.s,
        96.9999: RankBucket.belowS,
        80.0: RankBucket.belowS,
        0.0: RankBucket.belowS,
      };
      for (final MapEntry(key: a, value: bucket) in cases.entries) {
        expect(rankBucketOf(_rec(c, a)), bucket, reason: '$a');
      }
    });
    test('標籤和原型一致', () {
      expect(
        [for (final b in RankBucket.values) b.label],
        ['SSS+', 'SSS', 'SS+', 'SS', 'S+', 'S', '未達 S', '未遊玩'],
      );
    });
  });

  group('rankDistribution', () {
    test('計數、總數、遊玩數', () {
      final a = _chart('a', 13.0), b = _chart('b', 13.0);
      final c = _chart('c', 13.0), d = _chart('d', 13.0);
      final records = {
        'a': _rec(a, 100.6),
        'b': _rec(b, 100.6),
        'c': _rec(c, 90.0),
      };
      final dist = rankDistribution([a, b, c, d], records);
      expect(dist.count(RankBucket.sssPlus), 2);
      expect(dist.count(RankBucket.belowS), 1);
      expect(dist.count(RankBucket.unplayed), 1);
      expect(dist.count(RankBucket.ss), 0);
      expect(dist.total, 4);
      expect(dist.played, 3);
    });
    test('空的', () {
      final dist = rankDistribution(const [], const {});
      expect(dist.total, 0);
      expect(dist.played, 0);
      expect(RankDistribution.empty().total, 0);
    });
  });

  group('normalizeForSearch', () {
    test('小寫、去空白、全形轉半形', () {
      expect(normalizeForSearch('  Arty PARTY '), 'arty party');
      expect(normalizeForSearch('ＣＨＡＯＳ！'), 'chaos!');
      expect(normalizeForSearch('Ａ\u3000Ｂ'), 'a b');
      expect(normalizeForSearch('きゅうくらりん'), 'きゅうくらりん');
    });
  });

  group('版本與排序', () {
    const old = (id: 0, name: '乙');
    const recent = (id: 10, name: '甲');
    final a = _chart('a', 12, version: old);
    final b = _chart('b', 13, version: recent);
    final c = _chart('c', 13, version: recent);
    final d = _chart('d', 14, version: recent);
    final e = _chart('e', 15);
    final charts = [a, c, e, b, d];
    final records = {
      'a': _rec(a, 98),
      'b': _rec(b, 98),
      'c': _rec(c, 98),
      'e': _rec(e, 0),
    };
    List<String> sorted(SongSort sort) =>
        _ids(buildSongList(charts, records, sort: sort));

    test('版本由新到舊，重複和未知不列，其他地區沒有就退回全部', () {
      final versions = availableVersions(charts);
      expect(versions, [recent, old]);
      expect(versionOrAll(0, versions), 0);
      expect(versionOrAll(10, availableVersions([a])), isNull);
      expect(versionOrAll(null, versions), isNull);
    });

    test('定數雙向同值維持輸入順序，版本同值先比定數，未知最後', () {
      expect(sorted(SongSort.constantDesc), ['e', 'd', 'c', 'b', 'a']);
      expect(sorted(SongSort.constantAsc), ['a', 'c', 'b', 'd', 'e']);
      expect(sorted(SongSort.versionDesc), ['d', 'c', 'b', 'a', 'e']);
    });

    test('達成率雙向同分先比定數再比輸入順序，未遊玩排在零分之後', () {
      expect(sorted(SongSort.achievementDesc), ['c', 'b', 'a', 'e', 'd']);
      expect(sorted(SongSort.achievementAsc), ['e', 'c', 'b', 'a', 'd']);
    });

    test('分布只統計選取版本，排序和隱藏未遊玩不影響分布', () {
      for (final sort in SongSort.values) {
        final list = buildSongList(
          charts,
          records,
          versionId: 10,
          sort: sort,
          hideUnplayed: true,
        );
        expect(_ids(list), ['c', 'b']);
        expect(list.distribution.total, 3);
        expect(list.distribution.played, 2);
      }
    });
  });

  group('buildSongList', () {
    final hi = _chart('hi', 13.9, title: 'Arty Party');
    final mid = _chart('mid', 13.7, title: 'Baddest');
    final midNew = _chart('mid2', 13.7, title: 'ARMAGEDDON');
    final low = _chart('low', 13.0, title: 'ガラテアの螺旋');
    final exp = _chart(
      'exp',
      13.6,
      title: 'Party Expert',
      difficulty: Difficulty.expert,
    );
    // 輸入順序故意打亂；mid 和 mid2 同定數。
    final charts = [low, mid, exp, hi, midNew];
    final records = {
      'hi': _rec(hi, 100.6),
      'mid': _rec(mid, 99.2),
      'low': _rec(low, 97.0),
    };

    test('沒有條件：全部，定數由高到低，同定數維持輸入順序', () {
      final l = buildSongList(charts, records);
      expect(_ids(l), ['hi', 'mid', 'mid2', 'exp', 'low']);
      expect(l.distribution.total, 5);
      expect(l.distribution.played, 3);
    });

    test('等級篩選用 levelLabel', () {
      expect(_ids(buildSongList(charts, records, levels: {'13+'})), [
        'hi',
        'mid',
        'mid2',
        'exp',
      ]);
      expect(_ids(buildSongList(charts, records, levels: {'13'})), ['low']);
      expect(_ids(buildSongList(charts, records, levels: {'12+'})), isEmpty);
    });

    test('難度篩選', () {
      expect(
        _ids(buildSongList(charts, records, difficulties: {Difficulty.expert})),
        ['exp'],
      );
      expect(
        _ids(buildSongList(charts, records, difficulties: {Difficulty.master})),
        isNot(contains('exp')),
      );
    });

    test('搜尋：部分符合、不分大小寫與全半形、空白當沒輸入', () {
      expect(_ids(buildSongList(charts, records, query: 'party')), [
        'hi',
        'exp',
      ]);
      expect(_ids(buildSongList(charts, records, query: 'ＡＲＭＡ')), ['mid2']);
      expect(_ids(buildSongList(charts, records, query: '螺旋')), ['low']);
      expect(_ids(buildSongList(charts, records, query: '   ')), hasLength(5));
      expect(_ids(buildSongList(charts, records, query: 'zzz')), isEmpty);
    });

    test('條件可以疊加', () {
      final l = buildSongList(
        charts,
        records,
        query: 'a',
        levels: {'13+'},
        difficulties: {Difficulty.master},
      );
      expect(_ids(l), ['hi', 'mid', 'mid2']);
    });

    test('隱藏未遊玩只影響清單，不影響分布', () {
      final l = buildSongList(
        charts,
        records,
        levels: {'13+'},
        hideUnplayed: true,
      );
      expect(_ids(l), ['hi', 'mid']);
      expect(l.distribution.total, 4);
      expect(l.distribution.count(RankBucket.unplayed), 2);
      expect(l.distribution.played, 2);
    });

    test('結果不能改', () {
      final l = buildSongList(charts, records);
      expect(() => l.charts.add(hi), throwsUnsupportedError);
    });

    test('假資料：Lv.13+ MASTER 有 16 個譜面，分布和成績一致', () {
      final l = buildSongList(
        mock.charts,
        mock.recordByChartId,
        levels: {'13+'},
        difficulties: {Difficulty.master},
      );
      final d = l.distribution;
      expect(l.charts, hasLength(16));
      expect(l.charts.first.constant, 13.9);
      expect(l.charts.last.constant, 13.6);
      expect(d.total, 16);
      expect(d.played, 15);
      expect(
        [for (final b in RankBucket.values) d.count(b)],
        [7, 3, 2, 0, 0, 1, 2, 1],
      );
    });
  });

  group('recordDetail / recordGrade', () {
    final c = _chart('c', 13.0);
    test('未遊玩', () {
      expect(recordDetail(null), '未遊玩');
      expect(recordGrade(null), isNull);
    });
    test('說明只有達成率（4 位小數），評價和 FC 類在 grade', () {
      final fc = _rec(c, 100.5113, ComboMark.fc);
      expect(recordDetail(fc), '100.5113%');
      expect(recordGrade(fc), 'SSS+ · FC');
      expect(recordDetail(_rec(c, 100.118)), '100.1180%');
      expect(recordGrade(_rec(c, 100.118)), 'SSS');
      expect(recordGrade(_rec(c, 99.0, ComboMark.fcPlus)), 'SS · FC+');
    });
  });

  group('沒有定數的譜面', () {
    const estimated = Chart(
      id: 'e',
      title: 'estimated',
      type: ChartType.std,
      difficulty: Difficulty.master,
      constant: null,
      level: '13+',
      isNew: false,
    );

    test('等級篩選用 Chart.level（資料給的等級），排序用等級換算的定數', () {
      final charts = [
        _chart('a', 13.9),
        _chart('b', 13.5),
        estimated,
        _chart('c', 13.6),
      ];
      final l = buildSongList(charts, const {}, levels: {'13+'});
      // 13.6（換算）和 13.6 同分時照輸入順序
      expect(_ids(l), ['a', 'e', 'c']);
      expect(_ids(buildSongList(charts, const {}, levels: {'13'})), ['b']);
    });

    test('國際版等級和定數換算出來不一樣時，以等級為準', () {
      // 定數 12.6 換算是 12+，但資料的等級是 12（國際版覆寫等級的情況）
      const c = Chart(
        id: 'x',
        title: 'x',
        type: ChartType.dx,
        difficulty: Difficulty.master,
        constant: 12.6,
        level: '12',
        isNew: false,
      );
      expect(_ids(buildSongList([c], const {}, levels: {'12'})), ['x']);
      expect(_ids(buildSongList([c], const {}, levels: {'12+'})), isEmpty);
    });
  });

  group('等級選項', () {
    Chart lv(String id, String level, [Difficulty d = Difficulty.master]) =>
        Chart(
          id: id,
          title: id,
          type: ChartType.dx,
          difficulty: d,
          constant: null,
          level: level,
          isNew: false,
        );

    test('compareLevels：數字由低到高，同數字 + 在後面，兩位數不照字串排', () {
      final levels = [
        '14',
        '13+',
        '1',
        '15',
        '9+',
        '13',
        '10',
        '2',
        '9',
        '14+',
      ];
      expect(levels..sort(compareLevels), [
        '1',
        '2',
        '9',
        '9+',
        '10',
        '13',
        '13+',
        '14',
        '14+',
        '15',
      ]);
      expect(compareLevels('13', '13'), 0);
      expect(compareLevels('13+', '13+'), 0);
      expect(compareLevels('13+', '14'), lessThan(0));
    });

    test('compareLevels：認不得的等級排最後', () {
      expect(['?', '13', 'x', '1'].toList()..sort(compareLevels), [
        '1',
        '13',
        '?',
        'x',
      ]);
    });

    final charts = [
      lv('a', '13+'),
      lv('b', '7', Difficulty.basic),
      lv('c', '13'),
      lv('d', '14+'),
      lv('e', '13+'),
      lv('f', '15', Difficulty.reMaster),
      lv('g', '12+'),
      lv('h', '10'),
      lv('i', '3', Difficulty.basic),
      _chart('j', 14.1), // 沒給等級：從定數換算 14
    ];

    test('availableLevels：只看該難度、不重複、由低到高、不含全部', () {
      expect(availableLevels(charts, difficulties: {Difficulty.master}), [
        '10',
        '12+',
        '13',
        '13+',
        '14',
        '14+',
      ]);
      expect(availableLevels(charts, difficulties: {Difficulty.basic}), [
        '3',
        '7',
      ]);
      expect(availableLevels(charts, difficulties: {Difficulty.reMaster}), [
        '15',
      ]);
      expect(
        availableLevels(charts, difficulties: {Difficulty.advanced}),
        isEmpty,
      );
      expect(availableLevels(const []), isEmpty);
    });

    test('availableLevels：null 是全部難度', () {
      expect(availableLevels(charts), [
        '3',
        '7',
        '10',
        '12+',
        '13',
        '13+',
        '14',
        '14+',
        '15',
      ]);
    });

    test('availableLevels：結果不能改', () {
      expect(() => availableLevels(charts).add('1'), throwsUnsupportedError);
    });

    test('levelsStillAvailable：只留還有的等級，都沒有就是全部（空的）', () {
      expect(levelsStillAvailable({'13+', '14'}, ['13', '13+']), {'13+'});
      expect(levelsStillAvailable({'14'}, ['13', '13+']), isEmpty);
      expect(levelsStillAvailable(const {}, ['13']), isEmpty);
      expect(levelsStillAvailable({'13'}, const []), isEmpty);
    });

    test('多選：等級選項是選的難度的聯集，清單符合其中一個就留下', () {
      expect(
        availableLevels(
          charts,
          difficulties: {Difficulty.basic, Difficulty.reMaster},
        ),
        ['3', '7', '15'],
      );
      final l = buildSongList(
        charts,
        const {},
        difficulties: {Difficulty.basic, Difficulty.reMaster},
        levels: {'7', '15', '13'},
      );
      expect({for (final c in l.charts) c.level}, {'7', '15'});
    });

    test('availableLevels：宴的等級只有選宴時才列', () {
      final withUtage = [lv('u', '12?', Difficulty.utage), ...charts];
      expect(availableLevels(withUtage), availableLevels(charts));
      expect(availableLevels(withUtage, difficulties: {Difficulty.utage}), [
        '12?',
      ]);
      expect(
        availableLevels(
          withUtage,
          difficulties: {Difficulty.basic, Difficulty.utage},
        ),
        ['3', '7', '12?'],
      );
    });

    test('「全部」不篩等級：buildSongList 的 level null 包含每個等級', () {
      final l = buildSongList(
        charts,
        const {},
        difficulties: {Difficulty.master},
      );
      expect({
        for (final c in l.charts) c.level,
      }, availableLevels(charts, difficulties: {Difficulty.master}).toSet());
      expect(l.charts, hasLength(7));
    });
  });

  test('versionRows：同名的 PLUS 和原版同一列，PLUS 在前；沒對應的自己一列', () {
    ChartVersion v(int id, String name) => (id: id, name: name);
    final rows = versionRows([
      v(5, 'MAGiCAL'),
      v(4, 'CiRCLE PLUS'),
      v(3, 'CiRCLE'),
      v(2, 'FiNALE'),
      v(1, 'maimai PLUS'),
    ]);
    expect(
      [
        for (final row in rows) [for (final v in row) versionLabel(v.name)],
      ],
      [
        ['MAGiCAL'],
        ['CiRCLE+', 'CiRCLE'],
        ['FiNALE'],
        ['maimai+'],
      ],
    );
  });

  test('全部難度混著排：宴在定數排序永遠最後，Buddy 達成率除以 2 再比', () {
    Chart utage(String id, {bool buddy = false}) => Chart(
      id: id,
      title: id,
      type: ChartType.utage,
      difficulty: Difficulty.utage,
      constant: null,
      level: '13?',
      isNew: false,
      isBuddy: buddy,
    );
    final a = _chart('a', 12), b = _chart('b', 13), u = utage('u', buddy: true);
    List<String> ids(SongSort sort) => [
      for (final c in buildSongList(
        [u, a, b],
        {
          'a': BestRecord(chart: a, achievement: 100.5),
          'b': BestRecord(chart: b, achievement: 97),
          'u': BestRecord(chart: u, achievement: 198),
        },
        sort: sort,
      ).charts)
        c.id,
    ];
    expect(ids(SongSort.constantDesc), ['b', 'a', 'u']);
    expect(ids(SongSort.constantAsc), ['a', 'b', 'u']);
    expect(ids(SongSort.achievementDesc), ['a', 'u', 'b']);
  });
}
