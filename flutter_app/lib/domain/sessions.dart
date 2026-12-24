/// 把遊玩紀錄依時間間隔切成 session（一次去機廳 = 一個 session）。
library;

import 'rating.dart';

class Play {
  /// [chart] 和 [title] 至少要給一個；沒給 [title] 就用譜面的曲名。
  Play({
    required this.playedAt,
    required this.chart,
    required this.achievement,
    this.isNewBest = false,
    String? title,
  }) : title = title ?? chart!.title;

  final DateTime playedAt;

  /// null 是不能算 rating 的譜面（宴）；照樣算進場次和每日首數。
  final Chart? chart;
  final String title;
  final double achievement;

  /// 這次讓該譜面最佳成績更新了
  final bool isNewBest;
}

class Session {
  const Session({
    required this.id,
    required this.start,
    required this.end,
    required this.plays,
  });

  final String id;
  final DateTime start;
  final DateTime end;

  /// 依時間由舊到新
  final List<Play> plays;

  int get durationMinutes =>
      (end.difference(start).inMilliseconds / 60000).round();
}

/// 預設：兩首間隔超過 30 分鐘就視為新的一場
const int defaultSessionGapMin = 30;

/// 回傳的 session 新的在前。
List<Session> splitSessions(
  List<Play> plays, {
  int gapMinutes = defaultSessionGapMin,
}) {
  final indexed = [for (var i = 0; i < plays.length; i++) (i, plays[i])];
  indexed.sort((x, y) {
    final byTime = x.$2.playedAt.compareTo(y.$2.playedAt);
    return byTime != 0 ? byTime : x.$1.compareTo(y.$1);
  });
  final gap = Duration(minutes: gapMinutes);

  final groups = <List<Play>>[];
  for (final (_, play) in indexed) {
    final last = groups.isEmpty ? null : groups.last;
    if (last != null && play.playedAt.difference(last.last.playedAt) <= gap) {
      last.add(play);
    } else {
      groups.add([play]);
    }
  }

  return [
    for (final g in groups.reversed)
      Session(
        id: '${g.first.playedAt.millisecondsSinceEpoch}',
        start: g.first.playedAt,
        end: g.last.playedAt,
        plays: List.unmodifiable(g),
      ),
  ];
}

/// 最近 [days] 天內開始的 session
List<Session> sessionsWithinDays(
  List<Session> sessions,
  int days, {
  DateTime? now,
}) {
  final since = (now ?? DateTime.now()).subtract(Duration(days: days));
  return sessions.where((s) => !s.start.isBefore(since)).toList();
}
