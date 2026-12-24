// 讀匯出書籤的成績檔（T14c）。正常的檔案用 test/fixtures/export_intl.txt，
// 壞掉的在這裡從它改出來。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';

const _fixturePath = 'test/fixtures/export_intl.txt';
final Uint8List _fixture = File(_fixturePath).readAsBytesSync();

/// fixture 解開後的 JSON，每次都是新的一份，可以直接改。
Map<String, dynamic> _json() =>
    jsonDecode(utf8.decode(gzip.decode(_fixture))) as Map<String, dynamic>;

List<dynamic> _pages(Map<String, dynamic> data) => data['pages'] as List;

Uint8List _gzip(List<int> bytes) => Uint8List.fromList(gzip.encode(bytes));

Uint8List _pack(Object? data) => _gzip(utf8.encode(jsonEncode(data)));

/// 改過內容的匯出檔。
Uint8List _edited(void Function(Map<String, dynamic> data) edit) {
  final data = _json();
  edit(data);
  return _pack(data);
}

Matcher _fails(ExportFileErrorKind kind, [NetPageKind? page]) => throwsA(
  isA<ExportFileException>()
      .having((e) => e.kind, 'kind', kind)
      .having((e) => e.page, 'page', page),
);

void main() {
  test('頁面清單跟書籤的格式一樣', () {
    expect(exportFilePaths, [
      '/maimai-mobile/home/',
      for (var diff = 0; diff < 5; diff++)
        '/maimai-mobile/record/musicGenre/search/?genre=99&diff=$diff',
      '/maimai-mobile/record/musicGenre/search/?genre=99&diff=10',
      '/maimai-mobile/record/',
    ]);
  });

  test('新版 8 頁，宴讀不懂仍保留一般成績', () async {
    for (final valid in [true, false]) {
      final file = await readExportBytes(
        _edited(
          (d) => _pages(d).insert(6, {
            'path': exportFilePaths[6],
            'html': valid
                ? File('test/fixtures/record_intl_utage.html')
                      .readAsStringSync()
                : '<html></html>',
          }),
        ),
      );
      expect(file.utageFailed, !valid);
      expect(file.pages, hasLength(valid ? 6 : 5));
      if (valid) expect(file.pages.last.playedCount, 3);
    }
  });
  group('讀得懂的檔案', () {
    test('從路徑讀，內容跟直接解析每一頁一樣', () async {
      final data = _json();
      final html = [for (final p in _pages(data)) p['html'] as String];
      final file = await readExportFile(_fixturePath);

      expect(file.region, NetRegion.intl);
      expect(file.exportedAt, DateTime.parse(data['exportedAt'] as String));
      expect(file.exportedAt.isUtc, isTrue);

      final player = parseNetPlayer(html.first);
      expect(
        (file.player.name, file.player.rating, file.player.title),
        (player.name, player.rating, player.title),
      );

      expect(
        [for (final p in file.pages) p.spec.difficulty],
        [for (final s in netRecordPages) s.difficulty],
      );
      Object record(NetRecord r) => (
        (r.title, r.difficulty, r.type, r.level, r.category),
        (r.achievement, r.dxScore, r.dxScoreMax, r.fc, r.fs),
      );
      for (final (i, page) in file.pages.indexed) {
        expect(
          page.records.map(record),
          parseNetRecordPage(
            html[i + 1],
            difficulty: page.spec.difficulty,
          ).records.map(record),
        );
      }
      expect(file.playedCount, greaterThan(0));
      expect(
        file.playedCount,
        file.pages.expand((p) => p.records).where((r) => r.played).length,
      );

      Object play(NetPlay p) => (p.playedAt, p.track, p.title, p.achievement);
      expect(file.plays, isNotEmpty);
      expect(file.plays.map(play), parseNetPlaylog(html.last).map(play));
    });

    test('從 bytes 讀；日版', () async {
      final file = await readExportBytes(
        _edited((d) => d['host'] = NetRegion.jp.host),
      );
      expect(file.region, NetRegion.jp);
    });

    test('多餘的欄位略過', () async {
      final file = await readExportBytes(
        _edited((d) {
          d['extra'] = {'a': 1};
          _pages(d).first['status'] = 200;
        }),
      );
      expect(file.pages, hasLength(5));
    });

    test('toString 不含玩家資料', () async {
      final file = await readExportFile(_fixturePath);
      expect('$file', 'ExportFile(intl)');
    });
  });

  group('不是匯出檔', () {
    for (final (name, bytes) in [
      ('空的', Uint8List(0)),
      ('只有一個 byte', Uint8List.fromList([0x1f])),
      ('純文字', utf8.encode('https://example.com/')),
      ('沒有壓縮的 JSON', utf8.encode(jsonEncode({'format': exportFileFormat}))),
      ('別的 JSON', _pack({'format': 'other', 'version': 1})),
      ('最外層是陣列', _pack([exportFileFormat])),
      ('最外層是 null', _pack(null)),
    ]) {
      test(name, () {
        expect(readExportBytes(bytes), _fails(ExportFileErrorKind.notExport));
      });
    }
  });

  group('壞掉的檔案', () {
    test('截斷在任何地方，連只少一個 byte 都要擋', () async {
      final n = _fixture.length;
      for (final keep in [2, 5, 10, 18, n ~/ 2, n - 9, n - 8, n - 4, n - 1]) {
        await expectLater(
          readExportBytes(Uint8List.sublistView(_fixture, 0, keep)),
          _fails(ExportFileErrorKind.damaged),
          reason: '留 $keep bytes',
        );
      }
    });

    test('中間或檢查碼被改掉、後面多了東西', () async {
      final n = _fixture.length;
      for (final at in [n ~/ 2, n - 6]) {
        final bytes = Uint8List.fromList(_fixture);
        bytes[at] ^= 0xff;
        await expectLater(
          readExportBytes(bytes),
          _fails(ExportFileErrorKind.damaged),
          reason: '第 $at byte',
        );
      }
      await expectLater(
        readExportBytes(Uint8List.fromList([..._fixture, 1, 2, 3, 4, 5])),
        _fails(ExportFileErrorKind.damaged),
      );
    });

    test('JSON 錯、不是 UTF-8', () async {
      for (final bytes in [
        <int>[],
        utf8.encode('hello'),
        utf8.encode('{"format":"$exportFileFormat",'),
        [...utf8.encode('{"format":"'), 0xff, ...utf8.encode('"}')],
      ]) {
        await expectLater(
          readExportBytes(_gzip(bytes)),
          _fails(ExportFileErrorKind.damaged),
        );
      }
    });

    for (final (name, edit) in <(String, void Function(Map<String, dynamic>))>[
      ('沒有 version', (d) => d.remove('version')),
      ('version 是字串', (d) => d['version'] = '1'),
      ('沒有 host', (d) => d.remove('host')),
      ('host 是數字', (d) => d['host'] = 1),
      ('沒有 exportedAt', (d) => d.remove('exportedAt')),
      ('exportedAt 是數字', (d) => d['exportedAt'] = 1766563200000),
      ('exportedAt 不是時間', (d) => d['exportedAt'] = 'yesterday'),
      ('exportedAt 沒有時區', (d) => d['exportedAt'] = '2026-12-24T08:00:00'),
      ('沒有 pages', (d) => d.remove('pages')),
      ('pages 是物件', (d) => d['pages'] = {'0': _pages(d).first}),
      ('頁面是字串', (d) => _pages(d)[3] = 'html'),
      ('path 是 null', (d) => _pages(d)[3]['path'] = null),
      ('沒有 html', (d) => (_pages(d)[3] as Map).remove('html')),
      ('html 是陣列', (d) => _pages(d)[3]['html'] = ['<html>']),
    ]) {
      test(name, () {
        expect(
          readExportBytes(_edited(edit)),
          _fails(ExportFileErrorKind.damaged),
        );
      });
    }

    test('檔案不存在', () {
      expect(
        readExportFile('test/fixtures/no_such_file.txt'),
        _fails(ExportFileErrorKind.damaged),
      );
    });
  });

  group('太大', () {
    test('解壓炸彈：壓縮後很小，解開超過上限', () async {
      final bomb = _gzip(Uint8List(exportFileMaxDecodedBytes + 1));
      expect(bomb.length, lessThan(100 * 1024));
      await expectLater(
        readExportBytes(bomb),
        _fails(ExportFileErrorKind.tooBig),
      );
    });

    test('解開剛好到上限不算太大', () async {
      await expectLater(
        readExportBytes(_gzip(Uint8List(exportFileMaxDecodedBytes))),
        _fails(ExportFileErrorKind.damaged),
      );
    });

    test('壓縮檔本身超過上限', () async {
      final big = Uint8List(exportFileMaxBytes + 1)..setAll(0, _fixture);
      await expectLater(
        readExportBytes(big),
        _fails(ExportFileErrorKind.tooBig),
      );
      final dir = Directory.systemTemp.createTempSync('export_file_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/big.txt')..writeAsBytesSync(big);
      await expectLater(
        readExportFile(file.path),
        _fails(ExportFileErrorKind.tooBig),
      );
    });
  });

  group('檔案很小但解析很吃記憶體，不解析就擋掉', () {
    const limit = exportFileMaxJsonTokens;

    /// 正常的匯出檔加一個欄位 `x`。
    Uint8List withExtra(String json) {
      final text = jsonEncode(_json());
      return _gzip(
        utf8.encode('${text.substring(0, text.length - 1)},"x":$json}'),
      );
    }

    test('JSON 的層數或個數太多', () async {
      for (final json in [
        '[' * (limit + 1),
        '${'[' * limit}${']' * limit}',
        '[${List.filled(limit, '{"a":1}').join(',')}]',
        '[${List.filled(limit, '0').join(',')}]',
      ]) {
        await expectLater(
          readExportBytes(withExtra(json)),
          _fails(ExportFileErrorKind.notExport),
        );
      }
    });

    test('字串裡的符號不算，跳脫的引號不會看錯', () async {
      final text = jsonEncode('\\"${'[{,' * limit}\\');
      final file = await readExportBytes(withExtra(text));
      expect(file.pages, hasLength(5));
    });

    test('一頁的標籤太多；沒超過就照常解析', () async {
      Future<ExportFile> read(int tags) =>
          readExportBytes(_edited((d) => _pages(d).first['html'] = '<' * tags));
      await expectLater(
        read(exportFileMaxPageTags + 1),
        _fails(ExportFileErrorKind.tooBig),
      );
      await expectLater(
        read(exportFileMaxPageTags),
        _fails(ExportFileErrorKind.parse, NetPageKind.player),
      );
    });
  });

  test('版本不對，就算其他欄位也不一樣', () async {
    for (final version in [0, 2]) {
      await expectLater(
        readExportBytes(
          _pack({'format': exportFileFormat, 'version': version}),
        ),
        _fails(ExportFileErrorKind.unsupportedVersion),
      );
    }
  });

  test('host 不對', () async {
    for (final host in [
      '',
      'example.com',
      'maimaidx.jp.example.com',
      'www.maimaidx.jp',
      'https://maimaidx.jp',
    ]) {
      await expectLater(
        readExportBytes(_edited((d) => d['host'] = host)),
        _fails(ExportFileErrorKind.wrongSite),
        reason: host,
      );
    }
  });

  group('頁面不齊', () {
    for (final (name, edit) in <(String, void Function(List<dynamic>))>[
      ('一頁都沒有', (p) => p.clear()),
      ('少最後一頁', (p) => p.removeLast()),
      ('少中間一頁', (p) => p.removeAt(3)),
      ('多一頁', (p) => p.add(p.last)),
      ('順序不對', (p) => p.insert(1, p.removeAt(2))),
      ('同一頁出現兩次', (p) => p[2] = p[1]),
      (
        'query 的順序不對',
        (p) => p[1]['path'] =
            '/maimai-mobile/record/musicGenre/search/?diff=0&genre=99',
      ),
    ]) {
      test(name, () {
        expect(
          readExportBytes(_edited((d) => edit(_pages(d)))),
          _fails(ExportFileErrorKind.missingPages),
        );
      });
    }
  });

  group('頁面讀不懂，會說是哪一種', () {
    for (final (index, page) in [
      (0, NetPageKind.player),
      (1, NetPageKind.records),
      (5, NetPageKind.records),
      (6, NetPageKind.playlog),
    ]) {
      test('第 ${index + 1} 頁', () async {
        for (final html in ['', '<html><body>改版了</body></html>']) {
          await expectLater(
            readExportBytes(_edited((d) => _pages(d)[index]['html'] = html)),
            _fails(ExportFileErrorKind.parse, page),
          );
        }
      });
    }

    test('難度跟 path 對不起來（兩頁的內容對調）', () {
      expect(
        readExportBytes(
          _edited((d) {
            final p = _pages(d);
            final html = p[1]['html'];
            p[1]['html'] = p[2]['html'];
            p[2]['html'] = html;
          }),
        ),
        _fails(ExportFileErrorKind.parse, NetPageKind.records),
      );
    });
  });

  test('每種錯誤都有訊息，toString 只有種類', () {
    final messages = {
      for (final k in ExportFileErrorKind.values)
        ExportFileException(k).message,
    };
    expect(messages, hasLength(ExportFileErrorKind.values.length));
    const e = ExportFileException(
      ExportFileErrorKind.parse,
      page: NetPageKind.records,
    );
    expect(e.message, contains('成績清單頁'));
    expect('$e', 'ExportFileException(parse records)');
  });
}
