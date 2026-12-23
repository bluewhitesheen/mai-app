/// 假資料：同步功能完成前先用這份把畫面撐起來（從原型 `app/src/data/mock.ts` 移植）。
/// 定數與成績都是示意值，不是真實資料。T17 接上資料庫後換掉。
library;

import '../domain/player.dart';
import '../domain/rating.dart';
import '../domain/sessions.dart';

/// 玩家資料。`lastSync` 是第一次讀取時的 3 小時前。
final Player player = Player(
  name: 'NIGHTOWL',
  title: '群青讃歌',
  dan: '真初段',
  lastSync: DateTime.now().subtract(const Duration(hours: 3)),
);

typedef _Row = (
  String title,
  double constant,
  bool isNew,
  double? achievement,
  ComboMark combo,
);

const List<_Row> _rows = [
  ('マツヨイナイトバグ', 13.9, false, 100.5113, ComboMark.fc),
  ('Amereistr', 13.9, false, 97.6811, ComboMark.none),
  ('Arty Party', 13.9, false, 100.0323, ComboMark.none),
  ('Armageddon', 13.9, false, 95.8344, ComboMark.none),
  ('BlackFlagBreaker!!', 13.9, false, 95.8101, ComboMark.none),
  ('CHAOS', 13.9, false, null, ComboMark.none),
  ('OMAKENO Stroke', 13.8, false, 100.6338, ComboMark.none),
  ('病み垢ステロイド', 13.8, false, 100.5416, ComboMark.none),
  ('偉大なる悪魔は実は大天使パトラ', 13.8, false, 100.5242, ComboMark.fc),
  ('IMAWANOKIWA', 13.7, false, 100.7526, ComboMark.fc),
  ('きゅうくらりん', 13.7, false, 100.7027, ComboMark.fc),
  ('Baddest', 13.7, false, 100.5934, ComboMark.fcPlus),
  ('Xaleid◆scopiX', 13.6, false, 99.8812, ComboMark.none),
  ('ガラテアの螺旋', 13.4, false, 100.2241, ComboMark.fc),
  ('Valsqotch', 13.2, false, 100.5502, ComboMark.ap),
  ('しゅ～しん？変身☆ハカイシンzzZ', 13.8, true, 99.7731, ComboMark.none),
  ('お返事まだカナ？おじさん構文！', 13.6, true, 100.3012, ComboMark.fc),
  ('運命線上のアリア', 13.6, true, 100.3105, ComboMark.none),
  ('星屑ラストリゾート', 13.2, true, 100.5021, ComboMark.ap),
  ('ミッドナイト・トラム', 13.4, true, 100.118, ComboMark.fc),
  ('ネオンの海', 12.9, true, 100.6012, ComboMark.fcPlus),
];

/// 全部譜面（21 首，全是 DX MASTER），id 為 `c0`…`c20`。
final List<Chart> charts = List.unmodifiable([
  for (final (i, row) in _rows.indexed)
    Chart(
      id: 'c$i',
      title: row.$1,
      type: ChartType.dx,
      difficulty: Difficulty.master,
      constant: row.$2,
      isNew: row.$3,
    ),
]);

/// 有成績的譜面的最佳成績（20 筆，`CHAOS` 未遊玩）。
final List<BestRecord> bestRecords = List.unmodifiable([
  for (final (i, row) in _rows.indexed)
    if (row.$4 case final achievement?)
      BestRecord(chart: charts[i], achievement: achievement, combo: row.$5),
]);

/// 譜面 id → 最佳成績；沒玩過的譜面查不到。
final Map<String, BestRecord> recordByChartId = Map.unmodifiable({
  for (final r in bestRecords) r.chart.id: r,
});

/// 最近 120 天的遊玩紀錄（舊到新），以第一次讀取當天的 0 點為基準。
final List<Play> plays = buildMockPlays(DateTime.now());

/// 固定 seed 的亂數（和原型同一個 LCG），讓每次打開長得一樣。
double Function() _seeded(int seed) {
  var s = seed;
  return () {
    s = (s * 1664525 + 1013904223) % 4294967296;
    return s / 4294967296;
  };
}

/// 以 [now] 當天 0 點為基準產生假遊玩紀錄，和原型 `makePlays()` 同樣的演算法。
/// 公開出來是為了測試能固定日期。
List<Play> buildMockPlays(DateTime now) {
  final rand = _seeded(42);
  final result = <Play>[];
  final today = DateTime(now.year, now.month, now.day);
  for (var d = 120; d >= 1; d--) {
    // 前 60 天幾乎沒玩，後面大約每週玩 2~3 次
    if (d > 60 || rand() > 0.35) continue;
    final day = today.subtract(Duration(days: d));
    final hour = 19 + (rand() * 3).floor();
    final minute = (rand() * 60).floor();
    var t = day.add(Duration(hours: hour, minutes: minute));
    final count = 4 + (rand() * 10).floor();
    for (var k = 0; k < count; k++) {
      final chart = charts[(rand() * charts.length).floor()];
      final achievement = 96 + rand() * 4.7;
      final isNewBest = rand() > 0.85;
      result.add(
        Play(
          playedAt: t,
          chart: chart,
          achievement: achievement,
          isNewBest: isNewBest,
        ),
      );
      t = t.add(Duration(minutes: 4 + (rand() * 3).floor()));
    }
  }
  return List.unmodifiable(result);
}
