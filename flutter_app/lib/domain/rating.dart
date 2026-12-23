/// maimai DX 單曲 rating 與 B50（舊曲 B35 + 新曲 B15）。
///
/// 單曲 rating = floor(定數 × min(達成率, 100.5) × 係數 / 100)
/// 全部用整數運算避免浮點誤差：
///   定數 ×10、達成率 ×10000、係數 ×10
library;

enum ChartType {
  dx('DX'),
  std('STD');

  const ChartType(this.label);
  final String label;
}

enum Difficulty {
  basic('BASIC'),
  advanced('ADVANCED'),
  expert('EXPERT'),
  master('MASTER'),
  reMaster('Re:MASTER');

  const Difficulty(this.label);
  final String label;
}

enum ComboMark {
  none(''),
  fc('FC'),
  fcPlus('FC+'),
  ap('AP'),
  apPlus('AP+');

  const ComboMark(this.label);
  final String label;
}

class Chart {
  const Chart({
    required this.id,
    required this.title,
    required this.type,
    required this.difficulty,
    required this.constant,
    required this.isNew,
  });

  final String id;
  final String title;
  final ChartType type;
  final Difficulty difficulty;

  /// 譜面定數，例如 13.9
  final double constant;

  /// 是否屬於當期新曲枠（決定進 B15 還是 B35）
  final bool isNew;
}

class BestRecord {
  const BestRecord({
    required this.chart,
    required this.achievement,
    this.combo = ComboMark.none,
  });

  final Chart chart;

  /// 達成率（%），例如 100.5113
  final double achievement;
  final ComboMark combo;
}

class RatedRecord extends BestRecord {
  const RatedRecord({
    required super.chart,
    required super.achievement,
    super.combo,
    required this.rating,
    required this.rank,
  });

  final int rating;
  final String rank;
}

/// (達成率下限 ×10000, 係數 ×10, 評價) 由高到低
const List<(int, int, String)> _rankTable = [
  (1005000, 224, 'SSS+'),
  (1004999, 222, 'SSS'),
  (1000000, 216, 'SSS'),
  (999999, 214, 'SS+'),
  (995000, 211, 'SS+'),
  (990000, 208, 'SS'),
  (989999, 206, 'S+'),
  (980000, 203, 'S+'),
  (970000, 200, 'S'),
  (969999, 176, 'AAA'),
  (940000, 168, 'AAA'),
  (900000, 152, 'AA'),
  (800000, 136, 'A'),
  (799999, 128, 'BBB'),
  (750000, 120, 'BBB'),
  (700000, 112, 'BB'),
  (600000, 96, 'B'),
  (500000, 80, 'C'),
  (0, 0, 'D'),
];

int _toAch(double achievement) => (achievement * 10000).round();

(int, int, String) _lookup(double achievement) {
  final a = _toAch(achievement);
  return _rankTable.firstWhere(
    (row) => a >= row.$1,
    orElse: () => _rankTable.last,
  );
}

String rankOf(double achievement) => _lookup(achievement).$3;

int chartRating(double constant, double achievement) {
  final c = (constant * 10).round();
  final rawA = _toAch(achievement);
  final a = rawA < 1005000 ? rawA : 1005000;
  final f = _lookup(achievement).$2;
  // 皆為非負整數，~/ 即 floor
  return (c * a * f) ~/ 100000000;
}

/// 定數 → 顯示等級：x.0–x.5 為 "x"，x.6–x.9 為 "x+"
String levelLabel(double constant) {
  final base = constant.floor();
  final dec = ((constant - base) * 10).round();
  return dec >= 6 ? '$base+' : '$base';
}

class B50 {
  const B50({
    required this.old,
    required this.fresh,
    required this.oldTotal,
    required this.newTotal,
  });

  final List<RatedRecord> old;
  final List<RatedRecord> fresh;
  final int oldTotal;
  final int newTotal;

  int get total => oldTotal + newTotal;
}

RatedRecord rate(BestRecord record) => RatedRecord(
  chart: record.chart,
  achievement: record.achievement,
  combo: record.combo,
  rating: chartRating(record.chart.constant, record.achievement),
  rank: rankOf(record.achievement),
);

B50 computeB50(List<BestRecord> records) {
  // Dart 的 List.sort 不保證穩定，加上原始索引當最後的比較依據，
  // 讓同分時的順序和 Expo 版（JS 穩定排序）一致。
  final indexed = [
    for (var i = 0; i < records.length; i++) (i, rate(records[i])),
  ];
  indexed.sort((x, y) {
    final a = x.$2, b = y.$2;
    final byRating = b.rating.compareTo(a.rating);
    if (byRating != 0) return byRating;
    final byAch = b.achievement.compareTo(a.achievement);
    if (byAch != 0) return byAch;
    return x.$1.compareTo(y.$1);
  });
  final rated = [for (final e in indexed) e.$2];

  final old = rated.where((r) => !r.chart.isNew).take(35).toList();
  final fresh = rated.where((r) => r.chart.isNew).take(15).toList();
  int sum(List<RatedRecord> xs) => xs.fold(0, (s, r) => s + r.rating);
  return B50(
    old: List.unmodifiable(old),
    fresh: List.unmodifiable(fresh),
    oldTotal: sum(old),
    newTotal: sum(fresh),
  );
}
