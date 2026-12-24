import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/songs/bundled_catalog.dart';
import 'package:mai_app/data/songs/catalog.dart';

/// 去個資的日版成績清單頁：曲名、等級、類別、類型是真的（公開資料），
/// 成績全部是假值（見 fixture 開頭的註解）。
String _fixture(String difficulty) =>
    File('test/fixtures/record_jp_$difficulty.html').readAsStringSync();

/// fixture 每頁的 9 筆假成績，照頁面順序：
/// (達成率 ×10000, DX Score, 上限, FC, FS)。
const _fake = [
  (970013, 1111, 1500, null, null),
  (1000101, 2047, 2301, 'fc', null),
  (1006007, 3001, 3003, 'app', 'fdxp'),
  (997003, 777, 1002, 'fcp', 'fsp'),
  (981009, 1350, 1800, null, 'sync'),
  (942107, 503, 921, 'fc', 'fs'),
  (1004021, 2604, 2790, 'ap', 'fdx'),
  (853031, 418, 1200, null, null),
  (1010000, 1998, 1998, 'app', 'fdxp'),
];

const _categories = [
  'POPS＆アニメ',
  'niconico＆ボーカロイド',
  '東方Project',
  'ゲーム＆バラエティ',
  'maimai',
  'オンゲキ＆CHUNITHM',
];

