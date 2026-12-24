import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating_trend.dart';

RatingSnapshot snap(DateTime at, int total, {int newTotal = 0}) =>
    RatingSnapshot(
      takenAt: at,
      total: total,
      newTotal: newTotal,
      oldTotal: total - newTotal,
    );

void main() {
  // 期間 90 天：2026-12-22 15:00 往前 → 開始是 2026-09-23 0:00。
  final now = DateTime(2026, 12, 22, 15);
  final start = DateTime(2026, 9, 23);
  double x(DateTime d) =>
      d.difference(start).inMicroseconds / Duration.microsecondsPerDay;

  group('sortSnapshots', () {
    test('依時間排序，同時間維持原順序', () {
      final t = DateTime(2026, 12, 1);
      final a = snap(t, 1);
      final b = snap(t, 2);
      final c = snap(t.subtract(const Duration(days: 1)), 3);
      expect(sortSnapshots([a, b, c]), [c, a, b]);
      expect(sortSnapshots([b, a, c]), [c, b, a]);
    });
  });

  group('buildRatingTrend', () {
    test('0 或 1 筆：null（空狀態）', () {
      expect(buildRatingTrend([], now: now), isNull);
      expect(buildRatingTrend([snap(now, 15000)], now: now), isNull);
    });

    test('期間開始前有快照：從 x=0 起跳、分數沒變的只留第一筆、延伸到現在', () {
      final d1 = DateTime(2026, 10, 1, 22);
      final d2 = DateTime(2026, 10, 5, 22);
      final d3 = DateTime(2026, 11, 2, 21);
      final d4 = DateTime(2026, 12, 20, 22);
      final trend = buildRatingTrend(
        // 故意打亂順序
        [
          snap(d3, 15030),
          snap(DateTime(2026, 8, 1), 14900),
          snap(DateTime(2026, 9, 1), 15000),
          snap(d1, 15000),
          snap(d2, 15010),
          snap(d4, 15030),
        ],
        now: now,
      )!;

      expect(trend.start, start);
      expect(trend.end, now);
      expect(trend.days, 90);
      expect(trend.maxX, closeTo(90.625, 1e-9));
      expect(trend.points, [
        TrendPoint(x: 0, total: 15000, at: start),
        // d1 也是 15000，併掉
        TrendPoint(x: x(d2), total: 15010, at: d2),
        TrendPoint(x: x(d3), total: 15030, at: d3),
        // 最新一筆分數沒變也留著（畫圓點）
        TrendPoint(x: x(d4), total: 15030, at: d4),
        TrendPoint(x: trend.maxX, total: 15030, at: now),
      ]);
      expect(trend.lastSnapshotX, x(d4));
      expect(trend.startTotal, 15000);
      expect(trend.endTotal, 15030);
      expect(trend.change, 30);
    });

    test('期間開始前沒有快照：線從第一筆開始，變化從第一筆算', () {
      final d1 = DateTime(2026, 11, 1, 22);
      final d2 = DateTime(2026, 12, 1, 22);
      final trend = buildRatingTrend([
        snap(d1, 15100),
        snap(d2, 15120),
      ], now: now)!;
      expect(trend.points.first.x, x(d1));
      expect(trend.points.first.total, 15100);
      expect(trend.startTotal, 15100);
      expect(trend.change, 20);
      expect(trend.points.last.x, trend.maxX);
    });

    test('全部都在期間開始前：水平線、變化 0、圓點在 x=0', () {
      final trend = buildRatingTrend([
        snap(DateTime(2026, 5, 1), 14000),
        snap(DateTime(2026, 6, 1), 14050),
      ], now: now)!;
      expect(trend.points.map((p) => p.total), [14050, 14050]);
      expect(trend.points.first.x, 0);
      expect(trend.lastSnapshotX, 0);
      expect(trend.change, 0);
      expect(trend.minY, 14040);
      expect(trend.maxY, 14060);
    });

    test('最新一筆比 now 還晚：期間結束用它，最後一點就是它', () {
      final later = now.add(const Duration(hours: 2));
      final trend = buildRatingTrend([
        snap(DateTime(2026, 12, 1), 15000),
        snap(later, 15004),
      ], now: now)!;
      expect(trend.end, later);
      expect(
        trend.points.last,
        TrendPoint(x: trend.maxX, total: 15004, at: later),
      );
      expect(trend.lastSnapshotX, trend.maxX);
    });

    test('自訂期間天數（30 天）', () {
      final trend = buildRatingTrend(
        [
          snap(DateTime(2026, 12, 10), 15000),
          snap(DateTime(2026, 12, 20), 15010),
        ],
        now: now,
        days: 30,
      )!;
      expect(trend.start, DateTime(2026, 11, 22));
      expect(trend.ticks, [const MonthTick(x: 9, label: '12月')]);
    });

    test('y 軸留白：上下各 15%，至少 5 分', () {
      final big = buildRatingTrend([
        snap(DateTime(2026, 10, 1), 15000),
        snap(DateTime(2026, 12, 1), 15100),
      ], now: now)!;
      expect(big.minY, 14985);
      expect(big.maxY, 15115);
      final small = buildRatingTrend([
        snap(DateTime(2026, 10, 1), 15000),
        snap(DateTime(2026, 12, 1), 15002),
      ], now: now)!;
      expect(small.minY, 14995);
      expect(small.maxY, 15007);
    });

    test('分數下降也照畫（例如換新版本）', () {
      final trend = buildRatingTrend([
        snap(DateTime(2026, 10, 1), 15200),
        snap(DateTime(2026, 12, 1), 15150),
      ], now: now)!;
      expect(trend.change, -50);
      expect(trend.points.map((p) => p.total), [15200, 15150, 15150]);
    });
  });

  test('選取保留起點和同分紀錄，差值包含前一期，排除補點', () {
    final same = snap(DateTime(2026, 10, 1), 120);
    final trend = buildRatingTrend([
      same,
      snap(start, 120),
      snap(DateTime(2026, 8), 100),
      snap(DateTime(2026, 11), 110),
    ], now: now)!;
    expect(trend.nearest(0)!.delta, 20);
    expect(trend.nearest(8 / trend.maxX)!.snapshot, same);
    expect(trend.nearest(8 / trend.maxX)!.delta, 0);
    expect(trend.nearest(1)!.delta, -10);
    final old = buildRatingTrend([same, same], now: now, days: 30)!;
    expect(old.nearest(0), isNull);
  });

  test('全部從第一筆當天開始，跨年刻度精簡且不重疊', () {
    final trend = buildRatingTrend(
      [snap(now, 200), snap(DateTime(2019, 3, 5, 10), 80)],
      now: now,
      days: null,
    )!;
    expect(trend.start, DateTime(2019, 3, 5));
    expect(trend.nearest(0)!.delta, isNull);
    expect(trend.change, 120);
    expect(trend.ticks.length, lessThanOrEqualTo(3));
    final labels = trend.labels(250, 78).toList();
    expect(labels.first.label, contains('2026/'));
    expect(labels.length, greaterThan(1));
    for (var i = 1; i < labels.length; i++) {
      expect(labels[i].left + 78, lessThanOrEqualTo(labels[i - 1].left));
    }
  });

  group('monthTicks', () {
    test('期間內每個月 1 日', () {
      expect(monthTicks(start, now), const [
        MonthTick(x: 8, label: '10月'),
        MonthTick(x: 39, label: '11月'),
        MonthTick(x: 69, label: '12月'),
      ]);
    });

    test('開始剛好是 1 日 0 點就包含它；跨年', () {
      expect(monthTicks(DateTime(2026, 12, 1), DateTime(2027, 2, 1)), const [
        MonthTick(x: 0, label: '12月'),
        MonthTick(x: 31, label: '1月'),
        MonthTick(x: 62, label: '2月'),
      ]);
    });
  });

  group('latestRatingChange', () {
    test('少於 2 筆或從沒變過：null', () {
      expect(latestRatingChange([]), isNull);
      expect(latestRatingChange([snap(now, 15000)]), isNull);
      expect(
        latestRatingChange([
          snap(DateTime(2026, 12, 1), 15000),
          snap(DateTime(2026, 12, 2), 15000),
        ]),
        isNull,
      );
    });

    test('跳過最近沒變的同步，回傳最後一次變動', () {
      final changedAt = DateTime(2026, 12, 19, 22);
      final change = latestRatingChange([
        snap(DateTime(2026, 12, 21, 22), 15192),
        snap(DateTime(2026, 12, 10, 22), 15180),
        snap(changedAt, 15192),
        snap(DateTime(2026, 12, 15, 22), 15188),
      ])!;
      expect(change.delta, 4);
      expect(change.at, changedAt);
    });

    test('下降是負的', () {
      final change = latestRatingChange([
        snap(DateTime(2026, 12, 1), 15200),
        snap(DateTime(2026, 12, 2), 15190),
      ])!;
      expect(change.delta, -10);
    });
  });

  test('formatSignedDelta、formatMonthDay', () {
    expect(formatSignedDelta(4), '+4');
    expect(formatSignedDelta(-3), '-3');
    expect(formatSignedDelta(0), '±0');
    expect(formatMonthDay(DateTime(2026, 12, 19, 23)), '12/19');
    expect(formatMonthDay(DateTime(2027, 1, 5)), '1/5');
  });
}
