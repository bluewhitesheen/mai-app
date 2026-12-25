/// 歌曲頁的譜面篩選與評價分布（原型 `app/src/app/(tabs)/songs.tsx` 的 useMemo 部分）。
library;

import 'rating.dart';

/// 評價分布條的分組，順序就是條上和圖例的順序。
enum RankBucket {
  sssPlus('SSS+'),
  sss('SSS'),
  ssPlus('SS+'),
  ss('SS'),
  sPlus('S+'),
  s('S'),
  belowS('未達 S'),
  unplayed('未遊玩');

  const RankBucket(this.label);
  final String label;
}

/// 最佳成績屬於哪一組；沒有成績（null）是 [RankBucket.unplayed]。
RankBucket rankBucketOf(BestRecord? record) {
  if (record == null) return RankBucket.unplayed;
  return switch (rankOf(record.achievement, chart: record.chart)) {
    'SSS+' => RankBucket.sssPlus,
    'SSS' => RankBucket.sss,
    'SS+' => RankBucket.ssPlus,
    'SS' => RankBucket.ss,
    'S+' => RankBucket.sPlus,
    'S' => RankBucket.s,
    _ => RankBucket.belowS,
  };
}

/// 各評價組的譜面數。
class RankDistribution {
  RankDistribution(List<int> counts)
    : assert(counts.length == RankBucket.values.length),
      _counts = List.unmodifiable(counts);

  /// 全部是 0。
  RankDistribution.empty() : this(List.filled(RankBucket.values.length, 0));

  final List<int> _counts;

  int count(RankBucket bucket) => _counts[bucket.index];

  /// 譜面總數（含未遊玩）。
  int get total => _counts.fold(0, (s, n) => s + n);

  /// 有成績的譜面數。
  int get played => total - count(RankBucket.unplayed);
}

/// 統計 [charts] 的評價分布，成績從 [records]（譜面 id → 最佳成績）查。
RankDistribution rankDistribution(
  Iterable<Chart> charts,
  Map<String, BestRecord> records,
) {
  final counts = List.filled(RankBucket.values.length, 0);
  for (final c in charts) {
    counts[rankBucketOf(records[c.id]).index]++;
  }
  return RankDistribution(counts);
}

/// 搜尋用的正規化：去頭尾空白、轉小寫、全形英數符號轉半形、全形空白轉半形。
String normalizeForSearch(String s) {
  final buf = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0xFF01 && r <= 0xFF5E) {
      buf.writeCharCode(r - 0xFEE0);
    } else if (r == 0x3000) {
      buf.write(' ');
    } else {
      buf.writeCharCode(r);
    }
  }
  return buf.toString().trim().toLowerCase();
}

final RegExp _levelPattern = RegExp(r'^(\d+)(\+?)\??$');

/// 等級由低到高比較：`1` < `2` < … < `13` < `13+` < `14`。認不得的等級
/// （例如沒有等級也沒有定數的 `?`）排在最後，彼此照字串排。
int compareLevels(String a, String b) {
  final ma = _levelPattern.firstMatch(a), mb = _levelPattern.firstMatch(b);
  if (ma == null || mb == null) {
    if (ma != null) return -1;
    if (mb != null) return 1;
    return a.compareTo(b);
  }
  int key(RegExpMatch m) => int.parse(m[1]!) * 2 + (m[2]!.isEmpty ? 0 : 1);
  return key(ma).compareTo(key(mb));
}

/// [charts] 裡（只看 [difficulty]，null 是全部難度）實際出現的等級
/// （[Chart.level]），不重複、由低到高（[compareLevels]），宴的等級（`13?`）排在
/// 一般等級後面。不含「全部」。
List<String> availableLevels(Iterable<Chart> charts, {Difficulty? difficulty}) {
  final levels = <String>{
    for (final c in charts)
      if (difficulty == null || c.difficulty == difficulty) c.level,
  };
  bool isUtage(String level) => level.length > 1 && level.endsWith('?');
  return List.unmodifiable(
    levels.toList()..sort((a, b) {
      if (isUtage(a) != isUtage(b)) return isUtage(a) ? 1 : -1;
      return compareLevels(a, b);
    }),
  );
}

/// [level] 在 [levels] 裡就照用，不在（或本來就是 null）就是全部（null）。
/// 換難度、換地區之後選的等級可能不存在，用這個退回「全部」。
String? levelOrAll(String? level, List<String> levels) =>
    level != null && levels.contains(level) ? level : null;

/// 換成 [difficulty] 之後的等級：[level] 在新難度（[charts] 裡）還有就照用，
/// 沒有就回到全部（null）。[difficulty] 是 null 代表全部難度。
String? levelForDifficulty(
  Iterable<Chart> charts,
  String? level,
  Difficulty? difficulty,
) => levelOrAll(level, availableLevels(charts, difficulty: difficulty));

/// 目前地區全部難度的收錄版本，不含「全部」和未知版本。
List<ChartVersion> availableVersions(Iterable<Chart> charts) {
  final versions = {for (final c in charts) ?c.version};
  return List.unmodifiable(
    versions.toList()..sort((a, b) => b.id.compareTo(a.id)),
  );
}

/// 換地區後，當地沒有這個版本就顯示全部。
int? versionOrAll(int? id, List<ChartVersion> versions) =>
    versions.any((v) => v.id == id) ? id : null;

final RegExp _plusSuffix = RegExp(r'\s*PLUS$');

/// 選單上的版本名稱：`PLUS` 寫成 `+`（`BUDDiES PLUS` → `BUDDiES+`），
/// `maimaiでらっくす` 寫成 `Deluxe`。
String versionLabel(String name) =>
    name.replaceFirst(_plusSuffix, '+').replaceFirst('maimaiでらっくす', 'Deluxe');

