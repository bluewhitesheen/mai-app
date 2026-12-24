/// 單曲頁的資料：一首歌在某一區的譜面、最佳成績、B50 名次和遊玩紀錄。純函式。
library;

import 'rating.dart';
import 'sessions.dart';

/// 歌曲資料裡的一首歌，和它在某一區的譜面。
class SongInfo {
  const SongInfo({
    required this.id,
    required this.title,
    required this.artist,
    required this.category,
    required this.charts,
    this.bpm,
    this.imageName,
  });

  final String id;

  /// 官方曲名，原樣保留（有一首就是一個全形空白）
  final String title;
  final String artist;
  final String category;
  final int? bpm;
  final String? imageName;

  /// 全部譜面，含這一區沒有收錄的（[SongChart.isListed] 是 false）。
  final List<SongChart> charts;
}

/// 一個譜面；等級、定數、版本都是某一區的。
class SongChart {
  const SongChart({
    required this.chart,
    required this.isListed,
    this.versionName,
  });

  final Chart chart;

  /// 這一區目前有收錄。
  final bool isListed;

  /// 收錄的版本；DX 和 STD 可能不同。
  final String? versionName;
}

/// 在 B50 裡的位置。
class B50Place {
  const B50Place({required this.isNew, required this.number});

  /// true 是新曲（B15），false 是舊曲（B35）。
  final bool isNew;

  /// 第幾名，1 起算；和 Rating 頁的編號一樣。
  final int number;
}

/// 單曲頁的一個譜面。
class ChartDetail {
  const ChartDetail({
    required this.song,
    required this.record,
    required this.b50Place,
    required this.plays,
  });

  final SongChart song;

  /// 最佳成績；null 是沒有成績。
  final RatedRecord? record;

  /// null 是不在 B50。
  final B50Place? b50Place;

  /// 存下來的遊玩紀錄，新的在前。只有 app 同步到的，不是全部。
  final List<Play> plays;

  Chart get chart => song.chart;
}

/// 單曲頁的全部資料。
class SongDetail {
  const SongDetail({
    required this.info,
    required this.charts,
    required this.hasRecords,
  });

  final SongInfo info;

  /// 要列出來的譜面：這一區有收錄的，加上沒收錄但有成績或遊玩紀錄的（例如已經
  /// 下架）。順序是 DX → STD、BASIC → Re:MASTER。
  final List<ChartDetail> charts;

  /// 這一區有沒有同步過成績。
  final bool hasRecords;

  /// [charts] 裡有的類型。
  List<ChartType> get types => [
    for (final t in ChartType.values)
      if (charts.any((c) => c.chart.type == t)) t,
  ];

  List<ChartDetail> chartsOf(ChartType type) => [
    for (final c in charts)
      if (c.chart.type == type) c,
  ];

  /// [type]、[difficulty] 的譜面。沒有這個類型就用另一個；沒有這個難度就用低一點、
  /// 最接近的（例如沒有 Re:MASTER 時用 MASTER）。一個譜面都沒有才是 null。
  ChartDetail? chartAt(ChartType? type, Difficulty difficulty) {
    if (charts.isEmpty) return null;
    final types = this.types;
    final list = chartsOf(types.contains(type) ? type! : types.first);
    return list.lastWhere(
      (c) => c.chart.difficulty.index <= difficulty.index,
      orElse: () => list.first,
    );
  }
}

/// 組出 [info] 這首歌的 [SongDetail]。[bestRecords]、[plays] 是同一區的全部資料
/// （順序不拘），其他歌的會略過。
SongDetail buildSongDetail(
  SongInfo info, {
  required List<BestRecord> bestRecords,
  required List<Play> plays,
  required bool hasRecords,
}) {
  final records = {
    for (final r in bestRecords)
      if (r.chart.songId == info.id) (r.chart.type, r.chart.difficulty): r,
  };
  final playsOf = <(ChartType, Difficulty), List<Play>>{};
  for (final p in plays) {
    final chart = p.chart;
    if (chart == null || chart.songId != info.id) continue;
    (playsOf[(chart.type, chart.difficulty)] ??= []).add(p);
  }
  for (final list in playsOf.values) {
    list.sort((a, b) => b.playedAt.compareTo(a.playedAt));
  }

  // 沒有成績就不用算 B50
  final b50 = records.isEmpty ? null : computeB50(bestRecords);
  B50Place? placeOf(Chart chart) {
    if (b50 == null) return null;
    for (final (isNew, list) in [(false, b50.old), (true, b50.fresh)]) {
      final i = list.indexWhere((r) => r.chart.id == chart.id);
      if (i >= 0) return B50Place(isNew: isNew, number: i + 1);
    }
    return null;
  }

  final charts = <ChartDetail>[];
  for (final c in info.charts) {
    final key = (c.chart.type, c.chart.difficulty);
    final record = records[key];
    final chartPlays = playsOf[key] ?? const [];
    if (!c.isListed && record == null && chartPlays.isEmpty) continue;
    charts.add(
      ChartDetail(
        song: c,
        record: record == null ? null : rate(record),
        b50Place: record == null ? null : placeOf(record.chart),
        plays: List.unmodifiable(chartPlays),
      ),
    );
  }
  charts.sort((a, b) {
    final byType = a.chart.type.index.compareTo(b.chart.type.index);
    return byType != 0
        ? byType
        : a.chart.difficulty.index.compareTo(b.chart.difficulty.index);
  });
  return SongDetail(
    info: info,
    charts: List.unmodifiable(charts),
    hasRecords: hasRecords,
  );
}
