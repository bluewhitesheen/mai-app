import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/history.dart';
import 'package:mai_app/domain/play.dart';

Play _play(
  DateTime time, {
  int track = 0,
  String title = '測試曲',
  String? id,
  bool best = false,
}) => Play(
  playedAt: time,
  chart: null,
  title: title,
  songId: id,
  achievement: 99,
  track: track,
  isNewBest: best,
);

void main() {
  final start = DateTime(2026, 12, 25, 12);
  Play at(int minute, [int track = 0]) =>
      _play(start.add(Duration(minutes: minute)), track: track);

  test('空清單與未知 TRACK 的預設值', () {
    expect(groupPlayDays([], startHour: 0), isEmpty);
    final play = Play(
      playedAt: start,
      chart: null,
      title: '測試曲',
      achievement: 99,
    );
    expect(play.track, 0);
    final day = groupPlayDays([play], startHour: 0).single;
    expect(day.date, DateTime(2026, 12, 25));
    expect(day.credits.single.plays, [play]);
  });

  test('缺號照留，TRACK 重複或倒退就另開一道', () {
    final plays = [at(0, 2), at(1, 4), at(2, 4), at(3, 1), at(4, 3)];
    final day = groupPlayDays(plays.reversed.toList(), startHour: 0).single;
    expect(day.credits.map((c) => c.plays), [
      plays.sublist(3),
      [plays[2]],
      plays.sublist(0, 2),
    ]);
  });

  test('同時間依 TRACK、輸入順序，重複編號可切出同時開始的道', () {
    final three = at(0, 3);
    final first = at(0, 1);
    final second = at(0, 1);
    final zero = at(0);
    final day = groupPlayDays([
      three,
      first,
      second,
      zero,
    ], startHour: 0).single;
    expect(day.credits.map((c) => c.plays), [
      [second, three],
      [zero, first],
    ]);
    expect(day.credits.first.start, day.credits.last.start);
  });

  test('未知 TRACK 只看間隔，後續已知 TRACK 仍與前一筆已知比較', () {
    final a = at(0, 2);
    final b = at(1);
    final c = at(2, 2);
    final d = at(3);
    final e = at(4, 4);
    final day = groupPlayDays([a, b, c, d, e], startHour: 0).single;
    expect(day.credits.map((c) => c.plays), [
      [c, d, e],
      [a, b],
    ]);
  });

  test('間隔剛好 20 分鐘可接續，超過一秒就切開並重設 TRACK', () {
    final a = at(0, 4);
    final b = at(20);
    final c = _play(start.add(const Duration(minutes: 40, seconds: 1)));
    final d = at(41, 2);
    final e = at(61, 3);
    final f = at(82, 4);
    final day = groupPlayDays([a, b, c, d, e, f], startHour: 0).single;
    expect(day.credits.map((c) => c.plays), [
      [f],
      [c, d, e],
      [a, b],
    ]);
    expect(day.credits[1].start, c.playedAt);
    expect(day.credits[1].end, e.playedAt);
  });

  test('一道跨換日歸第一首，日與道新的在前', () {
    final a = _play(DateTime(2026, 1, 1, 3, 59), track: 1);
    final b = _play(DateTime(2026, 1, 1, 4), track: 2);
    final c = _play(DateTime(2026, 1, 1, 4, 1), track: 1);
    final days = groupPlayDays([b, c, a], startHour: 4);
    expect(days.map((d) => d.date), [DateTime(2026), DateTime(2025, 12, 31)]);
    expect(days.first.credits.single.plays, [c]);
    expect(days.last.credits.single.plays, [a, b]);
    expect(groupPlayDays([a, b, c], startHour: 0).single.credits, hasLength(2));
  });

  test('首數依歌曲 ID 去重，未對應歌曲依曲名去重', () {
    final day = groupPlayDays([
      _play(start, id: 'a', title: '同名', best: true),
      _play(start, id: 'a', title: '別名'),
      _play(start, id: 'b', title: '同名'),
      _play(start, title: '同名'),
      _play(start, title: '同名', best: true),
    ], startHour: 0).single;
    expect(day.songCount, 3);
    expect(day.playCount, 5);
    expect(day.newBestCount, 2);
  });

  test('近 7 個遊玩日含今天和第六天，整道一起計入並跨日去重', () {
    final now = DateTime(2026, 12, 25, 3, 30); // 遊玩日是 12/24。
    final days = groupPlayDays([
      _play(DateTime(2026, 12, 18, 3, 59), track: 1, title: '太早'),
      _play(DateTime(2026, 12, 18, 4), track: 1),
      _play(DateTime(2026, 12, 24, 23), track: 1),
      _play(DateTime(2026, 12, 25, 3, 59), track: 1),
      _play(DateTime(2026, 12, 25, 4), track: 2, title: '跨日曲'),
      _play(DateTime(2026, 12, 25, 4, 1), track: 1, title: '下一天'),
    ], startHour: 4);
    // 03:59 與 04:00 翻日邊界以 TRACK 重複切開。
    final s = summarizeHistory(days, now: now, startHour: 4);
    expect(
      (s.recentDays, s.recentSongs, s.recentPlays, s.recentCredits),
      (2, 2, 4, 3),
    );
    final empty = summarizeHistory([], now: now, startHour: 4);
    expect(
      (
        empty.recentDays,
        empty.recentSongs,
        empty.recentPlays,
        empty.recentCredits,
      ),
      (0, 0, 0, 0),
    );
  });

  test('日期用月、日與星期', () {
    expect(playDayLabel(DateTime(2026, 12, 25)), '12/25（五）');
    expect(playDayLabel(DateTime(2026, 12, 20)), '12/20（日）');
    expect(playDayLabel(DateTime(2027, 1, 2)), '1/2（六）');
  });
}