void main() {
  for (final d in DifficultyCode.all) {
    group('fixture record_jp_$d.html', () {
      final page = parseNetRecordPage(_fixture(d), difficulty: d);
      final rs = page.records;

      test('譜面數等於頁首統計表的總數；難度都正確', () {
        expect(rs, hasLength(d == DifficultyCode.remaster ? 21 : 28));
        expect(page.listedTotal, rs.length);
        expect(rs.map((r) => r.difficulty).toSet(), {d});
      });

      test('DX 和 STD 都有，類別照頁面順序', () {
        expect(rs.map((r) => r.type).toSet(), {
          ChartTypeCode.dx,
          ChartTypeCode.std,
        });
        final cats = <String>[];
        for (final r in rs) {
          if (!cats.contains(r.category)) cats.add(r.category!);
        }
        expect(cats, _categories);
        expect(rs.every((r) => RegExp(r'^\d+\+?$').hasMatch(r.level)), isTrue);
      });

      test('有成績的 9 筆：達成率、DX Score、FC／FS 照順序讀出來', () {
        final played = rs.where((r) => r.played).toList();
        expect([
          for (final r in played)
            (r.achievement, r.dxScore, r.dxScoreMax, r.fc, r.fs),
        ], _fake);
      });

      test('沒玩過的譜面：成績欄位都是 null', () {
        final unplayed = rs.where((r) => !r.played).toList();
        expect(unplayed, hasLength(rs.length - 9));
        for (final r in unplayed) {
          expect(r.dxScore, isNull);
          expect(r.dxScoreMax, isNull);
          expect(r.fc, isNull);
          expect(r.fs, isNull);
        }
      });
    });
  }

  test('國際版 Re:MASTER（record_intl_remaster.html）：結構一樣，類別有三個是英文', () {
    final page = parseNetRecordPage(
      File('test/fixtures/record_intl_remaster.html').readAsStringSync(),
      difficulty: DifficultyCode.remaster,
    );
    expect(page.records, hasLength(19));
    expect(page.listedTotal, 19);
    expect({for (final r in page.records) r.category}.toList(), [
      'POPS＆ANIME',
      'niconico＆VOCALOID™',
      '東方Project',
      'GAME＆VARIETY',
      'maimai',
      'オンゲキ＆CHUNITHM',
    ]);
    expect([
      for (final r in page.records.where((r) => r.played))
        (r.achievement, r.dxScore, r.dxScoreMax, r.fc, r.fs),
    ], _fake);
  });

  test('同名歌 Link：兩首都是 STD，用類別區分（Re:MASTER 只有 maimai 那首）', () {
    for (final d in DifficultyCode.all) {
      final links = parseNetRecordPage(
        _fixture(d),
        difficulty: d,
      ).records.where((r) => r.title == 'Link');
      expect(
        [for (final r in links) (r.type, r.category)],
        d == DifficultyCode.remaster
            ? [(ChartTypeCode.std, 'maimai')]
            : [
                (ChartTypeCode.std, 'niconico＆ボーカロイド'),
                (ChartTypeCode.std, 'maimai'),
              ],
        reason: d,
      );
    }
  });

  test('曲名不 trim（全形空白的曲名）、HTML entity 會解開', () {
    final rs = parseNetRecordPage(
      _fixture(DifficultyCode.master),
      difficulty: DifficultyCode.master,
    ).records;
    expect(rs.where((r) => r.title == '\u3000'), hasLength(1));
    expect(rs.where((r) => r.title == 'GET!! 夢&DREAM'), hasLength(1));
  });

  group('必要欄位缺了丟 FormatException', () {
    final master = _fixture(DifficultyCode.master);
    void bad(String html, {String difficulty = DifficultyCode.master}) =>
        expect(
          () => parseNetRecordPage(html, difficulty: difficulty),
          throwsFormatException,
        );

    test('一個譜面都沒有', () {
      bad('<html><body><p>hi</p></body></html>');
      bad('');
    });

    test('難度跟要求的不一致', () => bad(master, difficulty: 'expert'));

    test('缺等級', () {
      bad(master.replaceFirst(RegExp(r'class="music_lv_block[^"]*"'), 'x'));
    });

    test('缺譜面類型', () {
      bad(master.replaceFirst('class="music_kind_icon', 'class="other'));
    });

    test('達成率或 DX Score 讀不懂', () {
      bad(master.replaceFirst(RegExp(r'\d+\.\d+%'), '??%'));
      bad(master.replaceFirst(RegExp(r'[\d,]+ / [\d,]+'), '- / -'));
    });

    test('曲名是空的', () {
      bad(master.replaceFirst('break">ごはん食べヨ<', 'break"><'));
    });

    test('認不得的難度代碼是 ArgumentError', () {
      expect(
        () => parseNetRecordPage(master, difficulty: 'utage'),
        throwsArgumentError,
      );
    });
  });

  test('toString 不含成績數字', () {
    final r = parseNetRecordPage(
      _fixture(DifficultyCode.master),
      difficulty: DifficultyCode.master,
    ).records.firstWhere((r) => r.played);
    expect('$r', isNot(contains('${r.achievement}')));
    expect('$r', isNot(contains('${r.dxScore}')));
  });

  test('fixture 的每個譜面都對得到內建歌曲資料；Link 對到兩首不同的歌', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.catalogDao.replaceCatalog(
      await loadBundledCatalog(),
      source: CatalogSource.bundled,
    );
    final matcher = await db.recordsDao.buildSongMatcher();

    final pages = [
      for (final spec in netRecordPages)
        NetRecordPageResult(
          spec: spec,
          records: parseNetRecordPage(
            _fixture(spec.difficulty),
            difficulty: spec.difficulty,
          ).records,
        ),
    ];
    expect(unmatchedNetRecords(pages, matcher), isEmpty);

    String? id(NetRecord r) => matcher.match(
      rawTitle: r.title,
      type: r.type,
      difficulty: r.difficulty,
      rawCategory: r.category,
    );
    final master = pages[3].records;
    expect(
      [for (final r in master.where((r) => r.title == 'Link')) id(r)],
      ['Link（niconico＆ボーカロイド）', 'Link'],
    );
    expect(id(master.firstWhere((r) => r.title == '\u3000')), '\u3000');

    // 對不到的會列出來（不會失敗）
    final fake = NetRecordPageResult(
      spec: netRecordPages[3],
      records: const [
        NetRecord(
          title: '存在しない曲',
          difficulty: DifficultyCode.master,
          type: ChartTypeCode.dx,
          level: '13',
        ),
      ],
    );
    expect(unmatchedNetRecords([pages[3], fake], matcher).map((r) => r.title), [
      '存在しない曲',
    ]);
  });
}
