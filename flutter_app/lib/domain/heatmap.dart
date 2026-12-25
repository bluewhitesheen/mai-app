/// 首頁「每日遊玩」熱力圖：每天玩幾首 → 0..4 級，排成上個月和這個月的月曆。
library;

import 'dates.dart';
import 'play.dart';

/// 一天玩 [count] 首 → 熱力等級 0..4：0、1–5、6–8、9–11、12 以上。
int heatLevelForCount(int count) {
  if (count <= 0) return 0;
  if (count < 6) return 1;
  if (count < 9) return 2;
  if (count < 12) return 3;
  return 4;
}

/// 每個遊玩日玩了幾首。
Map<DateTime, int> dailyPlayCounts(Iterable<Play> plays, {int startHour = 0}) {
  final counts = <DateTime, int>{};
  for (final p in plays) {
    final day = playDay(p.playedAt, startHour);
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}

/// 一個月的月曆。
class HeatmapMonth {
  const HeatmapMonth({
    required this.year,
    required this.month,
    required this.levels,
  });

  final int year;
  final int month;

  /// 每天一格，`levels[日 - 1]`。0..4 是熱力等級；-1 是還沒到的日子。
  final List<int> levels;

  /// 1 號之前要空幾格（週日開始）。
  int get leadingBlanks => DateTime(year, month).weekday % 7;
}

class Heatmap {
  const Heatmap({required this.todayCount, required this.months});

  final int todayCount;

  /// 上個月、這個月。
  final List<HeatmapMonth> months;
}

/// [today] 所在的月份和前一個月。
Heatmap buildHeatmap(
  Iterable<Play> plays, {
  required DateTime today,
  int startHour = 0,
}) {
  final counts = dailyPlayCounts(plays, startHour: startHour);
  final t = playDay(today, startHour);
  HeatmapMonth monthOf(DateTime first) => HeatmapMonth(
    year: first.year,
    month: first.month,
    levels: List.unmodifiable([
      // 下個月的第 0 天就是這個月的最後一天。
      for (var d = 1; d <= DateTime(first.year, first.month + 1, 0).day; d++)
        switch (DateTime(first.year, first.month, d)) {
          final date when date.isAfter(t) => -1,
          final date => heatLevelForCount(counts[date] ?? 0),
        },
    ]),
  );
  return Heatmap(
    todayCount: counts[t] ?? 0,
    months: List.unmodifiable([
      monthOf(DateTime(t.year, t.month - 1)),
      monthOf(DateTime(t.year, t.month)),
    ]),
  );
}
