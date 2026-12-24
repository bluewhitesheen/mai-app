/// Rating 走勢：把 rating snapshot（每次同步記一筆）整理成圖表用的點、
/// 期間內的變化、「最近 +N」。純函式，不依賴 Flutter 和 fl_chart。
///
/// 設計稿（Rating 頁總分卡）：右上「最近 +4 · 12/19」、「Rating 走勢」
/// 「近 90 天 +112」、一條階梯線（同步之間分數不變）、底下月份。
library;

import 'dates.dart';

/// 一筆 rating snapshot，欄位對應資料表 `rating_snapshots`
/// （`lib/data/db/tables.dart` 的 `RatingSnapshots`，少了自動編號的 id）。
class RatingSnapshot {
  const RatingSnapshot({
    required this.takenAt,
    required this.total,
    required this.newTotal,
    required this.oldTotal,
    this.officialRating,
    this.catalogDataVersion,
  });

  /// 記錄的時間（同步完成的時間）。
  final DateTime takenAt;

  /// B50 總分（自己算的）。
  final int total;

  /// 新曲 B15 小計。
  final int newTotal;

  /// 舊曲 B35 小計。
  final int oldTotal;

  /// 官方頁面顯示的 Rating（拿來核對，可能沒有）。
  final int? officialRating;

  /// 計算時用的目錄版本（`catalog_meta.data_version`）。
  final String? catalogDataVersion;
}

/// 預設的走勢期間（天）。
const int defaultTrendDays = 90;

enum TrendPeriod {
  month(30, '近 30 天'),
  quarter(defaultTrendDays, '近 90 天'),
  halfYear(180, '近 180 天'),
  year(365, '近 1 年'),
  all(null, '全部');

  const TrendPeriod(this.days, this.label);
  final int? days;
  final String label;
}

/// 真實快照，保留同分紀錄。差值可能用到期間外的前一筆。
class TrendSample {
  const TrendSample(this.x, this.snapshot, this.delta);
  final double x;
  final RatingSnapshot snapshot;
  final int? delta;
}