/// 版本選單的列：同名的 PLUS 和原版放同一列（PLUS 在前），沒有對應的自己一列。
/// 順序照 [versions]，以每列第一個出現的為準。
List<List<ChartVersion>> versionRows(List<ChartVersion> versions) {
  final rows = <String, List<ChartVersion>>{};
  for (final v in versions) {
    final isPlus = _plusSuffix.hasMatch(v.name);
    final row = rows.putIfAbsent(
      v.name.replaceFirst(_plusSuffix, ''),
      () => [],
    );
    isPlus ? row.insert(0, v) : row.add(v);
  }
  return List.unmodifiable(rows.values);
}

enum SongSort {
  constantDesc('定數高到低', '定數 ↓'),
  constantAsc('定數低到高', '定數 ↑'),
  achievementDesc('達成率高到低', '達成率 ↓'),
  achievementAsc('達成率低到高', '達成率 ↑'),
  versionDesc('版本新到舊', '版本 ↓');

  const SongSort(this.label, this.shortLabel);

  /// 選單裡的字
  final String label;

  /// 按鈕上的字，箭頭是由上往下的走向：`↓` 高到低（新到舊），`↑` 低到高
  final String shortLabel;
}

/// 排序用的達成率；Buddy 譜是兩人合計，除以 2 才能跟其他譜面比。
double? _sortAchievement(BestRecord? record) => record == null
    ? null
    : record.chart.isBuddy
    ? record.achievement / 2
    : record.achievement;

bool _isConstantSort(SongSort sort) =>
    sort == SongSort.constantDesc || sort == SongSort.constantAsc;

/// 未遊玩或版本不明的譜面，無論方向都排最後。
int _compareValues(num? a, num? b, {bool ascending = false}) {
  if (a == null) return b == null ? 0 : 1;
  if (b == null) return -1;
  return ascending ? a.compareTo(b) : b.compareTo(a);
}

/// 歌曲頁的篩選結果。
class SongList {
  const SongList({required this.charts, required this.distribution});

  /// 要顯示的譜面（套用全部條件和排序）。
  final List<Chart> charts;

  /// 搜尋、難度、等級和版本篩選後的評價分布。**不受**「隱藏未遊玩」影響，
  /// 這樣打開隱藏時分布卡仍然看得到未遊玩幾個。
  final RankDistribution distribution;
}

/// 套用歌曲頁的篩選條件：
/// - [query]：曲名部分符合，比對前兩邊都過 [normalizeForSearch]（不分大小寫、全半形）
/// - [level]：譜面的顯示等級 [Chart.level]（例如 `'13+'`），null 是全部等級
/// - [difficulty]：只留這個難度，null 是全部難度
/// - [versionId]：目前地區的收錄版本，null 是全部版本
/// - [hideUnplayed]：拿掉沒有成績的譜面（只影響 [SongList.charts]）
///
/// 依 [sort] 排序，同值時依定數由高到低，再同值維持輸入順序。宴沒有定數，
/// 依定數排時不論方向都在最後。
SongList buildSongList(
  List<Chart> charts,
  Map<String, BestRecord> records, {
  String query = '',
  String? level,
  Difficulty? difficulty,
  int? versionId,
  SongSort sort = SongSort.constantDesc,
  bool hideUnplayed = false,
}) {
  final q = normalizeForSearch(query);
  final matched = <(int, Chart)>[
    for (final (i, c) in charts.indexed)
      if ((level == null || c.level == level) &&
          (difficulty == null || c.difficulty == difficulty) &&
          (versionId == null || c.version?.id == versionId) &&
          (q.isEmpty || normalizeForSearch(c.title).contains(q)))
        (i, c),
  ];
  // Dart 的 sort 不穩定，同定數時比原始索引。
  matched.sort((a, b) {
    final x = a.$2, y = b.$2;
    final byConstant = x.isUtage && y.isUtage
        ? compareLevels(y.level, x.level)
        : y.ratingConstant.compareTo(x.ratingConstant);
    final primary = switch (sort) {
      _ when _isConstantSort(sort) && x.isUtage != y.isUtage =>
        x.isUtage ? 1 : -1,
      SongSort.constantDesc => byConstant,
      SongSort.constantAsc => -byConstant,
      SongSort.achievementDesc || SongSort.achievementAsc => _compareValues(
        _sortAchievement(records[x.id]),
        _sortAchievement(records[y.id]),
        ascending: sort == SongSort.achievementAsc,
      ),
      SongSort.versionDesc => _compareValues(x.version?.id, y.version?.id),
    };
    if (primary != 0) return primary;
    return byConstant != 0 ? byConstant : a.$1.compareTo(b.$1);
  });
  final sorted = [for (final e in matched) e.$2];
  return SongList(
    charts: List.unmodifiable(
      hideUnplayed ? sorted.where((c) => records.containsKey(c.id)) : sorted,
    ),
    distribution: rankDistribution(sorted, records),
  );
}

/// 譜面清單每列徽章右邊的說明：達成率 `100.5113%`；沒有成績是 `未遊玩`。
String recordDetail(BestRecord? record) =>
    record == null ? '未遊玩' : '${record.achievement.toStringAsFixed(4)}%';

/// 譜面清單每列右欄定數下面的小字：評價和 FC 類，例如 `SSS+ · FC`、`SS`；
/// 沒有成績是 null（不顯示）。
String? recordGrade(BestRecord? record) {
  if (record == null) return null;
  return [
    rankOf(record.achievement, chart: record.chart),
    if (record.combo != ComboMark.none) record.combo.label,
  ].join(' · ');
}
