import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';

/// 每一區的去個資 fixture 和它的假資料（兩區共用同一組測試）。
const _fixtures = {
  NetRegion.jp: (
    file: 'test/fixtures/player_jp.html',
    expected: NetPlayer(
      name: 'ＴＥＳＴＰＬＡＹＥＲ',
      rating: 12345,
      title: 'テストの称号',
      titleRarity: 'Gold',
      stars: 7,
      iconUrl:
          'https://maimaidx.jp/maimai-mobile/img/Icon/0123456789abcdef.png',
      courseRankImageUrl:
          'https://maimaidx.jp/maimai-mobile/img/course/course_rank_test.png',
      classRankImageUrl:
          'https://maimaidx.jp/maimai-mobile/img/class/class_rank_test.png',
      ratingBaseImageUrl: 'https://maimaidx.jp/maimai-mobile/img/rating_base_bronze.png?ver=1.70',
    ),
  ),
  NetRegion.intl: (
    file: 'test/fixtures/player_intl.html',
    expected: NetPlayer(
      name: 'ＴＥＳＴＰＬＡＹＥＲ',
      rating: 12345,
      title: 'テストの称号',
      titleRarity: 'Silver',
      stars: 7,
      iconUrl: 'https://maimaidx-eng.com/maimai-mobile/img/Icon/0123456789abcdef.png',
      courseRankImageUrl: 'https://maimaidx-eng.com/maimai-mobile/img/course/course_rank_test.png',
      classRankImageUrl: 'https://maimaidx-eng.com/maimai-mobile/img/class/class_rank_test.png',
      ratingBaseImageUrl: 'https://maimaidx-eng.com/maimai-mobile/img/rating_base_bronze.png?ver=1.65',
    ),
  ),
};

void main() {
  for (final MapEntry(key: region, value: f) in _fixtures.entries) {
    group('parseNetPlayer（${region.name}：${f.file}）', () {
      final html = File(f.file).readAsStringSync();
      final e = f.expected;

      test('玩家名稱和 Rating', () {
        final p = parseNetPlayer(html);
        expect(p.name, e.name);
        expect(p.rating, e.rating);
      });

      test('額外欄位：稱號、稀有度、星數、頭像、段位、階級、Rating 框', () {
        final p = parseNetPlayer(html);
        expect(p.title, e.title);
        expect(p.titleRarity, e.titleRarity);
        expect(p.stars, e.stars);
        expect(p.iconUrl, e.iconUrl);
        expect(p.courseRankImageUrl, e.courseRankImageUrl);
        expect(p.classRankImageUrl, e.classRankImageUrl);
        expect(p.ratingBaseImageUrl, e.ratingBaseImageUrl);
      });

      test('首頁不會被當成登入頁', () {
        expect(netLooksLikeLoginPage(html), isFalse);
      });

      test('額外的區塊拿掉也不會失敗，只是變 null', () {
        final stripped = html
            .replaceAll(
              RegExp(r'<div class="trophy_block[\s\S]*?</div>\s*</div>'),
              '',
            )
            .replaceAll(
              RegExp(
                r'<img[^>]*(/img/(Icon|course|class)/|rating_base_|icon_star)[^>]*>',
              ),
              '',
            );
        final p = parseNetPlayer(stripped);
        expect(p.name, e.name);
        expect(p.rating, e.rating);
        expect(p.title, isNull);
        expect(p.titleRarity, isNull);
        expect(p.stars, isNull);
        expect(p.iconUrl, isNull);
        expect(p.courseRankImageUrl, isNull);
        expect(p.classRankImageUrl, isNull);
        expect(p.ratingBaseImageUrl, isNull);
      });

      test('名稱或 Rating 不見了丟 FormatException', () {
        expect(
          () => parseNetPlayer(
            html.replaceAll(
              RegExp(r'<div class="name_block[^>]*>[^<]*</div>'),
              '',
            ),
          ),
          throwsFormatException,
        );
        expect(
          () => parseNetPlayer(
            html.replaceAll(
              RegExp(r'<div class="rating_block">[^<]*</div>'),
              '<div class="rating_block">-</div>',
            ),
          ),
          throwsFormatException,
        );
      });
    });
  }

  group('parseNetPlayer（最小頁面）', () {
    test('空白合併、Rating 可以有千分位逗號', () {
      final p = parseNetPlayer(
        '<div class="name_block f_l">  ＡＢＣ\n </div>'
        '<div class="rating_block"> 15,234 </div>',
      );
      expect(p.name, 'ＡＢＣ');
      expect(p.rating, 15234);
      expect(p.title, isNull);
      expect(p.stars, isNull);
    });

    test('toString 不含玩家名稱和稱號', () {
      const p = NetPlayer(name: 'ＡＢＣ', rating: 1, title: '称号');
      expect(p.toString(), isNot(contains('ＡＢＣ')));
      expect(p.toString(), isNot(contains('称号')));
    });

    test('空頁面丟 FormatException', () {
      expect(() => parseNetPlayer(''), throwsFormatException);
      expect(
        () => parseNetPlayer('<div class="name_block">a</div>'),
        throwsFormatException,
      );
    });
  });
}