/// 依時間由舊到新排序；同時間的維持原本順序（資料庫是依 id）。
List<RatingSnapshot> sortSnapshots(Iterable<RatingSnapshot> snapshots) {
  final indexed = snapshots.indexed.toList()
    ..sort((a, b) {
      final byTime = a.$2.takenAt.compareTo(b.$2.takenAt);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// 圖上的一個點。[x] 是距離期間開始的天數（可以有小數），[total] 是總分。
class TrendPoint {
  const TrendPoint({required this.x, required this.total, required this.at});

  final double x;
  final int total;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is TrendPoint &&
      other.x == x &&
      other.total == total &&
      other.at == at;

  @override
  int get hashCode => Object.hash(x, total, at);

  @override
  String toString() => 'TrendPoint($x, $total, $at)';
}

/// x 軸上的月份刻度：[x] 是該月 1 日 0 點，[label] 例如 `10月`。
class MonthTick {
  const MonthTick({required this.x, required this.label});

  final double x;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is MonthTick && other.x == x && other.label == label;

  @override
  int get hashCode => Object.hash(x, label);

  @override
  String toString() => 'MonthTick($x, $label)';
}

/// 一段期間的走勢，畫圖需要的東西都算好了。
class RatingTrend {
  const RatingTrend({
    required this.start,
    required this.end,
    required this.days,
    required this.points,
    required this.samples,
    required this.lastSnapshotX,
    required this.startTotal,
    required this.endTotal,
    required this.minY,
    required this.maxY,
    required this.ticks,
  });

  /// 期間開始（[end] 那天的 0 點往前 [days] 天）。x = 0。
  final DateTime start;

  /// 期間結束（現在；最新一筆比現在還晚就用它）。x = [maxX]。
  final DateTime end;

  /// 期間天數。
  final int days;

  /// 階梯線的轉折點，x 由小到大。分數沒變的連續快照只留第一筆（最新一筆
  /// 例外，一定留著）；期間開始前有快照的話，第一點是 x = 0、當時的分數；
  /// 最後一點一定在 [maxX]（最新分數一路延續到現在）。
  final List<TrendPoint> points;

  final List<TrendSample> samples;

  /// 依手指在圖上的水平比例找最近一筆，等距時選較新的。
  TrendSample? nearest(double fraction) {
    final x = fraction.clamp(0, 1) * maxX;
    TrendSample? best;
    for (final sample in samples) {
      if (best != null && (sample.x - x).abs() > (best.x - x).abs()) break;
      best = sample;
    }
    return best;
  }

  /// 從右邊排起，靠邊的標籤移入圖內，省略會重疊的刻度。
  Iterable<({double left, String label})> labels(
    double width,
    double size,
  ) sync* {
    var edge = width;
    for (final tick in ticks.reversed) {
      final center = maxX == 0 ? 0.0 : tick.x / maxX * width;
      final left = (center - size / 2).clamp(0.0, width - size).toDouble();
      if (left + size > edge) continue;
      yield (left: left, label: tick.label);
      edge = left - 4;
    }
  }

  /// 最新一筆快照的 x（畫圓點的位置）。
  final double lastSnapshotX;

  /// 期間開始時的總分：開始前最後一筆；沒有的話是期間內第一筆。
  final int startTotal;

  /// 最新的總分。
  final int endTotal;

  /// 期間內的變化（[endTotal] − [startTotal]）。
  int get change => endTotal - startTotal;

  /// y 軸範圍（已加上下留白，線不會貼邊）。
  final double minY;
  final double maxY;

  /// 期間內選出的月份刻度。
  final List<MonthTick> ticks;

  double get minX => 0;
  double get maxX => _daysBetween(start, end);
}

/// 把 [snapshots] 整理成 [now] 往前 [days] 天的走勢。
///
/// 少於 2 筆快照時回傳 null（畫不出線，畫面顯示空狀態）。
/// 全部快照都在期間開始前的話，是一條水平線、變化 0。
RatingTrend? buildRatingTrend(
  Iterable<RatingSnapshot> snapshots, {
  required DateTime now,
  int? days = defaultTrendDays,
}) {
  assert(days == null || days > 0);
  final sorted = sortSnapshots(snapshots);
  if (sorted.length < 2) return null;

  final latest = sorted.last;
  final end = latest.takenAt.isAfter(now) ? latest.takenAt : now;
  final day = dateOnly(end);
  // 未指定天數時，從第一筆當天的零點開始。
  final start = days == null
      ? dateOnly(sorted.first.takenAt)
      : DateTime(day.year, day.month, day.day - days);
  final maxX = _daysBetween(start, end);

  RatingSnapshot? before;
  final inside = <TrendSample>[];
  for (final (i, s) in sorted.indexed) {
    if (!s.takenAt.isBefore(start)) {
      inside.add(
        TrendSample(
          _daysBetween(start, s.takenAt),
          s,
          i == 0 ? null : s.total - sorted[i - 1].total,
        ),
      );
    } else {
      before = s;
    }
  }

  final points = <TrendPoint>[];
  void add(TrendPoint p, {bool keep = false}) {
    if (!keep && points.isNotEmpty && points.last.total == p.total) return;
    points.add(p);
  }

  if (before != null) add(TrendPoint(x: 0, total: before.total, at: start));
  for (final (i, sample) in inside.indexed) {
    final s = sample.snapshot;
    add(
      TrendPoint(x: sample.x, total: s.total, at: s.takenAt),
      // 最新一筆一定留著，圓點要畫在它上面。
      keep: i == inside.length - 1,
    );
  }
  final lastSnapshotX = points.last.x;
  if (points.last.x < maxX) {
    points.add(TrendPoint(x: maxX, total: latest.total, at: end));
  }

  final totals = points.map((p) => p.total);
  final lo = totals.reduce((a, b) => a < b ? a : b);
  final hi = totals.reduce((a, b) => a > b ? a : b);
  // 上下各留 15%，至少 5 分；完全沒變時讓線在正中間。
  final pad = hi == lo ? 10.0 : _max((hi - lo) * 0.15, 5);

  return RatingTrend(
    start: start,
    end: end,
    days: days ?? calendarDaysBetween(start, end),
    samples: List.unmodifiable(inside),
    points: List.unmodifiable(points),
    lastSnapshotX: lastSnapshotX,
    startTotal: (before ?? inside.first.snapshot).total,
    endTotal: latest.total,
    minY: lo - pad,
    maxY: hi + pad,
    ticks: trendTicks(start, end),
  );
}

/// 以最近的月份往前取樣，跨年用年／月，保留較寬的間距。
List<MonthTick> trendTicks(DateTime start, DateTime end) {
  final months = monthTicks(start, end);
  final crossYear = start.year != end.year;
  final limit = crossYear ? 3 : 4;
  if (months.length <= limit && !crossYear) return months;
  final step = (months.length / limit).ceil();
  final ticks = <MonthTick>[];
  for (var i = months.length - 1; i >= 0; i -= step) {
    final tick = months[i];
    final date = DateTime(end.year, end.month - (months.length - 1 - i));
    ticks.add(
      MonthTick(
        x: tick.x,
        label: crossYear ? '${date.year}/${date.month}' : tick.label,
      ),
    );
  }
  return List.unmodifiable(ticks.reversed);
}

/// [start] 之後、[end] 以前（含）每個月 1 日 0 點的刻度，x 是距離 [start] 的天數。
List<MonthTick> monthTicks(DateTime start, DateTime end) {
  final ticks = <MonthTick>[];
  var m = DateTime(start.year, start.month + 1);
  if (dateOnly(start) == start && start.day == 1) m = start;
  while (!m.isAfter(end)) {
    ticks.add(MonthTick(x: _daysBetween(start, m), label: '${m.month}月'));
    m = DateTime(m.year, m.month + 1);
  }
  return List.unmodifiable(ticks);
}

/// 「最近 +N」：最後一次總分有變動的那筆快照，和它前一筆的差。
class RatingChange {
  const RatingChange({required this.delta, required this.at});

  /// 變化量（可能是負的，例如新版本換新曲枠）。不會是 0。
  final int delta;

  /// 變動那次快照的時間。
  final DateTime at;
}

/// 從最新往回找第一次總分有變的快照；從來沒變過（或少於 2 筆）回傳 null。
///
/// 最近幾次同步分數沒變時，仍然顯示上一次變動（日期會比較舊）。
RatingChange? latestRatingChange(Iterable<RatingSnapshot> snapshots) {
  final sorted = sortSnapshots(snapshots);
  for (var i = sorted.length - 1; i > 0; i--) {
    final delta = sorted[i].total - sorted[i - 1].total;
    if (delta != 0) return RatingChange(delta: delta, at: sorted[i].takenAt);
  }
  return null;
}

/// 帶正負號的分數：`+4`、`-3`、`±0`。
String formatSignedDelta(int delta) => switch (delta) {
  > 0 => '+$delta',
  < 0 => '$delta',
  _ => '±0',
};

/// `12/19`（月/日，不補零）。
String formatMonthDay(DateTime d) => '${d.month}/${d.day}';

double _daysBetween(DateTime a, DateTime b) =>
    b.difference(a).inMicroseconds / Duration.microsecondsPerDay;

double _max(double a, double b) => a > b ? a : b;
