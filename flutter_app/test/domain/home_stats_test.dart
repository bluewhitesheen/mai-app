import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/completion.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/heatmap.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/sessions.dart';

Chart _chart(String id, {Difficulty difficulty = Difficulty.master}) => Chart(
  id: id,
  title: id,
  type: ChartType.dx,
  difficulty: difficulty,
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
      expect(relativeDayLabel(DateTime(2026, 12, 19, 12), now: now), '3 天前');
      // 跨月、跨年
      expect(
        relativeDayLabel(DateTime(2026, 11, 30), now: DateTime(2026, 12, 1)),
        '昨天',
      );
      expect(
        relativeDayLabel(DateTime(2025, 12, 31), now: DateTime(2026, 1, 2)),
        '2 天前',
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

    test('最後一欄是今天所在的週，週日開始，今天之後是 -1', () {
      // 2026-12-22 是週二
      final today = DateTime(2026, 12, 22, 15);
      final plays = [
        ..._plays(DateTime(2026, 12, 22), 3), // 今天 → 1
        ..._plays(DateTime(2026, 12, 20), 12), // 週日 → 4
        ..._plays(DateTime(2026, 12, 19), 7), // 上週六 → 2
        ..._plays(DateTime(2026, 8, 1), 9), // 超出範圍，忽略
      ];
      final map = buildHeatmap(plays, today: today);

      expect(map.weeks, 17);
      expect(map.levels.every((w) => w.length == 7), isTrue);
      // 第一格是 16 週前的週日
      expect(map.start, DateTime(2026, 8, 30));
      expect(map.start.weekday, DateTime.sunday);

      final last = map.levels.last;
      expect(last, [4, 0, 1, -1, -1, -1, -1]);
      expect(map.levels[15][6], 2);
      // 前面的週沒有 -1
      expect(map.levels.take(16).expand((w) => w).contains(-1), isFalse);
    });

    test('今天是週六時最後一欄是滿的', () {
      final map = buildHeatmap(
        const [],
        today: DateTime(2026, 12, 26),
        weeks: 2,
      );
      expect(map.levels, [
        [0, 0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 0, 0],
      ]);
      expect(map.start, DateTime(2026, 12, 13));
    });

    test('monthStarts 標出含 1 號的週', () {
      final map = buildHeatmap(const [], today: DateTime(2026, 12, 22));
      // 2026-08-30 起 17 週：9/1、10/1、11/1、12/1
      expect(map.monthStarts, [
        (week: 0, month: 9),
        (week: 4, month: 10),
        (week: 9, month: 11),
        (week: 13, month: 12),
      ]);
    });

    test('未來的 1 號不算', () {
      // 2026-12-29（週二）：最後一欄含 2027-01-01（週五），但還沒到
      final map = buildHeatmap(
        const [],
        today: DateTime(2026, 12, 29),
        weeks: 1,
      );
      expect(map.monthStarts, isEmpty);
    });
  });

  group('completion', () {
    final charts = [
      _chart('a'),
      _chart('b'),
      _chart('c'),
      _chart('d'),
      _chart('e', difficulty: Difficulty.expert),
    ];
    final records = [
      BestRecord(chart: charts[0], achievement: 100.5, combo: ComboMark.apPlus),
      BestRecord(chart: charts[1], achievement: 100.0, combo: ComboMark.ap),
      BestRecord(
        chart: charts[2],
        achievement: 99.9999,
        combo: ComboMark.fcPlus,
      ),
      BestRecord(chart: charts[4], achievement: 100.8, combo: ComboMark.fc),
    ];

    test('AP 以上：AP、AP+ 算，FC+ 不算；分母是有成績的譜面', () {
      final c = apCompletion(records);
      expect((c.value, c.total), (2, 4));
      expect(c.ratio, 0.5);
    });

    test('SSS 以上只算指定難度，分母含沒玩過的譜面', () {
      final c = sssCompletion(charts, records);
      // MASTER 有 a b c d 四首；a、b 是 SSS 以上，c 是 SS+
      expect((c.value, c.total), (2, 4));
      final expert = sssCompletion(
        charts,
        records,
        difficulty: Difficulty.expert,
      );
      expect((expert.value, expert.total), (1, 1));
    });

    test('isSssOrAbove 的邊界', () {
      expect(isSssOrAbove(100.0), isTrue);
      expect(isSssOrAbove(99.9999), isFalse);
    });

    test('total 為 0 時 ratio 是 0', () {
      expect(const Completion(0, 0).ratio, 0);
      expect(apCompletion(const []).ratio, 0);
    });
  });
}
