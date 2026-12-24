// 檢查 test/fixtures/ 的 HTML 沒有殘留真實帳號的資料。這裡不能寫出真實的值，
// 所以檢查的是「每個可能帶個資的位置，都是我們自己編的假值」。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// [pattern] 的第一個 group 只能是 [allowed] 裡的值。
void _only(String file, String html, RegExp pattern, Set<String> allowed) {
  for (final m in pattern.allMatches(html)) {
    expect(allowed, contains(m.group(1)!.trim()), reason: '$file：$pattern');
  }
}

void main() {
  final files = Directory('test/fixtures')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.html'))
      .toList();

  test('有 fixture 可以檢查', () => expect(files.length, greaterThan(7)));

  for (final file in files) {
    final name = file.uri.pathSegments.last;
    test(name, () {
      final html = file.readAsStringSync();
      expect(html, contains(RegExp('去個資|去識別化')), reason: '開頭要說明哪些是假的');

      // 程式、追蹤碼、token、明細連結
      for (final banned in [
        RegExp('<script|<iframe', caseSensitive: false),
        RegExp(r'googletagmanager|google-analytics|GTM-|UA-\d|"G-'),
        RegExp(r'name="?token', caseSensitive: false),
        RegExp('friendCode|friend_code|idx=', caseSensitive: false),
        // 真的 idx、token 是很長的十六進位＋base64
        RegExp('[0-9A-Za-z+/]{40,}={0,2}"'),
        RegExp('[0-9a-f]{32}'),
      ]) {
        expect(html, isNot(contains(banned)), reason: '$banned');
      }

      // 玩家資料
      _only(name, html, RegExp(r'class="name_block[^>]*>([^<]*)<'), {
        'ＴＥＳＴＰＬＡＹＥＲ',
      });
      _only(name, html, RegExp(r'class="rating_block">([^<]*)<'), {'12345'});
      _only(
        name,
        html,
        RegExp(r'class="trophy_inner_block[^>]*>\s*<span>([^<]*)<'),
        {'テストの称号'},
      );
      _only(name, html, RegExp(r'class="comment_block[^>]*>([^<]*)<'), {
        'テストのコメント',
      });
      _only(
        name,
        html,
        RegExp('/img/(?:Icon|Chara|Frame|NamePlate|Partner)/([^"]*)"'),
        {'0123456789abcdef.png', 'fedcba9876543210.png'},
      );
      _only(
        name,
        html,
        RegExp('/img/(?:course/course_rank|class/class_rank)_([^"]*)"'),
        {'test.png'},
      );

      // 封面檔名用流水號，看不出是哪首歌
      for (final m in RegExp('/img/Music/([^"]*)"').allMatches(html)) {
        expect(m.group(1), matches(RegExp(r'^0{12}\d{4}\.png$')));
      }
      // 日期和 unix 時間都在 2000～2001 年
      for (final m in RegExp(r'\b(20\d\d)/\d\d/\d\d').allMatches(html)) {
        expect({'2000', '2001'}, contains(m.group(1)));
      }
      for (final m in RegExp(r'name="idx" value="([^"]*)"').allMatches(html)) {
        expect(
          m.group(1),
          matches(RegExp(r'^(0|FAKE-IDX-\d{4}|\d,10000\d{5})$')),
        );
      }
    });
  }
}
