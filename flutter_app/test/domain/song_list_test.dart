import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/mock.dart' as mock;
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/song_list.dart';

Chart _chart(
  String id,
  double constant, {
  String? title,
  Difficulty difficulty = Difficulty.master,
}) => Chart(
  id: id,
  title: title ?? id,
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
      expect(_ids(buildSongList(charts, records, level: '13+')), [
        'hi',
        'mid',
        'mid2',
        'exp',
      ]);
      expect(_ids(buildSongList(charts, records, level: '13')), ['low']);
      expect(_ids(buildSongList(charts, records, level: '12+')), isEmpty);
    });

    test('難度篩選', () {
      expect(
        _ids(buildSongList(charts, records, difficulty: Difficulty.expert)),
        ['exp'],
      );
      expect(
        _ids(buildSongList(charts, records, difficulty: Difficulty.master)),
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
        level: '13+',
        difficulty: Difficulty.master,
      );
      expect(_ids(l), ['hi', 'mid', 'mid2']);
    });

    test('隱藏未遊玩只影響清單，不影響分布', () {
      final l = buildSongList(
        charts,
        records,
        level: '13+',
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
        level: '13+',
        difficulty: Difficulty.master,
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
}
