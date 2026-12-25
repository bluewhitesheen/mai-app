import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_trend.dart';
import 'package:mai_app/domain/history.dart';
import 'package:mai_app/domain/play.dart';

import 'mock_data.dart';

void main() {
  test('譜面與最佳成績的數量、對應', () {
    expect(charts, hasLength(21));
    expect(charts.map((c) => c.id).toSet(), hasLength(21));
    expect(charts.where((c) => c.isNew), hasLength(6));
    expect(bestRecords, hasLength(20));
    expect(recordByChartId.containsKey('c5'), isFalse); // CHAOS 未遊玩
    final first = recordByChartId['c0']!;
    expect(first.chart.title, 'マツヨイナイトバグ');
    expect(first.achievement, 100.5113);
    expect(first.combo, ComboMark.fc);
    expect(recordByChartId['c14']!.combo, ComboMark.ap);
  });

  test('B50 可以算', () {
    final b50 = computeB50(bestRecords);
    expect(b50.old, hasLength(14));
    expect(b50.fresh, hasLength(6));
    expect(b50.total, greaterThan(0));
  });

  test('假遊玩紀錄和原型（JS 版）用同一個亂數序列', () {
    // 期望值是用同樣的演算法在 Node 跑出來的（今天 = 2026-12-22）。
    final now = DateTime(2026, 12, 22, 15);
    final today = DateTime(2026, 12, 22);
    final ps = buildMockPlays(now);
    int minutes(Play p) => p.playedAt.difference(today).inMinutes;

    expect(ps, hasLength(138));
    expect(ps.where((p) => p.isNewBest), hasLength(21));
    expect(minutes(ps[0]), -85226);
    expect(ps[0].chart!.id, 'c7');
    expect(ps[0].achievement, closeTo(96.120620, 1e-6));
    expect(ps[1].chart!.id, 'c18');
    expect(ps[1].isNewBest, isTrue);
    expect(minutes(ps.last), -1646);
    expect(ps.last.chart!.id, 'c5');

    // 同一天跑兩次結果一樣
    expect(
      buildMockPlays(now).map((p) => p.achievement),
      ps.map((p) => p.achievement),
    );
    // 都在今天之前，能切出遊玩日
    expect(ps.every((p) => p.playedAt.isBefore(today)), isTrue);
    expect(groupPlayDays(ps, startHour: 0), isNotEmpty);
  });

  test('player', () {
    expect(player.name, 'NIGHTOWL');
    expect(player.officialRating, computeB50(bestRecords).total);
    expect(ratingSnapshots.last.takenAt.isBefore(DateTime.now()), isTrue);
  });

  test('假 rating snapshot：固定 seed、最新一筆等於 B50、只漲不跌', () {
    final now = DateTime(2026, 12, 22, 15);
    final ss = buildMockRatingSnapshots(now);
    final b50 = computeB50(bestRecords);

    // 用固定日期跑出來的值，改演算法或 seed 會變
    expect(ss, hasLength(38));
    expect(ss.first.takenAt, DateTime(2026, 8, 24, 21));
    expect(ss.first.total, 5721);
    expect(ss.last.takenAt, now.subtract(const Duration(hours: 3)));
    expect(ss.last.total, b50.total);
    expect(ss.last.oldTotal, b50.oldTotal);
    expect(ss.last.newTotal, b50.newTotal);

    // 同一個 now 跑兩次一樣
    expect(
      buildMockRatingSnapshots(now).map((s) => (s.takenAt, s.total)),
      ss.map((s) => (s.takenAt, s.total)),
    );
    for (final (i, s) in ss.indexed) {
      expect(s.total, s.oldTotal + s.newTotal);
      expect(s.officialRating, s.total);
      if (i == 0) continue;
      expect(s.takenAt.isAfter(ss[i - 1].takenAt), isTrue);
      expect(s.oldTotal, greaterThanOrEqualTo(ss[i - 1].oldTotal));
      expect(s.newTotal, greaterThanOrEqualTo(ss[i - 1].newTotal));
    }

    // 畫得出走勢、有「最近 +N」
    final trend = buildRatingTrend(ss, now: now)!;
    expect(trend.change, 68);
    expect(latestRatingChange(ss)!.delta, 2);
  });

  test('ratingSnapshots 最新一筆等於假成績的 B50', () {
    expect(ratingSnapshots.last.total, computeB50(bestRecords).total);
  });
}
