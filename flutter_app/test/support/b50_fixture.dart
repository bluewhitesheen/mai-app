// B50 圖片測試用的假成績（曲名、分數都是編的）。
import 'package:mai_app/domain/rating.dart';

/// 放不下一格的曲名：全形、半形各一
const longFullWidthTitle = 'とても長い曲名のテスト用データ、画像の枠には絶対に収まりません（特別版）';
const longHalfWidthTitle =
    'The Extraordinarily Long Song Title That Never Fits In One Cell -Extended-';

String b50CoverName(int i) => '${'$i'.padLeft(64, '0')}.png';

/// 舊曲 [old] 首、新曲 [fresh] 首，各種難度、類型、評價、FC／AP 都有。
/// 第 1 首舊曲是全形長曲名，第 2 首是半形長曲名，第 3 首沒有定數。
B50 fakeB50({int old = 35, int fresh = 15}) => computeB50([
  for (var i = 0; i < old; i++) _record(i, isNew: false),
  for (var i = 0; i < fresh; i++) _record(100 + i, isNew: true),
]);

const _titles = [
  'Arty Party',
  '星屑ラストリゾート',
  'CHAOS',
  '群青',
  'BlackFlagBreaker!!',
];

BestRecord _record(int i, {required bool isNew}) {
  final n = i % 100;
  return BestRecord(
    chart: Chart(
      id: 'b$i',
      title: switch (i) {
        0 => longFullWidthTitle,
        1 => longHalfWidthTitle,
        _ => '${_titles[n % _titles.length]} $n',
      },
      imageName: b50CoverName(i),
      type: ChartType.values[n % 2],
      // 前幾首包含最寬的 ReM
      difficulty: Difficulty.values[4 - n % 5],
      constant: i == 2 ? null : 14.9 - n * 0.1,
      level: i == 2 ? '14+' : null,
      isNew: isNew,
    ),
    // 101% 是最寬的達成率；後面的評價慢慢變低
    achievement: n < 5 ? 101 - n * 0.0001 : 100.9 - n * 0.35,
    combo: ComboMark.values[4 - n % 5],
  );
}
