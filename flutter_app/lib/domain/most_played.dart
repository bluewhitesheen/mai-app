import 'play_stats.dart';
import 'rating.dart';

typedef MostPlayedEntry = ({Chart chart, int count, DateTime lastPlayedAt});
typedef MostPlayed = ({
  int total,
  int chartCount,
  List<MostPlayedEntry> charts,
  List<MostPlayedEntry> songs,
});

int _compare(MostPlayedEntry a, MostPlayedEntry b) {
  final count = b.count.compareTo(a.count);
  if (count != 0) return count;
  final time = b.lastPlayedAt.compareTo(a.lastPlayedAt);
  return time != 0 ? time : a.chart.id.compareTo(b.chart.id);
}

/// 只統計目前區域曲庫裡的譜面。官方列了 0 次也算已查到，但不進排名。
MostPlayed mostPlayed(Iterable<Chart> catalog, Map<String, PlayStats> stats) {
  var total = 0;
  var chartCount = 0;
  final charts = <MostPlayedEntry>[];
  for (final chart in catalog) {
    final s = stats[chart.id];
    if (s == null || chart.songId == null) continue;
    chartCount++;
    if (s.playCount <= 0) continue;
    total += s.playCount;
    charts.add((
      chart: chart,
      count: s.playCount,
      lastPlayedAt: s.lastPlayedAt,
    ));
  }
  charts.sort(_compare);

  // 排好後每首歌遇到的第一張譜面就是代表譜面，最後遊玩時間則要看全部譜面。
  final bySong = <String, MostPlayedEntry>{};
  for (final entry in charts) {
    final id = entry.chart.songId!;
    final previous = bySong[id];
    bySong[id] = previous == null
        ? entry
        : (
            chart: previous.chart,
            count: previous.count + entry.count,
            lastPlayedAt: entry.lastPlayedAt.isAfter(previous.lastPlayedAt)
                ? entry.lastPlayedAt
                : previous.lastPlayedAt,
          );
  }
  return (
    total: total,
    chartCount: chartCount,
    charts: charts,
    songs: bySong.values.toList()..sort(_compare),
  );
}
