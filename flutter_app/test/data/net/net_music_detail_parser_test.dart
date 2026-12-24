import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_music_detail_parser.dart';

String _fixture(String name) =>
    File('test/fixtures/music_detail_$name.html').readAsStringSync();

void main() {
  test('宴的類別不含漢字與 Buddy', () {
    final d = parseNetMusicDetail(_fixture('intl_utage'));
    expect(
      (d.type, d.title, d.category, d.level),
      ('utage', '[協]ラグトレイン', '宴会場', '13?'),
    );
    expect(d.charts['utage']!.playCount, 12);
  });
  final html = _fixture('intl');

  Matcher throwsFormat(String message) =>
      throwsA(isA<FormatException>().having((e) => e.message, 'm', message));

  test('國際版：曲名、類型、類別、封面、玩過的難度', () {
    final d = parseNetMusicDetail(html);
    expect((d.title, d.type, d.category), ('Fraq', 'dx', 'maimai'));
    expect(d.imageName, '0000000000000001.png');
    // BASIC、ADVANCED 沒玩過：不在裡面，不是 0 次
    expect(d.charts.keys, ['expert', 'master']);
    expect(d.charts['expert']!.playCount, 3);
    expect(d.charts['master']!.playCount, 1024);
  });

  test('時間是日本時間，轉成絕對時間（會跨日）', () {
    final d = parseNetMusicDetail(html);
    // 日本 2001/09/10 00:46 = UTC 前一天 15:46
    final expert = d.charts['expert']!.lastPlayedAt;
    expect(expert.isUtc, isTrue);
    expect(expert, DateTime.utc(2001, 9, 9, 15, 46));
    expect(d.charts['master']!.lastPlayedAt, DateTime.utc(2001, 9, 9, 14, 5));
  });

  test('STD、同名歌 Link：類別照頁面原樣', () {
    final d = parseNetMusicDetail(_fixture('intl_link'));
    expect((d.title, d.type), ('Link', 'std'));
    expect(d.category, 'niconico＆VOCALOID™');
    expect(d.charts.keys, ['master']);
  });

  test('不看標籤文字：日文標籤、兩列對調、「12回」也讀得懂', () {
    final jp = html
        .replaceAll('maimaidx-eng.com', 'maimaidx.jp')
        .replaceAllMapped(
          RegExp(
            r'<tr>\s*<td>Last played date：</td>\s*(<td>.*?</td>)\s*</tr>\s*'
            r'<tr>\s*<td>PLAY COUNT：</td>\s*<td>(.*?)</td>\s*</tr>',
          ),
          (m) =>
              '<tr><td>プレイ回数：</td><td>${m[2]}回</td></tr>'
              '<tr><td>最終プレイ日時：</td>${m[1]}</tr>',
        );
    expect(jp, isNot(contains('PLAY COUNT')));
    final d = parseNetMusicDetail(jp);
    expect(d.charts['master']!.playCount, 1024);
    expect(d.charts['master']!.lastPlayedAt, DateTime.utc(2001, 9, 9, 14, 5));
  });

  test('曲名不 trim：全形空白的歌', () {
    final d = parseNetMusicDetail(html.replaceFirst('>Fraq<', '>　<'));
    expect(d.title, '　');
  });

  test('一個難度都沒玩過：是空的，不是錯誤', () {
    final none = html.replaceAll(
      RegExp(r'<div id="(expert|master)" class="music_\w+_score_back[^>]*>'),
      '<div>',
    );
    expect(parseNetMusicDetail(none).charts, isEmpty);
  });

  test('有成績但官方的次數是 0：照官方的，不是錯誤', () {
    final d = parseNetMusicDetail(
      html.replaceFirst('<td>3</td>', '<td>0</td>'),
    );
    expect(d.charts['expert']!.playCount, 0);
    expect(d.charts, hasLength(2));
  });

  test('讀不懂就丟 FormatException', () {
    for (final (from, to, message) in [
      ('music_detail_table', 'x', '找不到歌曲資料的區塊'),
      ('>Fraq<', '><', '找不到曲名'),
      ('music_dx.png" class="f_l h_20"', 'x.png"', '找不到譜面類型'),
      ('2001/09/10 00:46', '-', '讀不懂最後遊玩時間'),
      ('2001/09/10 00:46', '2001/13/10 00:46', '讀不懂最後遊玩時間'),
      ('2001/09/10 00:46', '2001/02/30 00:46', '讀不懂最後遊玩時間'),
      ('<td>3</td>', '<td>many</td>', '讀不懂遊玩次數'),
      ('<td>3</td>', '<td>3</td><td>4</td>', '讀不懂遊玩次數'),
      ('music_expert_score_back', 'music_utage_score_back', '認不得的難度'),
      ('music_expert_score_back', 'music_master_score_back', '同一個難度出現兩次'),
    ]) {
      expect(html, contains(from));
      expect(
        () => parseNetMusicDetail(html.replaceFirst(from, to)),
        throwsFormat(message),
        reason: '$from → $to',
      );
    }
    expect(() => parseNetMusicDetail(''), throwsFormat('找不到歌曲資料的區塊'));
  });

  test('toString 不含曲名、次數', () {
    final d = parseNetMusicDetail(html);
    final text = '$d ${d.charts.values}';
    for (final s in ['Fraq', '1024', '2001']) {
      expect(text, isNot(contains(s)));
    }
  });
}
