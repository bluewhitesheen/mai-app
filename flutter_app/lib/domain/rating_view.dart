/// Rating 頁用的純函式：B50 的分區清單（舊曲／新曲／全部）與推薦提升。
///
/// 從原型 `app/src/app/(tabs)/rating.tsx` 裡的計算搬出來，widget 只負責排版。
library;

import 'rating.dart';

/// SSS+ 的達成率門檻（%）。單曲 rating 在這裡封頂。
const double sssPlusAchievement = 100.5;

/// Rating 頁的切換：舊曲 B35、新曲 B15、全部（B50 合併）。
enum B50Section { old, fresh, all }

/// 分區小計；推算值用未捨入的平均換算。
String formatB50Subtotal(int total, int count) {
  if (count == 0) return '-';
  final average = (total / count).toStringAsFixed(2);
  final projected = (total * 50 / count).round();
  return '總和 $total，平均 $average (~$projected)';
}

/// 某個分區要顯示的清單和小計。
class B50SectionView {
  const B50SectionView({required this.rows, required this.total});

  /// 依單曲 rating 由高到低。
  final List<RatedRecord> rows;

  /// 這個分區的 rating 合計。
  final int total;

  /// 底分：清單最後一首的 rating；清單是空的就是 null。
  int? get floor => rows.isEmpty ? null : rows.last.rating;
}

/// 取出 [b50] 的某個分區。
///
/// 「全部」是舊曲接新曲後依 rating 穩定排序（同分時舊曲在前、各自維持原順序），
/// 和原型的 `[...old, ...fresh].sort((a, b) => b.rating - a.rating)` 一致。
B50SectionView b50Section(B50 b50, B50Section section) => switch (section) {
  B50Section.old => B50SectionView(rows: b50.old, total: b50.oldTotal),
  B50Section.fresh => B50SectionView(rows: b50.fresh, total: b50.newTotal),
  B50Section.all => B50SectionView(
    rows: List.unmodifiable(_stableByRatingDesc([...b50.old, ...b50.fresh])),
    total: b50.total,
  ),
};

/// 依 rating 由高到低排序；Dart 的 sort 不保證穩定，所以同分時比原始索引。
List<RatedRecord> _stableByRatingDesc(List<RatedRecord> records) {
  final indexed = records.indexed.toList()
    ..sort((x, y) {
      final byRating = y.$2.rating.compareTo(x.$2.rating);
      return byRating != 0 ? byRating : x.$1.compareTo(y.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// 把 [record] 打到達成率 [target]（%）時，單曲 rating 會增加多少。
///
/// 已經達到或超過 [target] 時是 0（成績不會往下掉）。
int ratingGain(RatedRecord record, {double target = sssPlusAchievement}) {
  if (record.achievement >= target) return 0;
  final gain = chartRating(record.chart.ratingConstant, target) - record.rating;
  return gain > 0 ? gain : 0;
}

/// 推薦提升的一筆：把 [record] 打到 [targetAchievement] 能多拿 [gain] 分。
class RatingSuggestion {
  const RatingSuggestion({
    required this.record,
    required this.targetAchievement,
    required this.gain,
  });

  final RatedRecord record;

  /// 目標達成率（%）。
  final double targetAchievement;

  /// 目標評價，例如 `SSS+`。
  String get targetRank => rankOf(targetAchievement);

  /// 單曲 rating 增加的分數（> 0）。
  final int gain;
}

/// 推薦提升：B50 裡還沒到 [target]（預設 SSS+ 100.5%）的譜面，
/// 依「打到 [target] 能多拿幾分」由多到少取前 [limit] 個。
///
/// 和原型一樣只看已經在 B50 裡的譜面，所以增加的分數就是 B50 總分增加的分數。
/// 同分時依舊曲 → 新曲、各自 B50 名次的順序。和原型不同的是：增加 0 分的
/// （例如定數很低、或 100.4999% 換算後沒有差）不列出來。
List<RatingSuggestion> suggestImprovements(
  B50 b50, {
  int limit = 3,
  double target = sssPlusAchievement,
}) {
  final candidates = <(int, RatingSuggestion)>[];
  for (final (i, r) in [...b50.old, ...b50.fresh].indexed) {
    if (r.achievement >= target) continue;
    final gain = ratingGain(r, target: target);
    if (gain <= 0) continue;
    candidates.add((
      i,
      RatingSuggestion(record: r, targetAchievement: target, gain: gain),
    ));
  }
  candidates.sort((x, y) {
    final byGain = y.$2.gain.compareTo(x.$2.gain);
    return byGain != 0 ? byGain : x.$1.compareTo(y.$1);
  });
  return List.unmodifiable(candidates.take(limit).map((e) => e.$2));
}

/// 達成率顯示用：無條件捨去到 [digits] 位小數，例如 100.4999 → `100.49`
/// （四捨五入會變成 `100.50`，看起來像已經 SSS+）。
String formatAchievementFloor(double achievement, {int digits = 2}) {
  assert(digits >= 0 && digits <= 4);
  // 先轉成 ×10000 的整數，避免 99.77 × 100 這類浮點誤差。
  final truncated = (achievement * 10000).round() ~/ _pow10(4 - digits);
  return (truncated / _pow10(digits)).toStringAsFixed(digits);
}

int _pow10(int n) {
  var v = 1;
  for (var i = 0; i < n; i++) {
    v *= 10;
  }
  return v;
}
