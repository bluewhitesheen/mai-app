// 發佈端轉檔（tool/src/catalog_builder.dart）的測試。
//
// 輸入是 test/fixtures/songs_sample.json（JP-maimai-Net 的 songs.json 擷取 17 首）；
// 本機有 JP-maimai-Net 的 clone 時，另外用完整的 songs.json 檢查譜面數。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../tool/src/catalog_builder.dart';
import '../support/catalog_fixture.dart';

/// 本機 JP-maimai-Net clone 的 songs.json（工作目錄是 flutter_app/）
final File _realSongsJson = File(
  Platform.environment['SONGS_JSON'] ??
      '../../maimai-net/JP-maimai-Net/data/songs.json',
);

Map<String, Object?> _sampleInput() =>
    jsonDecode(songsSampleFile.readAsStringSync()) as Map<String, Object?>;

List<Object?> _songsOf(Map<String, Object?> input) =>
    input['songs']! as List<Object?>;

/// songs.json 的一首歌（只有日版的 MAGiCAL DX MASTER 一個譜面）
List<Object?> _rawSong(
  String title, {
  required int category,
  int version = 27,
  String releaseDate = '2026-12-20',
}) => [
  title,
  'artist',
  category,
  version,
  150,
  releaseDate,
  '${title.hashCode.toRadixString(16)}.png',
  '',
  0,
  '',
  [
    <Object?>[0, 3, '13', 13.0, 0, -1, 0, 1, version, 0],
  ],
];

