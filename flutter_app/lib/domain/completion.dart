/// 首頁玩家卡的完成度統計：AP 以上幾首、SSS 以上幾首。
library;

import 'rating.dart';

/// 「value / total」的統計。
class Completion {
  const Completion(this.value, this.total);

  final int value;
  final int total;

  /// 0..1；total 為 0 時是 0。
  double get ratio => total == 0 ? 0 : (value / total).clamp(0.0, 1.0);
}

bool isApOrAbove(ComboMark combo) =>
    combo == ComboMark.ap || combo == ComboMark.apPlus;

/// 評價 SSS 以上（達成率 100.0000% 以上），用 [rankOf] 判斷，和評價表一致。
bool isSssOrAbove(double achievement, {Chart? chart}) =>
    rankOf(achievement, chart: chart).startsWith('SSS');

/// AP 以上的最佳成績數 / 有成績的譜面數（原型的「AP 以上」）。
Completion apCompletion(List<BestRecord> records) => Completion(
  records.where((r) => !r.chart.isUtage && isApOrAbove(r.combo)).length,
  records.where((r) => !r.chart.isUtage).length,
);

/// [difficulty] 難度裡 SSS 以上的最佳成績數 / 該難度的全部譜面數
/// （原型的「SSS 以上 · MAS」，沒玩過的譜面也算進分母）。
Completion sssCompletion(
  List<Chart> charts,
  List<BestRecord> records, {
  Difficulty difficulty = Difficulty.master,
}) => Completion(
  records
      .where(
        (r) =>
            r.chart.difficulty == difficulty &&
            isSssOrAbove(r.achievement, chart: r.chart),
      )
      .length,
  charts.where((c) => c.difficulty == difficulty).length,
);
