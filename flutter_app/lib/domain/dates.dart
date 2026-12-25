/// 畫面上共用的日期小工具（純函式，不依賴 Flutter）。
library;

/// 只留年月日（當地時間 0 點）。
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 遊玩日以當地時間換日，用日曆日期退一天，避免夏令時間影響。
DateTime playDay(DateTime time, int startHour) =>
    DateTime(time.year, time.month, time.day - (time.hour < startHour ? 1 : 0));

/// [a] 到 [b] 相差幾個「日曆日」（b 比 a 晚為正）。
///
/// 用 UTC 的年月日算，不受夏令時間影響（某些日子不是 24 小時）。
int calendarDaysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// 「今天」、「昨天」、「前天」、「N天前」（原型 `index.tsx` 的 `relativeDay`）。
/// 比 [now] 還晚的日期也當成「今天」。
String relativeDayLabel(DateTime date, {required DateTime now}) {
  final diff = calendarDaysBetween(date, now);
  if (diff <= 0) return '今天';
  if (diff == 1) return '昨天';
  if (diff == 2) return '前天';
  return '$diff天前';
}

/// 裝置時區的遊玩日期。
String dateLabel(DateTime d) {
  final t = d.toLocal();
  return '${t.year}/${t.month}/${t.day}';
}

/// `2026/12/24 16:00`，手機當地的時間。
String dateTimeLabel(DateTime d) {
  final t = d.toLocal();
  return '${dateLabel(t)} ${hhmm(t)}';
}

/// `HH:mm`，24 小時制補零（原型的 `hhmm`）。
String hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
