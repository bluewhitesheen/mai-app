/// maimai DX 單曲 rating 與 B50（舊曲 B35 + 新曲 B15）。
///
/// 單曲 rating = floor(定數 × min(達成率, 100.5) × 係數 / 100)
/// 全部用整數運算避免浮點誤差：
///   定數 ×10、達成率 ×10000、係數 ×10
library;

enum ChartType {
  dx('DX'),
  std('STD'),
  utage('宴');

  const ChartType(this.label);
  final String label;
}

enum Difficulty {
  basic('BASIC'),
  advanced('ADVANCED'),
  expert('EXPERT'),
  master('MASTER'),
  reMaster('Re:MASTER'),
  utage('宴');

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

/// 同步遊玩（SYNC PLAY）的標記，由低到高。
enum SyncMark {
  none(''),
  sync('SYNC'),
  fs('FS'),
  fsPlus('FS+'),
  fdx('FDX'),
  fdxPlus('FDX+');

  const SyncMark(this.label);
  final String label;
}

/// 譜面在目前地區的收錄版本。目錄的版本 id 越大越新。
typedef ChartVersion = ({int id, String name});

class Chart {
  const Chart({
    required this.id,
    this.songId,
    required this.title,
    required this.type,
    required this.difficulty,
    required this.constant,
    required this.isNew,
    this._level,
    this.isBuddy = false,
    this.imageName,
    this.version,
    this.notes,
  });

  final String id;

  /// 歌曲資料裡的歌曲 id，單曲頁用；null 是對不到歌曲資料的紀錄。
  final String? songId;
  final String title;

  /// 封面檔名；null 是不知道（對不到歌曲資料的紀錄），畫面顯示色塊。
  final String? imageName;
  final ChartVersion? version;

  /// 物量，依序為 TAP、HOLD、SLIDE、TOUCH、BREAK；沒有資料是 null。
  final List<int>? notes;
  final ChartType type;
  bool get isUtage => type == ChartType.utage;
  final bool isBuddy;
  final Difficulty difficulty;

  /// 譜面定數，例如 13.9；null 表示資料裡沒有真正的定數（上游還沒給、
  /// 或國際版等級和日版不同而沒有國際版定數）。這時 rating 用
  /// [ratingConstant]（由等級換算），畫面標「暫定」。
  final double? constant;

  final String? _level;

  /// 是否屬於當期新曲枠（決定進 B15 還是 B35）
  final bool isNew;

  /// 顯示等級，例如 `13+`。用資料裡的值（國際版有些譜面的等級和日版不同，
  /// 不能從定數反推）；沒給時才從 [constant] 換算，兩個都沒有是 `?`。
  String get level =>
      _level ?? (constant == null ? '?' : levelLabel(constant!));

  /// 沒有真正的定數，rating 是用等級換算的（畫面標「暫定」）。
  bool get isConstantEstimated => !isUtage && constant == null;

  /// 算 rating 用的定數：有定數用定數，沒有就用 [estimatedConstant]。
  double get ratingConstant =>
      isUtage ? 0 : constant ?? estimatedConstant(level);

  /// 畫面上顯示的定數：`13.7`；沒有定數時顯示等級（例如 `13+`）。
  String get constantLabel =>
      isUtage ? level : constant?.toStringAsFixed(1) ?? level;
}

/// 沒有定數時用等級換算：`13` → 13.0、`13+` → 13.6（該等級範圍的下限，
/// 和 [levelLabel] 的切法一致，寧可少算不要多算）。認不得的等級是 0。
double estimatedConstant(String level) {
  final m = RegExp(r'^(\d+)(\+?)$').firstMatch(level.trim());
  if (m == null) return 0;
  return int.parse(m[1]!) + (m[2]!.isEmpty ? 0.0 : 0.6);
}

class BestRecord {
  const BestRecord({
    required this.chart,
    required this.achievement,
    this.combo = ComboMark.none,
    this.sync = SyncMark.none,
    this.dxScore,
    this.dxScoreMax,
  });

  final Chart chart;

  /// 達成率（%），例如 100.5113
  final double achievement;
  final ComboMark combo;
  final SyncMark sync;

  /// DX Score 的得分和上限；null 是官方頁面上沒有。
  final int? dxScore;
  final int? dxScoreMax;
}

class RatedRecord extends BestRecord {
  const RatedRecord({
    required super.chart,
    required super.achievement,
    super.combo,
    super.sync,
    super.dxScore,
    super.dxScoreMax,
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

(int, int, String) _lookup(int a) {
  return _rankTable.firstWhere(
    (row) => a >= row.$1,
    orElse: () => _rankTable.last,
  );
}

String rankOf(double achievement, {Chart? chart}) =>
    _lookup(_toAch(achievement) ~/ (chart?.isBuddy == true ? 2 : 1)).$3;

/// 下一個評價及仍需的達成率（×10000）。同評價的係數分界共用一個門檻。
({String rank, int remaining})? nextRankOf(int achievement, {Chart? chart}) {
  final multiplier = chart?.isBuddy == true ? 2 : 1;
  final current = _lookup(achievement ~/ multiplier).$3;
  for (final (threshold, _, rank) in _rankTable.reversed) {
    final required = threshold * multiplier;
    if (rank != current && required > achievement) {
      return (rank: rank, remaining: required - achievement);
    }
  }
  return null;
}

int chartRating(double constant, double achievement) {
  final c = (constant * 10).round();
  final rawA = _toAch(achievement);
  final a = rawA < 1005000 ? rawA : 1005000;
  final f = _lookup(rawA).$2;
  // 皆為非負整數，~/ 即 floor
  return (c * a * f) ~/ 100000000;
}

/// DX Score 星數。沒有有效的上限時無法計算。
int? dxScoreStars(int score, int? maxScore) {
  if (maxScore == null || maxScore <= 0) return null;
  final scaledScore = score * 100;
  if (scaledScore >= maxScore * 97) return 5;
  if (scaledScore >= maxScore * 95) return 4;
  if (scaledScore >= maxScore * 93) return 3;
  if (scaledScore >= maxScore * 90) return 2;
  if (scaledScore >= maxScore * 85) return 1;
  return 0;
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
  sync: record.sync,
  dxScore: record.dxScore,
  dxScoreMax: record.dxScoreMax,
  rating: chartRating(record.chart.ratingConstant, record.achievement),
  rank: rankOf(record.achievement, chart: record.chart),
);

B50 computeB50(List<BestRecord> records) {
  // Dart 的 List.sort 不保證穩定，加上原始索引當最後的比較依據，
  // 讓同分時的順序和 Expo 版（JS 穩定排序）一致。
  final indexed = [
    for (var i = 0; i < records.length; i++)
      if (!records[i].chart.isUtage) (i, rate(records[i])),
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
