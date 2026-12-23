import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/mock.dart' as mock;
import 'package:mai_app/domain/history.dart';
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

Play _play(DateTime at, {bool best = false, double achievement = 99.0}) => Play(
  playedAt: at,
  chart: _chart,
  achievement: achievement,
  isNewBest: best,
);

void main() {
  final now = DateTime(2026, 12, 22, 12);

  group('summarizeHistory', () {
    test('近 7 天的場次、首數，和總場次', () {
      final plays = [
        // 今天 10:00 一場 3 首
        for (var i = 0; i < 3; i++) _play(DateTime(2026, 12, 22, 10, i * 5)),
        // 6 天前一場 2 首
        _play(DateTime(2026, 12, 16, 20)),
        _play(DateTime(2026, 12, 16, 20, 5)),
        // 剛好 7 天前 12:00 開始（邊界，算在內）1 首
        _play(DateTime(2026, 12, 15, 12)),
        // 7 天又 1 分鐘前（不算）4 首
        for (var i = 0; i < 4; i++)
          _play(DateTime(2026, 12, 15, 11, 59 + i * 5)),
      ];
      final sessions = splitSessions(plays);
      // 15 日 11:59 那場和 12:00 只差 1 分鐘，會併成同一場（開始 11:59）。
      expect(sessions, hasLength(3));
      final s = summarizeHistory(sessions, now: now);
      expect(s.totalSessions, 3);
      expect(s.recentSessions, 2);
      expect(s.recentPlays, 5);
    });

    test('分開的邊界場次：剛好 7 天前開始的算、早 1 分鐘的不算', () {
      final sessions = splitSessions([
        _play(DateTime(2026, 12, 15, 12)),
        _play(DateTime(2026, 12, 15, 9)),
        _play(DateTime(2026, 12, 15, 9, 5)),
      ]);
      final s = summarizeHistory(sessions, now: now);
      expect(s.totalSessions, 2);
      expect(s.recentSessions, 1);
      expect(s.recentPlays, 1);
    });

    test('可改天數；空清單全是 0', () {
      final sessions = splitSessions([
        _play(DateTime(2026, 12, 21, 10)), // 26 小時前
        _play(DateTime(2026, 12, 10, 20)),
      ]);
      expect(summarizeHistory(sessions, now: now, days: 1).recentSessions, 0);
      expect(summarizeHistory(sessions, now: now, days: 2).recentSessions, 1);
      expect(summarizeHistory(sessions, now: now, days: 30).recentSessions, 2);
      final empty = summarizeHistory(const [], now: now);
      expect(
        [empty.recentSessions, empty.recentPlays, empty.totalSessions],
        [0, 0, 0],
      );
    });

    test('和 sessionsWithinDays 一致（假資料）', () {
      final fixedNow = DateTime(2026, 12, 22, 23);
      final sessions = splitSessions(mock.buildMockPlays(fixedNow));
      final recent = sessionsWithinDays(sessions, 7, now: fixedNow);
      final s = summarizeHistory(sessions, now: fixedNow);
      expect(s.recentSessions, recent.length);
      expect(s.recentPlays, recent.fold<int>(0, (n, x) => n + x.plays.length));
      expect(s.totalSessions, sessions.length);
    });
  });

  test('newBestPlays：只留新紀錄，照遊玩順序', () {
    final t = DateTime(2026, 12, 20, 20);
    final session = splitSessions([
      _play(t, achievement: 97),
      _play(t.add(const Duration(minutes: 5)), best: true, achievement: 98),
      _play(t.add(const Duration(minutes: 10))),
      _play(t.add(const Duration(minutes: 15)), best: true, achievement: 100),
    ]).single;
    expect([for (final p in newBestPlays(session)) p.achievement], [98, 100]);
  });

  test('sessionDateLabel：月/日（星期）', () {
    expect(sessionDateLabel(DateTime(2026, 12, 22, 20)), '12/22（二）');
    expect(sessionDateLabel(DateTime(2026, 12, 20)), '12/20（日）');
    expect(sessionDateLabel(DateTime(2027, 1, 2)), '1/2（六）');
  });
}
