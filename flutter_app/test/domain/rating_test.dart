import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/song_list.dart';

Chart _chart(String id, double constant, {bool isNew = false}) => Chart(
  id: id,
  title: 'Song $id',
  type: ChartType.dx,
  difficulty: Difficulty.master,
  constant: constant,
  isNew: isNew,
);

void main() {
  group('DX Score 星數', () {
    for (final (percent, stars) in [
      (85, 1),
      (90, 2),
      (93, 3),
      (95, 4),
      (97, 5),
    ]) {
      test('$percent% 的門檻下、門檻上與剛超過', () {
        expect(dxScoreStars(percent - 1, 100), stars - 1);
        expect(dxScoreStars(percent, 100), stars);
        expect(dxScoreStars(percent + 1, 100), stars);
      });
    }

    test('分數門檻不是整數時不進位', () {
      expect(dxScoreStars(2674, 3147), 0);
      expect(dxScoreStars(2675, 3147), 1);
    });

    test('上限未知或不大於零時沒有星數', () {
      for (final max in [null, 0, -1]) {
        expect(dxScoreStars(2690, max), isNull);
      }
    });
  });

  test('宴不影響 B50，Buddy 評價用合計的一半無條件捨去', () {
    const chart = Chart(
      id: '宴',
      title: '宴',
      type: ChartType.utage,
      difficulty: Difficulty.utage,
      constant: null,
      isNew: false,
      isBuddy: true,
      level: '13?',
    );
    final normal = BestRecord(chart: _chart('A', 13), achievement: 100);
    for (final (ach, rank) in [
      (200.9999, 'SSS'),
      (201.0, 'SSS+'),
      (201.5, 'SSS+'),
      (197.5, 'S+'),
    ]) {
      final r = BestRecord(chart: chart, achievement: ach, combo: ComboMark.ap);
      expect(rate(r).rank, rank);
      expect(rankBucketOf(r).label, rank);
      expect(rate(r).rating, 0);
      final b = computeB50([normal, r]);
      expect(b.total, computeB50([normal]).total);
      expect(b.old.single.chart, normal.chart);
      expect(b.fresh, isEmpty);
    }
    expect(compareLevels('12?', '12+?'), isNegative);
    expect(compareLevels('12+?', '13?'), isNegative);
  });
  group('chartRating', () {
    // 使用者截圖驗證過的成績（Expo 版 rating.ts 同一組）
    const cases = <(double, double, int)>[
      (13.9, 100.5113, 312),
      (13.8, 100.6338, 310),
      (13.7, 100.7526, 308),
      (13.6, 100.3012, 294),
      (13.8, 99.7731, 290),
      (14.0, 100.0, 302),
      (13.0, 97.0, 252),
    ];
    for (final (constant, ach, expected) in cases) {
      test('$constant @ $ach% → $expected', () {
        expect(chartRating(constant, ach), expected);
      });
    }

    test('達成率超過 100.5 以 100.5 計', () {
      expect(chartRating(14.0, 101.0), chartRating(14.0, 100.5));
    });

    test('D 評價為 0', () {
      expect(chartRating(14.0, 40.0), 0);
    });
  });

  group('rankOf', () {
    test('各評價門檻', () {
      expect(rankOf(100.5), 'SSS+');
      expect(rankOf(100.4999), 'SSS');
      expect(rankOf(100.0), 'SSS');
      expect(rankOf(99.9999), 'SS+');
      expect(rankOf(99.5), 'SS+');
      expect(rankOf(99.0), 'SS');
      expect(rankOf(98.0), 'S+');
      expect(rankOf(97.0), 'S');
      expect(rankOf(96.9999), 'AAA');
      expect(rankOf(80.0), 'A');
      expect(rankOf(49.9999), 'D');
    });
  });

  group('levelLabel', () {
    test('13.6 → 13+', () => expect(levelLabel(13.6), '13+'));
    test('13.5 → 13', () => expect(levelLabel(13.5), '13'));
    test('12.9 → 12+', () => expect(levelLabel(12.9), '12+'));
    test('14.0 → 14', () => expect(levelLabel(14.0), '14'));
  });

  group('computeB50', () {
    test('舊曲取前 35、新曲取前 15，依 rating 由高到低', () {
      // 40 首舊曲：定數 10.0..13.9；20 首新曲：定數 12.0..13.9
      final records = <BestRecord>[
        for (var i = 0; i < 40; i++)
          BestRecord(chart: _chart('o$i', 10.0 + i / 10), achievement: 100.5),
        for (var i = 0; i < 20; i++)
          BestRecord(
            chart: _chart('n$i', 12.0 + i / 10, isNew: true),
            achievement: 100.5,
          ),
      ];

      final b50 = computeB50(records);

      expect(b50.old, hasLength(35));
      expect(b50.fresh, hasLength(15));
      expect(b50.old.every((r) => !r.chart.isNew), isTrue);
      expect(b50.fresh.every((r) => r.chart.isNew), isTrue);

      // 最低的 5 首舊曲（o0..o4）和 5 首新曲（n0..n4）被淘汰
      expect(b50.old.first.chart.id, 'o39');
      expect(b50.old.last.chart.id, 'o5');
      expect(b50.fresh.first.chart.id, 'n19');
      expect(b50.fresh.last.chart.id, 'n5');

      for (final list in [b50.old, b50.fresh]) {
        for (var i = 1; i < list.length; i++) {
          expect(list[i - 1].rating, greaterThanOrEqualTo(list[i].rating));
        }
      }

      final oldSum = b50.old.fold<int>(0, (s, r) => s + r.rating);
      final newSum = b50.fresh.fold<int>(0, (s, r) => s + r.rating);
      expect(b50.oldTotal, oldSum);
      expect(b50.newTotal, newSum);
      expect(b50.total, oldSum + newSum);
    });

    test('同 rating 時達成率高的在前，再同則維持輸入順序', () {
      final records = [
        BestRecord(chart: _chart('a', 13.0), achievement: 97.0),
        BestRecord(chart: _chart('b', 13.0), achievement: 97.0),
        BestRecord(chart: _chart('c', 13.0), achievement: 97.0001),
      ];
      final ids = computeB50(records).old.map((r) => r.chart.id).toList();
      expect(chartRating(13.0, 97.0), chartRating(13.0, 97.0001));
      expect(ids, ['c', 'a', 'b']);
    });

    test('不足 35／15 首時全部列入', () {
      final b50 = computeB50([
        BestRecord(chart: _chart('x', 13.9), achievement: 100.5113),
        BestRecord(
          chart: _chart('y', 13.8, isNew: true),
          achievement: 100.6338,
        ),
      ]);
      expect(b50.old, hasLength(1));
      expect(b50.fresh, hasLength(1));
      expect(b50.total, 312 + 310);
    });

    test('RatedRecord 帶有 rank 與 combo', () {
      final r = rate(
        BestRecord(
          chart: _chart('x', 13.9),
          achievement: 100.5113,
          combo: ComboMark.apPlus,
        ),
      );
      expect(r.rating, 312);
      expect(r.rank, 'SSS+');
      expect(r.combo, ComboMark.apPlus);
    });
  });

  group('沒有定數的譜面（暫定）', () {
    Chart estimated(String level, {bool isNew = false}) => Chart(
      id: 'e$level',
      title: 'Estimated $level',
      type: ChartType.std,
      difficulty: Difficulty.master,
      constant: null,
      level: level,
      isNew: isNew,
    );

    test('estimatedConstant：等級範圍的下限，認不得是 0', () {
      expect(estimatedConstant('13'), 13.0);
      expect(estimatedConstant('13+'), 13.6);
      expect(estimatedConstant('6'), 6.0);
      expect(estimatedConstant('14+'), 14.6);
      expect(estimatedConstant(' 12+ '), 12.6);
      expect(estimatedConstant('?'), 0);
      expect(estimatedConstant('12?'), 0);
      expect(estimatedConstant(''), 0);
    });

    test('Chart：有定數照用；沒有定數用等級換算、標暫定、顯示等級', () {
      final known = _chart('k', 13.7);
      expect(known.isConstantEstimated, isFalse);
      expect(known.ratingConstant, 13.7);
      expect(known.constantLabel, '13.7');
      // 沒給 level 時從定數換算
      expect(known.level, '13+');

      final e = estimated('13+');
      expect(e.isConstantEstimated, isTrue);
      expect(e.ratingConstant, 13.6);
      expect(e.constantLabel, '13+');
      expect(e.level, '13+');
    });

    test('level 用資料給的值，不從定數反推（國際版等級和日版不同的譜面）', () {
      const c = Chart(
        id: 'x',
        title: 'x',
        type: ChartType.dx,
        difficulty: Difficulty.master,
        constant: 12.7,
        level: '12+',
        isNew: false,
      );
      expect(c.level, '12+');
      const d = Chart(
        id: 'y',
        title: 'y',
        type: ChartType.dx,
        difficulty: Difficulty.advanced,
        constant: null,
        isNew: false,
      );
      expect(d.level, '?');
      expect(d.ratingConstant, 0);
    });

    test('rating 用等級換算的定數算，跟同定數的譜面一樣', () {
      final r = rate(BestRecord(chart: estimated('13+'), achievement: 100.5));
      expect(r.rating, chartRating(13.6, 100.5));
      expect(
        r.rating,
        rate(BestRecord(chart: _chart('k', 13.6), achievement: 100.5)).rating,
      );
    });

    test('computeB50 會把暫定的譜面排進去（舊曲、新曲都是）', () {
      final b50 = computeB50([
        BestRecord(chart: _chart('a', 13.0), achievement: 100.5),
        BestRecord(chart: estimated('13+'), achievement: 100.5),
        BestRecord(chart: estimated('12', isNew: true), achievement: 100.0),
      ]);
      expect([for (final r in b50.old) r.chart.id], ['e13+', 'a']);
      expect(b50.fresh.single.chart.id, 'e12');
      expect(b50.fresh.single.rating, chartRating(12.0, 100.0));
      expect(
        b50.total,
        chartRating(13.6, 100.5) +
            chartRating(13.0, 100.5) +
            chartRating(12.0, 100.0),
      );
    });
  });
}
