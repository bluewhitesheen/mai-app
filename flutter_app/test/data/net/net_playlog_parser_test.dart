import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';

/// 去個資的國際版最近遊玩紀錄頁：內容全部是假的（見 fixture 開頭的註解）。
/// 日版拿到真實頁面後加一份 `playlog_jp.html`。
final _html = File('test/fixtures/playlog_intl.html').readAsStringSync();

/// fixture 最舊一筆的時間：頁面上寫 2001/09/09 10:46（日本時間）。
final _t0 = DateTime.utc(2001, 9, 9, 1, 46, 40);

void main() {
  final plays = parseNetPlaylog(_html);

  test('筆數和順序（新的在前）；曲名去掉排版空白、解開 entity、留全形空白', () {
    expect(
      [for (final p in plays) (p.track, p.title)],
      [
        (1, 'Fraq'),
        (4, 'Link'),
        (3, 'Link'),
        (2, 'GET!! 夢&DREAM'),
        (1, '\u3000'),
        (3, "テスト用の'存在しない曲'"),
        (2, 'Saika'),
        (1, 'Saika'),
      ],
    );
  });

  test('時間用 idx 的 unix 秒（UTC，精確到秒）', () {
    expect(plays.every((p) => p.playedAt.isUtc), isTrue);
    expect(
      [for (final p in plays) p.playedAt.difference(_t0).inSeconds],
      [90000, 3015, 2990, 2700, 2400, 600, 241, 0],
    );
  });

  test('難度、類型、等級', () {
    expect(
      [for (final p in plays) (p.difficulty, p.type, p.level)],
      [
        ('master', 'dx', '13+'),
        ('expert', 'std', '12+'),
        ('expert', 'std', '10+'),
        ('master', 'dx', '12'),
        ('master', 'dx', '12+'),
        ('basic', 'dx', '4'),
        ('advanced', 'dx', '7+'),
        ('master', 'dx', '12+'),
      ],
    );
  });

  test('達成率（含沒通關的）、DX Score、FC／SYNC 換成成績清單頁的代碼', () {
    expect(
      [
        for (final p in plays)
          (p.achievement, p.dxScore, p.dxScoreMax, p.fc, p.fs),
      ],
      [
        (981234, 1234, 1500, null, null),
        (1000101, 1001, 1100, 'fcp', 'fdx'),
        (995005, 990, 1100, 'fc', 'fsp'),
        (799999, 700, 1500, null, 'sync'),
        (1010000, 2000, 2000, 'app', 'fs'),
        (1005000, 300, 303, 'ap', null),
        (970000, 500, 600, null, null),
        (50203, 99, 1800, null, null),
      ],
    );
  });

  test('新紀錄只看達成率的，DX Score 的不算；封面檔名', () {
    // 第 7 筆只刷新了 DX Score
    expect(
      [for (final p in plays) p.isNewBest],
      [false, true, false, false, true, true, false, false],
    );
    expect(plays.first.imageName, '0000000000000001.png');
    expect(plays[1].imageName, isNot(plays[2].imageName));
  });

  test('不會被當成登入頁；toString 不含內容', () {
    expect(netLooksLikeLoginPage(_html), isFalse);
    expect('${plays.first}', 'NetPlay(dx master)');
  });

  test('選填的讀不到就是 null，不影響其他欄位', () {
    final stripped = parseNetPlaylog(
      _html
          .replaceAll('/img/Music/', '/img/Other/')
          .replaceAll(RegExp(r'<img[^>]*class="h_35 m_5 f_l"/>'), ''),
    );
    expect(stripped, hasLength(plays.length));
    expect(stripped.every((p) => p.imageName == null && p.fc == null), isTrue);
    expect(stripped.first.achievement, plays.first.achievement);
  });

  test('宴（推測的結構）：類型固定 utage，不用類型圖示和 DX Score', () {
    final utage = parseNetPlaylog(
      _html
          .replaceFirst('/diff_master.png', '/diff_utage.png')
          .replaceFirst(RegExp(r'<img[^>]*playlog_music_kind_icon"/>'), '')
          .replaceFirst('1,234 / 1,500', '-'),
    ).first;
    expect((utage.type, utage.difficulty), ('utage', 'utage'));
    expect(utage.dxScore, isNull);
    expect(utage.achievement, 981234);
  });

  test('還沒玩過的帳號：是遊玩紀錄頁但沒有任何一筆，回空的', () {
    expect(
      parseNetPlaylog('<img src="https://x/img/title_playlog.png" />'),
      isEmpty,
    );
  });

  group('結構跟預期的不同就丟 FormatException，不默默少筆', () {
    void bad(String html) =>
        expect(() => parseNetPlaylog(html), throwsFormatException);

    test('不是這個頁面', () {
      bad('');
      bad('<html><body><p>hi</p></body></html>');
    });

    test('筆數對不起來（一筆或全部的區塊改名）', () {
      bad(_html.replaceFirst('playlog_top_container', 'x'));
      bad(_html.replaceAll('playlog_top_container', 'x'));
      bad(_html.replaceFirst('/record/playlogDetail/', '/x/'));
    });

    test('缺時間、TRACK、難度、類型、等級、曲名', () {
      bad(_html.replaceFirst('name="idx"', 'name="x"'));
      bad(_html.replaceFirst('7,1000090000', '7'));
      bad(_html.replaceFirst('2001/09/10 11:46', ''));
      bad(_html.replaceFirst('TRACK 01', ''));
      bad(_html.replaceFirst('/diff_master.png', '/diff_new.png'));
      bad(_html.replaceFirst('/music_dx.png', '/music_new.png'));
      bad(_html.replaceFirst('playlog_level_icon', 'x'));
      bad(_html.replaceFirst('\t\t\t\tFraq\n', ''));
    });

    test('達成率或 DX Score 讀不懂', () {
      bad(_html.replaceFirst('.1234%', '%'));
      bad(_html.replaceFirst('1,234 / 1,500', '- / -'));
    });

    test('idx 的時間跟頁面上的（日本時間）對不起來', () {
      // 差一分鐘、差一小時（例如頁面改成顯示台灣時間）
      bad(_html.replaceFirst('2001/09/10 11:46', '2001/09/10 11:45'));
      bad(_html.replaceFirst('2001/09/10 11:46', '2001/09/10 10:46'));
    });

    test('同一筆出現兩次', () {
      final start = _html.indexOf('<div class="p_10 t_l f_0 v_b">');
      final end = _html.indexOf('<div class="p_10 t_l f_0 v_b">', start + 1);
      final first = _html.substring(start, end);
      bad(_html.replaceFirst(first, first + first));
    });
  });
}
