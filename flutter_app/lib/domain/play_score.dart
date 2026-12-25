import 'play_detail.dart';

enum NoteKind {
  tap(1),
  hold(2),
  slide(3),
  touch(1),
  breaks(5);

  const NoteKind(this.weight);

  final int weight;

  String get label => this == breaks ? 'BREAK' : name.toUpperCase();

  NoteJudgements? judgementsOf(PlayDetail detail) => switch (this) {
    tap => detail.tap,
    hold => detail.hold,
    slide => detail.slide,
    touch => detail.touch,
    breaks => detail.breaks,
  };
}

typedef BreakSplit = ({
  int perfect75,
  int perfect50,
  int great80,
  int great60,
  int great50,
});

int _weightedTotal(PlayDetail detail) => NoteKind.values.fold(
  0,
  (sum, kind) => sum + kind.weight * (kind.judgementsOf(detail)?.total ?? 0),
);

/// 比例以百分點計，基礎與額外扣分共用分母，最後才做捨入。
class PlayScoreLoss {
  PlayScoreLoss(this.detail, this.split)
    : _weight = _weightedTotal(detail),
      _breakCount = detail.breaks?.total ?? 0;

  final PlayDetail detail;
  final BreakSplit? split;
  final int _weight, _breakCount;

  int get _bonusDivisor => _breakCount == 0 ? 1 : _breakCount;
  int get denominator => 100 * (_weight == 0 ? 1 : _weight) * _bonusDivisor;
  int get maxAchievement => _breakCount == 0 ? 1000000 : 1010000;

  /// PERFECT（含 CP）、GREAT、GOOD、MISS 的扣分分子，null 表示無法拆分。
  List<int?> lossesFor(NoteKind kind) {
    final notes = kind.judgementsOf(detail);
    if (notes == null) return const [0, 0, 0, 0];
    int loss(int base, [int bonus = 0]) =>
        base * kind.weight * 100 * _bonusDivisor + bonus * _weight;

    if (kind != NoteKind.breaks) {
      return [
        0,
        loss(20 * notes.great),
        loss(50 * notes.good),
        loss(100 * notes.miss),
      ];
    }
    final parts = split;
    return [
      parts == null
          ? (notes.perfect == 0 ? 0 : null)
          : loss(0, 25 * parts.perfect75 + 50 * parts.perfect50),
      parts == null
          ? (notes.great == 0 ? 0 : null)
          : loss(
              20 * parts.great80 + 40 * parts.great60 + 50 * parts.great50,
              60 * notes.great,
            ),
      loss(60 * notes.good, 70 * notes.good),
      loss(100 * notes.miss, 100 * notes.miss),
    ];
  }
}

/// 只知道物量（TAP、HOLD、SLIDE、TOUCH、BREAK）時，一顆 GREAT、GOOD、MISS 各扣
/// 幾個百分點。BREAK 的 GREAT 有三段，取扣最少的 80%。沒有這種音符的不列。
List<({NoteKind kind, int count, List<double> losses})> lossPerNote(
  List<int> notes,
) {
  const kinds = [
    NoteKind.tap,
    NoteKind.hold,
    NoteKind.slide,
    NoteKind.touch,
    NoteKind.breaks,
  ];
  var weight = 0;
  for (final (i, kind) in kinds.indexed) {
    weight += kind.weight * notes[i];
  }
  return [
    for (final (i, kind) in kinds.indexed)
      if (notes[i] > 0)
        (
          kind: kind,
          count: notes[i],
          losses: kind == NoteKind.breaks
              ? [
                  100 / weight + 0.6 / notes[i],
                  300 / weight + 0.7 / notes[i],
                  500 / weight + 1 / notes[i],
                ]
              : [
                  for (final lost in const [20, 50, 100])
                    lost * kind.weight / weight,
                ],
        ),
  ];
}

/// 只用整數比對官方截斷到小數第 4 位的達成率。
BreakSplit? solveBreakSplit(PlayDetail detail, int achievement) {
  final perfect = detail.breaks?.perfect ?? 0;
  final great = detail.breaks?.great ?? 0;
  final score = PlayScoreLoss(detail, (
    perfect75: 0,
    perfect50: perfect,
    great80: great,
    great60: 0,
    great50: 0,
  ));
  if (score._weight == 0 ||
      achievement < 0 ||
      achievement > score.maxAchievement) {
    return null;
  }
  final initialLoss = NoteKind.values
      .expand(score.lossesFor)
      .fold(0, (sum, loss) => sum + loss!);
  final denominator = score.denominator;
  final lower = achievement * denominator;
  final upper = lower + denominator - 1;
  final initial = score.maxAchievement * denominator - initialLoss * 10000;
  final perfectStep = 25 * score._weight * 10000;
  final greatStep = 50 * 100 * score._bonusDivisor * 10000;

  BreakSplit? best;
  // 以 50 基礎扣分為單位，相對全部 GREAT 80% 多扣 2g60 + 3g50。
  // 同分時，取最大的 g50 便會使用最少的非 80% 顆數。
  for (var penalty = 0; penalty <= 3 * great; penalty++) {
    var great50 = penalty ~/ 3;
    if ((great50 - penalty).isOdd) great50--;
    if (great50 < 0) continue;
    final great60 = (penalty - 3 * great50) ~/ 2;
    final great80 = great - great60 - great50;
    if (great80 < 0 || (best != null && great80 < best.great80)) continue;

    // 直接由目標區間找同分中最多的 PERFECT 75%。
    final base = initial - penalty * greatStep;
    if (base > upper) continue;
    final perfect75 = ((upper - base) ~/ perfectStep).clamp(0, perfect);
    if (base + perfect75 * perfectStep < lower) continue;
    if (best != null &&
        great80 == best.great80 &&
        perfect75 <= best.perfect75) {
      continue;
    }
    best = (
      perfect75: perfect75,
      perfect50: perfect - perfect75,
      great80: great80,
      great60: great60,
      great50: great50,
    );
  }
  return best;
}
