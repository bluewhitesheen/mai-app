import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/play_detail.dart';
import 'package:mai_app/domain/play_score.dart';
import 'package:mai_app/domain/rating.dart';

import '../support/play_detail_fixture.dart';

NoteJudgements notes({
  int cp = 0,
  int p = 0,
  int great = 0,
  int good = 0,
  int miss = 0,
}) => NoteJudgements(
  criticalPerfect: cp,
  perfect: p,
  great: great,
  good: good,
  miss: miss,
);

void main() {
  test('判定與明細依欄位比較', () {
    final a = PlayDetail(tap: notes(cp: 1, p: 2), fast: 3);
    final b = PlayDetail(tap: notes(cp: 1, p: 2), fast: 3);
    expect(a.tap!.total, 3);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(PlayDetail(tap: notes(cp: 1, p: 2))));
  });

  test('官方例子的 BREAK PERFECT 為 50%，達成率截斷', () {
    final split = solveBreakSplit(examplePlayDetail, 974095);
    expect(split, (
      perfect75: 0,
      perfect50: 1,
      great80: 0,
      great60: 0,
      great50: 0,
    ));
    expect(solveBreakSplit(examplePlayDetail, 974096), isNull);
    expect(nextRankOf(974095), (rank: 'S+', remaining: 5905));
    expect(nextRankOf(1005000), isNull);
  });

  test('沒有 BREAK 時滿分為 100%，TOUCH 權重等同 TAP', () {
    final full = PlayDetail(touch: notes(cp: 1, p: 1));
    expect(solveBreakSplit(full, 1000000), (
      perfect75: 0,
      perfect50: 0,
      great80: 0,
      great60: 0,
      great50: 0,
    ));
    expect(solveBreakSplit(full, 1010000), isNull);
    final detail = PlayDetail(touch: notes(good: 1), hold: notes(cp: 1));
    expect(solveBreakSplit(detail, 833333), isNotNull);
    expect(solveBreakSplit(detail, 833334), isNull);
  });

  test('BREAK GREAT 三種分數及 GOOD、MISS 的額外分', () {
    final great = PlayDetail(breaks: notes(great: 1));
    expect(solveBreakSplit(great, 804000)?.great80, 1);
    expect(solveBreakSplit(great, 604000)?.great60, 1);
    expect(solveBreakSplit(great, 504000)?.great50, 1);
    expect(
      solveBreakSplit(PlayDetail(breaks: notes(good: 1)), 403000),
      isNotNull,
    );
    expect(solveBreakSplit(PlayDetail(breaks: notes(miss: 1)), 0), isNotNull);
    expect(
      solveBreakSplit(PlayDetail(breaks: notes(cp: 1)), 1010000),
      isNotNull,
    );
  });

  test('多解先取 GREAT 80% 最多，再取 PERFECT 75% 最多', () {
    final detail = PlayDetail(breaks: notes(p: 80, great: 2));
    expect(solveBreakSplit(detail, 997658), (
      perfect75: 40,
      perfect50: 40,
      great80: 1,
      great60: 0,
      great50: 1,
    ));
  });

  test('270 顆 BREAK 重複拆分可在一秒內完成', () {
    final detail = PlayDetail(breaks: notes(p: 150, great: 120));
    final watch = Stopwatch()..start();
    BreakSplit? result;
    for (var i = 0; i < 100; i++) {
      result = solveBreakSplit(detail, 917055);
    }
    watch.stop();
    expect(result, (
      perfect75: 150,
      perfect50: 0,
      great80: 120,
      great60: 0,
      great50: 0,
    ));
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('只有物量時，一顆失誤扣多少', () {
    final rows = lossPerNote(const [312, 45, 173, 0, 2]);
    expect(rows.map((r) => r.kind), [
      NoteKind.tap,
      NoteKind.hold,
      NoteKind.slide,
      NoteKind.breaks,
    ]);
    // 加權總數 931
    expect(rows.first.losses.last, closeTo(100 / 931, 1e-9));
    expect(rows.last.losses.first, closeTo(100 / 931 + 0.3, 1e-9));
    expect(rows.last.losses.last, closeTo(500 / 931 + 0.5, 1e-9));
  });
}
