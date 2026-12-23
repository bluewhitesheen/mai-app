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
  return switch (rankOf(record.achievement)) {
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

/// 歌曲頁的篩選結果。
class SongList {
  const SongList({required this.charts, required this.distribution});

  /// 要顯示的譜面（套用全部條件），定數由高到低。
  final List<Chart> charts;

  /// 搜尋和等級篩選後的評價分布。**不受**「隱藏未遊玩」影響，
  /// 這樣打開隱藏時分布卡仍然看得到未遊玩幾個。
  final RankDistribution distribution;
}

/// 套用歌曲頁的篩選條件：
/// - [query]：曲名部分符合，比對前兩邊都過 [normalizeForSearch]（不分大小寫、全半形）
/// - [level]：[levelLabel] 的值（例如 `'13+'`），null 是全部等級
/// - [difficulty]：只留這個難度，null 是全部難度
/// - [hideUnplayed]：拿掉沒有成績的譜面（只影響 [SongList.charts]）
///
/// 排序是定數由高到低，同定數維持輸入順序（和原型的穩定排序一致）。
SongList buildSongList(
  List<Chart> charts,
  Map<String, BestRecord> records, {
  String query = '',
  String? level,
  Difficulty? difficulty,
  bool hideUnplayed = false,
}) {
  final q = normalizeForSearch(query);
  final matched = <(int, Chart)>[
    for (final (i, c) in charts.indexed)
      if ((level == null || levelLabel(c.constant) == level) &&
          (difficulty == null || c.difficulty == difficulty) &&
          (q.isEmpty || normalizeForSearch(c.title).contains(q)))
        (i, c),
  ];
  // Dart 的 sort 不穩定，同定數時比原始索引。
  matched.sort((a, b) {
    final byConstant = b.$2.constant.compareTo(a.$2.constant);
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
    rankOf(record.achievement),
    if (record.combo != ComboMark.none) record.combo.label,
  ].join(' · ');
}
