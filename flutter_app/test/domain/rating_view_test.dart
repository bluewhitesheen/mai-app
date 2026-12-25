import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_view.dart';

import '../support/mock_data.dart' as mock;

BestRecord _rec(
  String id,
  double constant,
  double achievement, {
  bool isNew = false,
}) => BestRecord(
  chart: Chart(
    id: id,
    title: id,
    type: ChartType.dx,
    difficulty: Difficulty.master,
    constant: constant,
    isNew: isNew,
  ),
  achievement: achievement,
);

RatedRecord _rated(String id, double constant, double achievement) =>
    rate(_rec(id, constant, achievement));

void main() {
  test('分區小計依實際首數計算，推算值最後才捨入', () {
    expect(formatB50Subtotal(4443, 15), '總和 4443，平均 296.20 (~14810)');
    expect(formatB50Subtotal(10562, 35), '總和 10562，平均 301.77 (~15089)');
    expect(formatB50Subtotal(301, 8), '總和 301，平均 37.63 (~1881)');
    expect(formatB50Subtotal(1, 4), '總和 1，平均 0.25 (~13)');
    expect(formatB50Subtotal(0, 0), '-');
  });

  group('b50Section', () {
    final b50 = computeB50(mock.bestRecords);

    test('舊曲／新曲直接對應 B35／B15 與小計', () {
      final old = b50Section(b50, B50Section.old);
      expect(old.rows, b50.old);
      expect(old.total, b50.oldTotal);
      expect(old.floor, b50.old.last.rating);

      final fresh = b50Section(b50, B50Section.fresh);
      expect(fresh.rows, b50.fresh);
      expect(fresh.total, b50.newTotal);
      expect(fresh.floor, b50.fresh.last.rating);
    });

    test('全部：舊曲＋新曲依 rating 由高到低，合計是總分', () {
      final all = b50Section(b50, B50Section.all);
      expect(all.rows, hasLength(b50.old.length + b50.fresh.length));
      expect(all.rows.toSet(), {...b50.old, ...b50.fresh});
      for (var i = 1; i < all.rows.length; i++) {
        expect(
          all.rows[i - 1].rating,
          greaterThanOrEqualTo(all.rows[i].rating),
        );
      }
      expect(all.total, b50.total);
      expect(all.floor, all.rows.last.rating);
    });

    test('全部：同分時舊曲在前、各自維持原順序（穩定排序）', () {
      // 同定數同達成率 → 同分
      final b = computeB50([
        _rec('n1', 13.0, 100.0, isNew: true),
        _rec('o1', 13.0, 100.0),
        _rec('n2', 13.0, 100.0, isNew: true),
        _rec('o2', 13.0, 100.0),
        _rec('top', 14.0, 100.0, isNew: true),
      ]);
      final ids = [
        for (final r in b50Section(b, B50Section.all).rows) r.chart.id,
      ];
      expect(ids, ['top', 'o1', 'o2', 'n1', 'n2']);
    });

    test('沒有成績：清單空、合計 0、底分 null', () {
      final empty = computeB50(const []);
      for (final s in B50Section.values) {
        final v = b50Section(empty, s);
        expect(v.rows, isEmpty);
        expect(v.total, 0);
        expect(v.floor, isNull);
      }
    });
  });

  group('ratingGain', () {
    test('打到 SSS+ 增加的分數 = SSS+ 的 rating − 目前 rating', () {
      // 13.8, 99.7731 → 290；13.8 SSS+ → 310
      final r = _rated('a', 13.8, 99.7731);
      expect(r.rating, 290);
      expect(ratingGain(r), 310 - 290);
      // 13.6, 100.3012 → 294；13.6 SSS+ → 306
      expect(ratingGain(_rated('b', 13.6, 100.3012)), 306 - 294);
    });

    test('已經 SSS+（剛好 100.5 或更高）是 0', () {
      expect(ratingGain(_rated('a', 13.9, 100.5)), 0);
      expect(ratingGain(_rated('b', 13.9, 100.5113)), 0);
      expect(ratingGain(_rated('c', 13.9, 101.0)), 0);
    });

    test('100.4999%（SSS 的最高係數）只差一點', () {
      final r = _rated('a', 13.9, 100.4999);
      expect(r.rank, 'SSS');
      expect(ratingGain(r), chartRating(13.9, 100.5) - r.rating);
      expect(ratingGain(r), greaterThan(0));
    });

    test('可以指定別的目標達成率', () {
      final r = _rated('a', 13.0, 99.0); // SS
      expect(ratingGain(r, target: 100.0), chartRating(13.0, 100.0) - r.rating);
      expect(ratingGain(r, target: 98.0), 0); // 目標比現在低
    });
  });

  group('suggestImprovements', () {
    test('只推薦還沒 SSS+ 的，依增加分數由多到少取前 3', () {
      final b = computeB50([
        _rec('sssp', 14.0, 100.6), // 已經 SSS+，不推薦
        _rec('edge', 14.0, 100.5), // 剛好 SSS+，不推薦
        _rec('s', 13.0, 97.0), // 252 → 292，+40
        _rec('sss', 13.5, 100.0), // 291 → 303，+12
        _rec('ss', 13.5, 99.2), // 278 → 303，+25
        _rec('aaa', 12.0, 95.0, isNew: true), // 191 → 270，+79
      ]);
      final s = suggestImprovements(b);
      expect([for (final x in s) x.record.chart.id], ['aaa', 's', 'ss']);
      expect([for (final x in s) x.gain], [79, 40, 25]);
      for (final x in s) {
        expect(x.targetAchievement, sssPlusAchievement);
        expect(x.targetRank, 'SSS+');
        expect(
          x.gain,
          chartRating(x.record.chart.ratingConstant, 100.5) - x.record.rating,
        );
      }
    });

    test('limit 可調；候選不足就全列', () {
      final b = computeB50([
        _rec('a', 13.0, 99.0),
        _rec('b', 13.0, 98.0),
        _rec('c', 13.0, 100.5),
      ]);
      expect(suggestImprovements(b, limit: 1), hasLength(1));
      expect(suggestImprovements(b), hasLength(2));
    });

    test('同分時舊曲在前，再依 B50 名次', () {
      final b = computeB50([
        _rec('new', 13.0, 99.0, isNew: true),
        _rec('old2', 13.0, 99.0),
        _rec('old1', 13.0, 99.0),
      ]);
      expect(
        [for (final x in suggestImprovements(b)) x.record.chart.id],
        ['old2', 'old1', 'new'],
      );
    });

    test('全部 SSS+ 或沒有成績：空清單', () {
      expect(
        suggestImprovements(
          computeB50([_rec('a', 13.0, 100.5), _rec('b', 14.0, 101.0)]),
        ),
        isEmpty,
      );
      expect(suggestImprovements(computeB50(const [])), isEmpty);
    });

    test('增加 0 分的不推薦（定數 1.0、100.4999% 換算後沒差）', () {
      final r = _rated('low', 1.0, 100.4999);
      expect(r.rating, chartRating(1.0, 100.5));
      expect(
        suggestImprovements(computeB50([_rec('low', 1.0, 100.4999)])),
        isEmpty,
      );
    });

    test('只看 B50 裡的譜面：B35 外的舊曲不推薦', () {
      final records = [
        for (var i = 0; i < 35; i++) _rec('in$i', 14.0, 100.5),
        _rec('out', 12.0, 90.0), // 第 36 首，不在 B35
      ];
      expect(suggestImprovements(computeB50(records)), isEmpty);
    });

    test('假資料：前 3 名都還沒 SSS+，分數由多到少', () {
      final s = suggestImprovements(computeB50(mock.bestRecords));
      expect(s, hasLength(3));
      for (var i = 0; i < s.length; i++) {
        expect(s[i].record.achievement, lessThan(100.5));
        if (i > 0) expect(s[i - 1].gain, greaterThanOrEqualTo(s[i].gain));
      }
    });
  });

  group('formatAchievementFloor', () {
    test('無條件捨去到兩位', () {
      expect(formatAchievementFloor(99.7731), '99.77');
      expect(formatAchievementFloor(100.3012), '100.30');
      expect(formatAchievementFloor(100.4999), '100.49');
      expect(formatAchievementFloor(100.5), '100.50');
      expect(formatAchievementFloor(97.0), '97.00');
      expect(formatAchievementFloor(99.99), '99.99');
    });

    test('其他位數', () {
      expect(formatAchievementFloor(100.5113, digits: 4), '100.5113');
      expect(formatAchievementFloor(100.5113, digits: 1), '100.5');
      expect(formatAchievementFloor(99.96, digits: 0), '99');
    });
  });
}
