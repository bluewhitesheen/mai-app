import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/sessions.dart';

const _chart = Chart(
  id: 'c',
  title: 'Song',
  type: ChartType.std,
  difficulty: Difficulty.expert,
  constant: 12.5,
  isNew: false,
);

final _base = DateTime(2026, 12, 20, 14);

Play _at(int minutes) => Play(
  playedAt: _base.add(Duration(minutes: minutes)),
  chart: _chart,
  achievement: 99.0,
);

void main() {
  group('splitSessions', () {
    test('間隔剛好 30 分鐘仍算同一場，超過就切開', () {
      final sessions = splitSessions([_at(0), _at(30), _at(61)]);
      expect(sessions, hasLength(2));
      // 新的在前
      expect(sessions[0].plays, hasLength(1));
      expect(sessions[0].start, _base.add(const Duration(minutes: 61)));
      expect(sessions[1].plays, hasLength(2));
      expect(sessions[1].start, _base);
      expect(sessions[1].end, _base.add(const Duration(minutes: 30)));
    });

    test('輸入沒排序也能正確切分，場內依時間由舊到新', () {
      final sessions = splitSessions([
        _at(200),
        _at(10),
        _at(0),
        _at(190),
        _at(25),
      ]);
      expect(sessions, hasLength(2));
      expect(sessions[0].plays.map((p) => p.playedAt).toList(), [
        _base.add(const Duration(minutes: 190)),
        _base.add(const Duration(minutes: 200)),
      ]);
      expect(sessions[1].plays, hasLength(3));
      expect(sessions[1].durationMinutes, 25);
    });

    test('每一首都在 30 分鐘內接續，長時間遊玩仍算一場', () {
      final sessions = splitSessions([
        for (var m = 0; m <= 180; m += 20) _at(m),
      ]);
      expect(sessions, hasLength(1));
      expect(sessions.single.durationMinutes, 180);
    });

    test('自訂間隔', () {
      expect(splitSessions([_at(0), _at(15)], gapMinutes: 10), hasLength(2));
    });

    test('空清單', () {
      expect(splitSessions([]), isEmpty);
    });

    test('id 為開始時間的 epoch 毫秒', () {
      expect(
        splitSessions([_at(0)]).single.id,
        '${_base.millisecondsSinceEpoch}',
      );
    });
  });

  group('sessionsWithinDays', () {
    test('只留最近 N 天內開始的場次', () {
      final now = DateTime(2026, 12, 22, 12);
      final plays = [
        Play(
          playedAt: DateTime(2026, 12, 21, 20),
          chart: _chart,
          achievement: 99,
        ),
        Play(
          playedAt: DateTime(2026, 12, 15, 12),
          chart: _chart,
          achievement: 99,
        ),
        Play(
          playedAt: DateTime(2026, 12, 14, 20),
          chart: _chart,
          achievement: 99,
        ),
      ];
      final recent = sessionsWithinDays(splitSessions(plays), 7, now: now);
      expect(recent.map((s) => s.start).toList(), [
        DateTime(2026, 12, 21, 20),
        DateTime(2026, 12, 15, 12),
      ]);
    });
  });
}
