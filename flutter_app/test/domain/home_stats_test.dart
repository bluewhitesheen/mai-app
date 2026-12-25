import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/heatmap.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/play.dart';

Chart _chart(String id) => Chart(
  id: id,
  title: id,
  type: ChartType.dx,
  difficulty: Difficulty.master,
  constant: 13.0,
  isNew: false,
);

Play _playAt(DateTime t) =>
    Play(playedAt: t, chart: _chart('c'), achievement: 99.0);

List<Play> _plays(DateTime day, int n) => [
  for (var i = 0; i < n; i++) _playAt(day.add(Duration(hours: 20, minutes: i))),
];

void main() {
  group('dates', () {
    final now = DateTime(2026, 12, 22, 0, 30);

    test('relativeDayLabel 用日曆日，不是 24 小時', () {
      expect(relativeDayLabel(DateTime(2026, 12, 22, 0, 1), now: now), '今天');
      // 不到 24 小時前，但已經是前一天
      expect(relativeDayLabel(DateTime(2026, 12, 21, 23, 59), now: now), '昨天');
      expect(relativeDayLabel(DateTime(2026, 12, 19, 12), now: now), '3天前');
      // 跨月、跨年
      expect(
        relativeDayLabel(DateTime(2026, 11, 30), now: DateTime(2026, 12, 1)),
        '昨天',
      );
      expect(
        relativeDayLabel(DateTime(2025, 12, 31), now: DateTime(2026, 1, 2)),
        '前天',
      );
      // 未來的時間當作今天
      expect(relativeDayLabel(DateTime(2026, 12, 23), now: now), '今天');
    });

    test('hhmm 補零', () {
      expect(hhmm(DateTime(2026, 1, 2, 3, 4)), '03:04');
      expect(hhmm(DateTime(2026, 1, 2, 21, 33)), '21:33');
    });

    test('dateOnly、calendarDaysBetween', () {
      expect(dateOnly(DateTime(2026, 3, 8, 23, 59)), DateTime(2026, 3, 8));
      expect(
        calendarDaysBetween(DateTime(2026, 2, 27), DateTime(2026, 3, 1)),
        2,
      );
      expect(
        calendarDaysBetween(DateTime(2026, 3, 1), DateTime(2026, 2, 27)),
        -2,
      );
    });
  });

  group('heatmap', () {
    test('heatLevelForCount 的門檻和原型一樣', () {
      final levels = {0: 0, 1: 1, 5: 1, 6: 2, 8: 2, 9: 3, 11: 3, 12: 4, 40: 4};
      levels.forEach((count, level) {
        expect(heatLevelForCount(count), level, reason: '$count 首');
      });
    });

    test('dailyPlayCounts 依當地日期分組', () {
      final counts = dailyPlayCounts([
        _playAt(DateTime(2026, 12, 20, 23, 59)),
        _playAt(DateTime(2026, 12, 20, 0, 0)),
        _playAt(DateTime(2026, 12, 21, 0, 0)),
      ]);
      expect(counts, {DateTime(2026, 12, 20): 2, DateTime(2026, 12, 21): 1});
    });

    test('上個月和這個月，今天之後是 -1', () {
      final map = buildHeatmap([
        ..._plays(DateTime(2026, 12, 22), 3), // 今天 → 1
        ..._plays(DateTime(2026, 12, 1), 12), // → 4
        ..._plays(DateTime(2026, 11, 30), 7), // → 2
        ..._plays(DateTime(2026, 10, 31), 9), // 超出範圍，忽略
      ], today: DateTime(2026, 12, 22, 15));
      expect(map.todayCount, 3);
      final [nov, dec] = map.months;
      expect((nov.year, nov.month, nov.levels.length), (2026, 11, 30));
      expect((dec.year, dec.month, dec.levels.length), (2026, 12, 31));
      // 2026-11-01 是週日，12-01 是週二
      expect((nov.leadingBlanks, dec.leadingBlanks), (0, 2));
      expect(nov.levels, [...List.filled(29, 0), 2]);
      expect(dec.levels, [4, ...List.filled(20, 0), 1, ...List.filled(9, -1)]);
    });

    test('一月往前是去年十二月，閏年二月有 29 天', () {
      final jan = buildHeatmap(const [], today: DateTime(2027, 1, 31));
      expect(jan.months.map((m) => (m.year, m.month)), [(2026, 12), (2027, 1)]);
      expect(jan.months.last.levels, isNot(contains(-1)));
      final mar = buildHeatmap(const [], today: DateTime(2028, 3, 31));
      expect(mar.months.first.levels, hasLength(29));
    });
  });
}
