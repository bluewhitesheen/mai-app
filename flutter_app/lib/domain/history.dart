/// 紀錄分頁用的計算（原型 `app/src/app/(tabs)/history.tsx`），純函式。
library;

import 'sessions.dart';

/// 紀錄頁最上面的統計卡：近 N 天幾場、幾首，以及總場次。
class HistorySummary {
  const HistorySummary({
    required this.recentSessions,
    required this.recentPlays,
    required this.totalSessions,
  });

  /// 最近 N 天內開始的場次數
  final int recentSessions;

  /// 上面那些場次的遊玩首數合計
  final int recentPlays;

  /// 全部場次數
  final int totalSessions;
}

/// 統計卡的數字。[sessions] 是 [splitSessions] 的結果；「近 N 天」的判斷
/// 和 [sessionsWithinDays] 一樣（場次開始時間在 [now] 往前 [days] 天內）。
HistorySummary summarizeHistory(
  List<Session> sessions, {
  int days = 7,
  required DateTime now,
}) {
  final recent = sessionsWithinDays(sessions, days, now: now);
  return HistorySummary(
    recentSessions: recent.length,
    recentPlays: recent.fold(0, (n, s) => n + s.plays.length),
    totalSessions: sessions.length,
  );
}

/// 這一場裡刷新最佳成績的遊玩，照遊玩順序（舊到新）。
List<Play> newBestPlays(Session session) =>
    session.plays.where((p) => p.isNewBest).toList();

const _weekdays = ['日', '一', '二', '三', '四', '五', '六'];

/// 場次卡的日期：`12/22（二）`。
String sessionDateLabel(DateTime d) =>
    '${d.month}/${d.day}（${_weekdays[d.weekday % 7]}）';
