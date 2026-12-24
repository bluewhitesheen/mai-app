// 匯出書籤（tool/bookmarklet/，T14b）：建置產物，和書籤做出來的匯出檔。
// 書籤在瀏覽器裡的行為由 tool/bookmarklet/verify.mjs 檢查，不在這裡。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_playlog_fetcher.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';

import '../support/fixture_privacy.dart';

String _fixture(String name) =>
    File('test/fixtures/$name.html').readAsStringSync();

/// 跟 build.mjs 一樣：去掉整行註解、行首空白和空行。
String _strip(String name, String separator) =>
    File('tool/bookmarklet/src/$name')
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('//'))
        .join(separator);

/// parser 的結果沒有定義 ==，攤成 record 比對。
Object _player(String html) {
  final p = parseNetPlayer(html);
  return (
    p.name,
    p.rating,
    p.title,
    p.titleRarity,
    p.stars,
    p.iconUrl,
    p.courseRankImageUrl,
    p.classRankImageUrl,
  );
}

List<Object> _records(String html, String difficulty) {
  final page = parseNetRecordPage(html, difficulty: difficulty);
  return [
    (page.listedTotal, page.records.length),
    for (final r in page.records)
      (
        (r.title, r.difficulty, r.type, r.level, r.category),
        (r.achievement, r.dxScore, r.dxScoreMax, r.fc, r.fs),
      ),
  ];
}

List<Object> _plays(String html) => [
  for (final p in parseNetPlaylog(html))
    (
      (p.playedAt, p.track, p.title, p.type, p.difficulty, p.level),
      (p.achievement, p.dxScore, p.dxScoreMax, p.fc, p.fs),
      (p.isNewBest, p.imageName),
    ),
];

void main() {
  group('assets/bookmarklet.txt', () {
    final text = File('assets/bookmarklet.txt').readAsStringSync();

    test('放得進 Android 的書籤欄位（5000 字元會被切掉），留 100 字元餘裕', () {
      expect(text.length, lessThanOrEqualTo(4900));
    });

    test('只有一行，沒有會被改掉的字元', () {
      expect(text, startsWith('javascript:void%20'));
      expect(text, matches(RegExp(r'^[\x21-\x7e]+$')));
      expect(text, isNot(contains(RegExp('[<>"\'`#\\\\]'))));
      expect(text, isNot(contains(RegExp('%(?![0-9A-F]{2})'))));
    });

    test('跟原始碼一致（不是就重跑 node tool/bookmarklet/build.mjs）', () {
      final split = text.lastIndexOf('.') + 1;
      expect(
        Uri.decodeComponent(text.substring('javascript:'.length, split)),
        _strip('loader.js', ''),
      );
      expect(text[split], 'Z');
      final packed = text
          .substring(split + 1)
          .replaceAll(r'$', '+')
          .replaceAll('_', '/');
      expect(
        // 結尾可能有建置時補的換行。
        utf8.decode(gzip.decode(base64.decode(packed))).trimRight(),
        _strip('main.js', '\n'),
      );
    });
  });

  test('innerHTML 只用一次，而且只放固定字串（官網內容不能變成面板的 HTML）', () {
    final source = _strip('main.js', '\n');
    expect(
      RegExp('innerHTML|outerHTML|insertAdjacentHTML|document.write')
          .allMatches(source),
      hasLength(1),
    );
    expect(
      source,
      matches(RegExp(r"root\.innerHTML = '[^'\n]*' \+\n'[^'\n]*';\n")),
    );
  });

  group('test/fixtures/export_intl.txt（書籤做出來的匯出檔）', () {
    final data = jsonDecode(
      utf8.decode(
        gzip.decode(File('test/fixtures/export_intl.txt').readAsBytesSync()),
      ),
    ) as Map<String, dynamic>;
    final pages = (data['pages'] as List).cast<Map<String, dynamic>>();
    final html = [for (final p in pages) p['html'] as String];

    /// 書籤抓的時候假官網回的 fixture，照順序。
    const recordFixtures = [
      'record_jp_basic',
      'record_jp_advanced',
      'record_jp_expert',
      'record_jp_master',
      'record_intl_remaster',
    ];

    test('格式欄位', () {
      expect(data.keys, ['format', 'version', 'host', 'exportedAt', 'pages']);
      expect(data['format'], 'mai-app-export');
      expect(data['version'], 1);
      expect(data['host'], NetRegion.intl.host);
      expect(DateTime.parse(data['exportedAt'] as String).isUtc, isTrue);
      for (final p in pages) {
        expect(p.keys, ['path', 'html']);
      }
    });

    test('抓的頁面和順序跟 app 自己抓的一致', () {
      final expected = [
        netPageUrl(NetRegion.intl, netHomePagePath),
        for (final spec in netRecordPages)
          netPageUrl(NetRegion.intl, netRecordListPath, query: spec.query),
        netPageUrl(NetRegion.intl, netPlaylogPath),
      ];
      expect(
        [for (final p in pages) p['path']],
        [
          for (final u in expected)
            u.hasQuery ? '${u.path}?${u.query}' : u.path,
        ],
      );
    });

    test('解析結果跟直接解析原本的 fixture 一樣', () {
      expect(_player(html.first), _player(_fixture('player_intl')));
      for (final (i, spec) in netRecordPages.indexed) {
        final got = _records(html[i + 1], spec.difficulty);
        expect(got.length, greaterThan(10));
        expect(got, _records(_fixture(recordFixtures[i]), spec.difficulty));
      }
      final plays = _plays(html.last);
      expect(plays, isNotEmpty);
      expect(plays, _plays(_fixture('playlog_intl')));
    });

    test('表單的 token 被清空後，解析結果不變', () {
      // verify.mjs 檢查過書籤清空後就是這個樣子。
      String withToken(String h) => h
          .replaceAll(
            '</form>',
            '<input type="hidden" name="token" value="" /></form>',
          )
          .replaceAll(
            '</body>',
            '<form><input type="hidden" name="token" value="" /></form></body>',
          );
      expect(_player(withToken(html.first)), _player(html.first));
      for (final (i, spec) in netRecordPages.indexed) {
        expect(
          _records(withToken(html[i + 1]), spec.difficulty),
          _records(html[i + 1], spec.difficulty),
        );
      }
      expect(_plays(withToken(html.last)), _plays(html.last));
    });

    test('解開後的內容沒有真實帳號的資料', () {
      for (final p in pages) {
        expectNoPersonalData(p['path'] as String, p['html'] as String);
      }
    });
  });
}
