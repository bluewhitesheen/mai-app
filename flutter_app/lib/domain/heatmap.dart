/// 首頁「每日遊玩」熱力圖：每天玩幾首 → 0..4 級，排成「週 × 星期」的格子。
/// 從原型 `app/src/app/(tabs)/index.tsx` 的 `heat` 計算移植。
library;

import 'dates.dart';
import 'sessions.dart';

/// 預設顯示幾週（原型的 `WEEKS`）。
const int defaultHeatmapWeeks = 17;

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

class Heatmap {
  const Heatmap({
    required this.start,
    required this.todayCount,
    required this.levels,
    required this.monthStarts,
  });

  final int todayCount;

  /// 第一格（第 0 週的週日）。
  final DateTime start;

  /// `levels[週][星期]`，星期 0 = 週日 … 6 = 週六。
  /// 0..4 是熱力等級；-1 是還沒到的日子（今天之後），畫成空白。
  final List<List<int>> levels;

  /// 有某月 1 號的週：(週索引, 月份 1..12)，由舊到新。用來在下面標月份。
  final List<({int week, int month})> monthStarts;

  int get weeks => levels.length;
}

/// 以 [today] 所在的那一週為最後一欄，往回排 [weeks] 週，每週從週日開始。
Heatmap buildHeatmap(
  Iterable<Play> plays, {
  required DateTime today,
  int startHour = 0,
  int weeks = defaultHeatmapWeeks,
}) {
  final counts = dailyPlayCounts(plays, startHour: startHour);
  final t = playDay(today, startHour);
  // DateTime.weekday：週一 = 1 … 週日 = 7；換成週日 = 0。
  final dow = t.weekday % 7;
  // 用年月日相加（DateTime 會自動進位），不用固定 24 小時，避開夏令時間。
  DateTime dayAt(int offset) =>
      DateTime(t.year, t.month, t.day - dow - (weeks - 1) * 7 + offset);

  final levels = <List<int>>[];
  final monthStarts = <({int week, int month})>[];
  for (var w = 0; w < weeks; w++) {
    final week = <int>[];
    for (var d = 0; d < 7; d++) {
      final date = dayAt(w * 7 + d);
      if (date.isAfter(t)) {
        week.add(-1);
        continue;
      }
      week.add(heatLevelForCount(counts[date] ?? 0));
      if (date.day == 1) monthStarts.add((week: w, month: date.month));
    }
    levels.add(List.unmodifiable(week));
  }
  return Heatmap(
    start: dayAt(0),
    todayCount: counts[t] ?? 0,
    levels: List.unmodifiable(levels),
    monthStarts: List.unmodifiable(monthStarts),
  );
}
