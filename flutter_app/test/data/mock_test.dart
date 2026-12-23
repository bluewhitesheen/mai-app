import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/mock.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/sessions.dart';

void main() {
  test('譜面與最佳成績的數量、對應', () {
    expect(charts, hasLength(21));
    expect(charts.map((c) => c.id).toSet(), hasLength(21));
    expect(charts.where((c) => c.isNew), hasLength(6));
    expect(bestRecords, hasLength(20));
    expect(recordByChartId.containsKey('c5'), isFalse); // CHAOS 未遊玩
    final first = recordByChartId['c0']!;
    expect(first.chart.title, 'マツヨイナイトバグ');
    expect(first.achievement, 100.5113);
    expect(first.combo, ComboMark.fc);
    expect(recordByChartId['c14']!.combo, ComboMark.ap);
  });

  test('B50 可以算', () {
    final b50 = computeB50(bestRecords);
    expect(b50.old, hasLength(14));
    expect(b50.fresh, hasLength(6));
    expect(b50.total, greaterThan(0));
  });

  test('假遊玩紀錄和原型（JS 版）用同一個亂數序列', () {
    // 期望值是用同樣的演算法在 Node 跑出來的（今天 = 2026-12-22）。
    final now = DateTime(2026, 12, 22, 15);
    final today = DateTime(2026, 12, 22);
    final ps = buildMockPlays(now);
    int minutes(Play p) => p.playedAt.difference(today).inMinutes;

    expect(ps, hasLength(138));
    expect(ps.where((p) => p.isNewBest), hasLength(21));
    expect(minutes(ps[0]), -85226);
    expect(ps[0].chart.id, 'c7');
    expect(ps[0].achievement, closeTo(96.120620, 1e-6));
    expect(ps[1].chart.id, 'c18');
    expect(ps[1].isNewBest, isTrue);
    expect(minutes(ps.last), -1646);
    expect(ps.last.chart.id, 'c5');

    // 同一天跑兩次結果一樣
    expect(
      buildMockPlays(now).map((p) => p.achievement),
      ps.map((p) => p.achievement),
    );
    // 都在今天之前，能切出場次
    expect(ps.every((p) => p.playedAt.isBefore(today)), isTrue);
    expect(splitSessions(ps), isNotEmpty);
  });

  test('player', () {
    expect(player.name, 'NIGHTOWL');
    expect(player.lastSync.isBefore(DateTime.now()), isTrue);
  });
}