void main() {
  group('songs_sample.json', () {
    final built = buildCatalog(_sampleInput());
    final catalog = parseCatalog(jsonDecode(built.json));

    String? idOf(String title, String category) => catalog.songs
        .where((s) => s.title == title && s.category == category)
        .singleOrNull
        ?.id;

    test('數量、略過無前綴的舊宴、目前版本', () {
      expect(built.songCount, 16);
      expect(built.skippedUtageSongs, 1);
      expect(built.chartCount, catalog.charts.length);
      expect(
        catalog.songs.any((s) => s.category == utageCategoryName),
        isFalse,
      );
      expect(built.currentVersionJp, 'MAGiCAL');
      expect(built.currentVersionIntl, 'CiRCLE PLUS');
      expect(catalog.currentVersionJp, versionIdOf(catalog, 'MAGiCAL'));
      expect(catalog.currentVersionIntl, versionIdOf(catalog, 'CiRCLE PLUS'));
      expect(catalog.sourceDate, '2026-12-11');
      expect(built.dataVersion, matches(RegExp(r'^2026-12-11\+[0-9a-f]{12}$')));
      expect(catalog.dataVersion, built.dataVersion);
    });

    test('物量直接從 songs.json 讀，沒有 touch 的填 0', () {
      expect(catalog.charts.every((c) => c.notes != null), isTrue);
      expect(chartOf(catalog, '君の知らない物語', 'dx', 'basic').notes, [
        53, 18, 4, 6, 3, //
      ]);
      expect(chartOf(catalog, '君の知らない物語', 'std', 'basic').notes, [
        47, 18, 2, 0, 3, //
      ]);
    });

    test('Link 兩首 id 不同：最舊的用曲名，另一首加類別', () {
      expect(idOf('Link', 'maimai'), 'Link');
      expect(idOf('Link', 'niconico＆ボーカロイド'), 'Link（niconico＆ボーカロイド）');
    });

    test('全形空白標題保留', () {
      final s = catalog.songs.singleWhere((s) => s.title == '\u3000');
      expect(s.id, '\u3000');
    });

    test('國際版覆寫：ワードワードワード', () {
      final c = chartOf(catalog, 'ワードワードワード', 'dx', 'master');
      expect((c.levelJp, c.constantJp), ('13+', 13.7));
      expect((c.levelIntl, c.constantIntl), ('13', 13.4));
      expect(c.versionIntlId, c.versionJpId);
      // 沒有覆寫：國際版等於日版
      final e = chartOf(catalog, 'ワードワードワード', 'dx', 'expert');
      expect(
        (e.levelIntl, e.constantIntl, e.versionIntlId),
        (e.levelJp, e.constantJp, e.versionJpId),
      );
    });

    test('只覆寫等級、上游是估計值：國際版定數存 null', () {
      final c = chartOf(catalog, 'Love You', 'std', 'advanced');
      expect((c.levelJp, c.constantJp), ('7', 7.5));
      expect((c.levelIntl, c.constantIntl), ('6', null));
    });

    test('估計值的定數存 null', () {
      final c = chartOf(catalog, 'Link', 'std', 'basic');
      expect(c.levelJp, '6');
      expect(c.constantJp, isNull);
    });

    test('Saika：只有定數不同', () {
      final c = chartOf(catalog, 'Saika', 'dx', 'master');
      expect((c.levelJp, c.constantJp), ('12+', 12.6));
      expect((c.levelIntl, c.constantIntl), ('12+', 12.7));
      expect(c.versionIntlId, c.versionJpId);
    });

    test('魔法仕掛けのファンタジア：國際版版本不同', () {
      final c = chartOf(catalog, '魔法仕掛けのファンタジア', 'dx', 'master');
      expect(c.versionJpId, versionIdOf(catalog, 'MAGiCAL'));
      expect(c.versionIntlId, versionIdOf(catalog, 'CiRCLE PLUS'));
      expect((c.inJp, c.inIntl), (true, true));
    });

    test('物語はここから：只有日版', () {
      final cs = catalog.charts.where((c) => c.songId == '物語はここから');
      expect(cs, isNotEmpty);
      expect(cs.every((c) => c.inJp && !c.inIntl), isTrue);
    });

    test('全世界共通リズム感テスト：只有國際版', () {
      final cs = catalog.charts.where((c) => c.songId == '全世界共通リズム感テスト');
      expect(cs, isNotEmpty);
      expect(cs.every((c) => !c.inJp && c.inIntl), isTrue);
      final m = chartOf(catalog, '全世界共通リズム感テスト', 'std', 'master');
      expect(m.versionJpId, versionIdOf(catalog, 'ORANGE PLUS'));
      expect(m.versionIntlId, versionIdOf(catalog, 'Splash'));
    });

    test('君の知らない物語：兩區都下架，但還是收', () {
      final cs = catalog.charts.where((c) => c.songId == '君の知らない物語');
      expect(cs, hasLength(8));
      expect(cs.every((c) => !c.inJp && !c.inIntl), isTrue);
    });

    test('同樣的輸入兩次，輸出一模一樣', () {
      expect(buildCatalog(_sampleInput()).json, built.json);
    });

    test('test/fixtures/catalog_sample.json 就是 songs_sample.json 的轉檔結果', () {
      expect(
        File('test/fixtures/catalog_sample.json').readAsStringSync(),
        built.json,
        reason:
            '重新產生：dart run tool/build_catalog.dart '
            'test/fixtures/songs_sample.json --out test/fixtures/catalog_sample.json',
      );
    });

    test('dataVersion 的 hash = dataVersion 填空字串時整份輸出的 sha256 前 12 碼', () {
      expect(_dataVersionIsConsistent(built.json), isTrue);
    });

    test('輸出格式：最上層每個鍵一行、versions／songs 每個元素一行', () {
      final lines = const LineSplitter().convert(built.json);
      expect(built.json, endsWith('}\n'));
      // { + 4 個單行鍵 + versions（開頭、28 行、結尾）+ songs（開頭、16 行、結尾）+ }
      expect(lines, hasLength(1 + 4 + (2 + 28) + (2 + 16) + 1));
      expect(lines[1], '"formatVersion":1,');
      expect(lines.where((l) => l.startsWith('{"id":')), hasLength(16));
    });
  });

  test('一般歌曲 id 和譜面與 2026-12-11 內建資料相同', () {
    final doc = jsonDecode(bundledCatalogFile.readAsStringSync()) as Map;
    final normal = [
      for (final s in doc['songs'] as List)
        if (s['category'] != utageCategoryName)
          [
            s['id'],
            [
              for (final chart in s['charts'] as List)
                Map.of(chart as Map)..remove('notes'),
            ],
          ],
    ];
    expect(
      sha256.convert(utf8.encode(jsonEncode(normal))).toString(),
      'd27cc6170c7f3f19a0214988c7a25755f9cbf16e992a43b2628100ccf297e113',
    );
  });
  test('宴必須只有一張譜面，仍收錄須有前綴，同名每首都加等級', () {
    final input = _sampleInput();
    final songs = _songsOf(input);
    final old = songs.cast<List>().singleWhere((s) => s[2] == 6);
    final ch = (old[10] as List).single as List;
    ch[7] = 2;
    void fails() => expect(
      () => buildCatalog(input),
      throwsA(isA<CatalogBuildException>()),
    );
    fails();
    old[0] = '[宴]測試';
    ch[2] = '12?';
    ch[4] = 0;
    final copy = jsonDecode(jsonEncode(old)) as List;
    songs.add(copy);
    fails();
    copy[10][0][2] = '13+?';
    final c = parseCatalog(jsonDecode(buildCatalog(input).json));
    expect(c.songs.where((s) => s.isUtage).map((s) => s.id), [
      '[宴]測試（12?）',
      '[宴]測試（13+?）',
    ]);
    expect(c.charts.last.constantJp, isNull);
    (copy[10] as List).add(ch);
    fails();
  });
  group('歌曲 id 規則', () {
    test('之後再出同名歌，舊的 id 不變', () {
      final input = _sampleInput();
      // 新歌放在輸入的最前面，確定不是靠輸入順序
      _songsOf(input).insert(0, _rawSong('Link', category: 0));
      final catalog = parseCatalog(jsonDecode(buildCatalog(input).json));
      final links = {
        for (final s in catalog.songs.where((s) => s.title == 'Link'))
          s.category: s.id,
      };
      expect(links, {
        'maimai': 'Link',
        'niconico＆ボーカロイド': 'Link（niconico＆ボーカロイド）',
        'POPS＆アニメ': 'Link（POPS＆アニメ）',
      });
    });

    test('同名又同類別：丟例外，要人加特例', () {
      final input = _sampleInput();
      _songsOf(input).add(_rawSong('Link', category: 1));
      expect(() => buildCatalog(input), throwsA(isA<CatalogBuildException>()));
    });

    test('加了類別之後和別首的曲名撞號：丟例外', () {
      expect(
        () => assignSongIds([
          (title: 'A', category: 'x', version: 0, releaseDate: '2020-01-01'),
          (title: 'A', category: 'y', version: 1, releaseDate: '2020-01-01'),
          (title: 'A（y）', category: 'z', version: 0, releaseDate: '2020-01-01'),
        ]),
        throwsA(isA<CatalogBuildException>()),
      );
    });

    test('最舊的判斷：版本 → 發行日 → 輸入順序', () {
      List<String> ids(
        List<({String title, String category, int version, String releaseDate})>
        xs,
      ) => assignSongIds(xs);
      // 版本比較舊的優先，不管發行日
      expect(
        ids([
          (title: 'A', category: 'x', version: 2, releaseDate: '2000-01-01'),
          (title: 'A', category: 'y', version: 1, releaseDate: '2020-01-01'),
        ]),
        ['A（x）', 'A'],
      );
      // 同版本比發行日
      expect(
        ids([
          (title: 'A', category: 'x', version: 1, releaseDate: '2020-02-01'),
          (title: 'A', category: 'y', version: 1, releaseDate: '2020-01-01'),
        ]),
        ['A（x）', 'A'],
      );
      // 都一樣就照輸入順序
      expect(
        ids([
          (title: 'A', category: 'x', version: 1, releaseDate: '2020-01-01'),
          (title: 'A', category: 'y', version: 1, releaseDate: '2020-01-01'),
        ]),
        ['A', 'A（y）'],
      );
    });

    test('曲名不 trim：前後有空白的是不同的歌', () {
      expect(
        assignSongIds([
          (title: 'A', category: 'x', version: 0, releaseDate: '2020-01-01'),
          (title: 'A ', category: 'x', version: 0, releaseDate: '2020-01-01'),
        ]),
        ['A', 'A '],
      );
    });
  });

  group('檢查', () {
    test('上游的 new 和算出來的國際版新曲枠對不上：丟例外', () {
      final input = _sampleInput()..['new'] = ['CiRCLE PLUS', 'MAGiCAL'];
      expect(() => buildCatalog(input), throwsA(isA<CatalogBuildException>()));
    });

    test('輸入格式對不上：丟 CatalogBuildException', () {
      expect(() => buildCatalog([]), throwsA(isA<CatalogBuildException>()));
      expect(
        () => buildCatalog(_sampleInput()..['updated'] = '2026/12/11'),
        throwsA(isA<CatalogBuildException>()),
      );
      final badChart = _sampleInput();
      _songsOf(badChart).add([
        ..._rawSong('壞掉的歌', category: 0).take(10),
        [
          [0, 3, '13', 13.0, 0, -1, 0, 1, 27],
        ],
      ]);
      expect(
        () => buildCatalog(badChart),
        throwsA(isA<CatalogBuildException>()),
      );
      final badVersion = _sampleInput();
      _songsOf(badVersion).add(_rawSong('壞掉的歌', category: 0, version: 99));
      expect(
        () => buildCatalog(badVersion),
        throwsA(isA<CatalogBuildException>()),
      );
    });
  });

  group('物量', () {
    /// 把新歌唯一一張譜面的物量換成 [notes] 之後的轉檔結果
    List<int>? build(Object? notes) {
      final input = _sampleInput();
      final song = _rawSong('新歌', category: 0);
      ((song[10]! as List).single as List)[6] = notes;
      _songsOf(input).add(song);
      final json = buildCatalog(input).json;
      return parseCatalog(jsonDecode(json)).charts.last.notes;
    }

    test('0、細項缺漏、加總不符：當作沒有物量', () {
      expect(build([1, 2, 3, null, 4, 10]), [1, 2, 3, 0, 4]);
      expect(build(0), isNull);
      expect(build([1, null, 3, 0, 4, 8]), isNull);
      expect(build([1, 2, 3, 0, 4, 11]), isNull);
      expect(build([1, 2, 3, 0, 4, null]), isNull);
    });

    test('格式不對：丟例外', () {
      for (final bad in [
        null,
        [1, 2, 3, 4, 5],
        ['1', 2, 3, 0, 4, 10],
      ]) {
        expect(() => build(bad), throwsA(isA<CatalogBuildException>()));
      }
    });
  });

  group('missingSongIds', () {
    final base = buildCatalog(_sampleInput()).json;

    test('id 都還在：空清單', () {
      expect(missingSongIds(base, base), isEmpty);
    });

    test('新檔少了某些 id：列出來', () {
      final input = _sampleInput();
      _songsOf(input)
          .removeWhere((s) => s is List && (s[0] == 'Fraq' || s[0] == 'Saika'));
      expect(
        missingSongIds(base, buildCatalog(input).json),
        unorderedEquals(['Fraq', 'Saika']),
      );
    });

    test('新增歌曲不算', () {
      final input = _sampleInput();
      _songsOf(input).add(_rawSong('新歌', category: 0));
      expect(missingSongIds(base, buildCatalog(input).json), isEmpty);
    });

    test('讀不懂的檔案回傳 null', () {
      expect(missingSongIds('not json', base), isNull);
      expect(missingSongIds(base, '{"songs":1}'), isNull);
    });
  });

  group('內建資料 assets/catalog.json', () {
    test('dataVersion 和內容一致（hash 可重現）', () {
      final text = bundledCatalogFile.readAsStringSync();
      expect(_dataVersionIsConsistent(text), isTrue);
    });

    test('格式和轉檔工具的輸出一致（重新編碼不變）', () {
      final text = bundledCatalogFile.readAsStringSync();
      final doc = jsonDecode(text) as Map<String, Object?>;
      expect(encodeCatalogJson(doc), text);
    });
  });

  group('完整的 songs.json（本機有 JP-maimai-Net clone 才跑）', () {
    test('譜面數與 songs.json 一致', () {
      if (!_realSongsJson.existsSync()) {
        markTestSkipped('找不到 ${_realSongsJson.path}');
        return;
      }
      final input = jsonDecode(_realSongsJson.readAsStringSync()) as Map;
      final built = buildCatalog(input);

      // 直接數 songs.json：排除無前綴的舊宴
      final cats = input['cats'] as List;
      var songs = 0, charts = 0, utageSongs = 0;
      for (final s in input['songs'] as List) {
        final row = s as List;
        if (cats[row[2] as int] == utageCategoryName &&
            !(row.first as String).startsWith('[')) {
          utageSongs++;
          continue;
        }
        songs++;
        charts += (row[10] as List).length;
      }
      expect(built.songCount, songs);
      expect(built.chartCount, charts);
      expect(built.skippedUtageSongs, utageSongs);

      final catalog = parseCatalog(jsonDecode(built.json));
      expect(catalog.songs, hasLength(songs));
      expect(catalog.charts, hasLength(charts));
      expect(catalog.songs.map((s) => s.id).toSet(), hasLength(songs));

      // 內建資料就是用這一天的 songs.json 產生的話，內容要完全一樣
      final bundled = bundledCatalogFile.readAsStringSync();
      final bundledDate =
          (jsonDecode(bundled) as Map<String, Object?>)['sourceDate'];
      if (bundledDate == input['updated']) {
        expect(built.json, bundled);
      }
    });
  });
}

/// `dataVersion` 的 `+` 後面是不是「dataVersion 填空字串時整份文字的 sha256 前 12 碼」
bool _dataVersionIsConsistent(String text) {
  final doc = jsonDecode(text) as Map<String, Object?>;
  final dataVersion = doc['dataVersion']! as String;
  final hash = dataVersion.split('+').last;
  final blank = text.replaceFirst(
    '"dataVersion":${jsonEncode(dataVersion)}',
    '"dataVersion":""',
  );
  return sha256.convert(utf8.encode(blank)).toString().substring(0, 12) == hash;
}
