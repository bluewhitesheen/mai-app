import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_play_detail_parser.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/domain/play_detail.dart';

void main() {
  final html = File('test/fixtures/playlog_detail_intl.html')
      .readAsStringSync();
  NetPlay play({int track = 4, int achievement = 974095, int minute = 46}) =>
      NetPlay(
        // 日本時間 10:46:40
        playedAt: DateTime.utc(2001, 9, 9, 1, minute, 40),
        track: track,
        title: 'Fraq',
        type: 'std',
        difficulty: 'master',
        level: '13+',
        achievement: achievement,
      );

  test('讀出每種音符的判定數、FAST／LATE、連擊', () {
    expect(
      parseNetPlayDetail(html, play: play()),
      const PlayDetail(
        tap: NoteJudgements(
          criticalPerfect: 156,
          perfect: 127,
          great: 24,
          good: 2,
          miss: 3,
        ),
        hold: NoteJudgements(
          criticalPerfect: 28,
          perfect: 16,
          great: 1,
          good: 0,
          miss: 0,
        ),
        slide: NoteJudgements(
          criticalPerfect: 157,
          perfect: 0,
          great: 4,
          good: 11,
          miss: 1,
        ),
        breaks: NoteJudgements(
          criticalPerfect: 1,
          perfect: 1,
          great: 0,
          good: 0,
          miss: 0,
        ),
        fast: 84,
        late: 102,
        maxCombo: 371,
        maxComboTotal: 532,
        maxSync: 544,
        maxSyncTotal: 1064,
      ),
    );
  });

  test('一個人玩的 MAX SYNC 是「―」', () {
    final d = parseNetPlayDetail(
      html.replaceFirst('544/1064', '―'),
      play: play(),
    );
    expect((d.maxSync, d.maxSyncTotal, d.maxCombo), (null, null, 371));
  });

  test('不是同一筆就丟錯：TRACK、時間、達成率', () {
    for (final other in [
      play(track: 3),
      play(minute: 47),
      play(achievement: 974096),
    ]) {
      expect(
        () => parseNetPlayDetail(html, play: other),
        throwsFormatException,
      );
    }
  });

  test('改版就丟錯', () {
    for (final bad in [
      '<html></html>',
      html.replaceFirst('playlog/hold.png', 'playlog/x.png'),
      html.replaceFirst('<td>127</td>', '<td>?</td>'),
      html.replaceFirst('<td>127</td>', ''),
    ]) {
      expect(
        () => parseNetPlayDetail(bad, play: play()),
        throwsFormatException,
      );
    }
  });
}
