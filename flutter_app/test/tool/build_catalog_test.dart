// 轉檔（lib/data/songs/catalog_builder.dart）的測試。
//
// 輸入是 test/fixtures/data_sample.json（data.json 格式的 17 首）；
// 本機有 mai-bot 的 clone 時，另外用完整的 data.json 檢查譜面數。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/catalog.dart';

import 'package:mai_app/data/songs/catalog_builder.dart';
import '../support/catalog_fixture.dart';

/// 本機 mai-bot clone 的 data.json（工作目錄是 flutter_app/）
final File _realDataJson = File(
  Platform.environment['DATA_JSON'] ?? '../../mai-bot/data.json',
);

Map<String, Object?> _sampleInput() =>
    jsonDecode(dataSampleFile.readAsStringSync()) as Map<String, Object?>;

List<Object?> _songsOf(Map<String, Object?> input) =>
    input['songs']! as List<Object?>;

/// data.json 的一首歌（只有日版的 MAGiCAL DX MASTER 一個譜面）
Map<String, Object?> _rawSong(
  String title, {
  required String category,
  String version = 'MAGiCAL',
  String releaseDate = '2026-12-20',
}) => {
  'title': title,
  'artist': 'artist',
  'category': category,
  'bpm': 150,
  'version': version,
  'releaseDate': releaseDate,
  'imageName': '${title.hashCode.toRadixString(16)}.png',
  'isLocked': false,
  'comment': null,
  'sheets': [
    <String, Object?>{
      'type': 'dx',
      'difficulty': 'master',
      'level': '13',
      'internalLevel': '13.0',
      'regions': {'jp': true, 'intl': false},
      'version': version,
    },
  ],
};

/// [_rawSong] 的譜面
Map<String, Object?> _sheetOf(Map<String, Object?> song) =>
    (song['sheets']! as List).single as Map<String, Object?>;

void main() {
  group('data_sample.json', () {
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

    test('test/fixtures/catalog_sample.json 就是 data_sample.json 的轉檔結果', () {
      expect(
        File('test/fixtures/catalog_sample.json').readAsStringSync(),
        built.json,
        reason:
            '重新產生：dart run tool/build_catalog.dart '
            'test/fixtures/data_sample.json --out test/fixtures/catalog_sample.json',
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

  test('一般歌曲 id 和譜面與 2026-12-25 的 data.json 相同（hash 另外算的）', () {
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
      '57d740c304025a29284e40730cc4d0dd993b2f8c804f3c82726d02d0baad145f',
    );
  });
  test('宴必須只有一張譜面，仍收錄須有前綴，同名每首都加等級', () {
    final input = _sampleInput();
    final songs = _songsOf(input);
    final old = songs.cast<Map<String, Object?>>().singleWhere(
      (s) => s['category'] == utageCategoryName,
    );
    final sheet = _sheetOf(old)..['regions'] = {'jp': false, 'intl': true};
    void fails() => expect(
      () => buildCatalog(input),
      throwsA(isA<CatalogBuildException>()),
    );
    fails();
    old['title'] = '[宴]測試';
    sheet['level'] = '12?';
    final copy = jsonDecode(jsonEncode(old)) as Map<String, Object?>;
    songs.add(copy);
    fails();
    _sheetOf(copy)['level'] = '13+?';
    final c = parseCatalog(jsonDecode(buildCatalog(input).json));
    expect(c.songs.where((s) => s.isUtage).map((s) => s.id), [
      '[宴]測試（12?）',
      '[宴]測試（13+?）',
    ]);
    expect(c.charts.last.constantJp, isNull);
    (copy['sheets']! as List).add(sheet);
    fails();
  });
  group('歌曲 id 規則', () {
    test('之後再出同名歌，舊的 id 不變', () {
      final input = _sampleInput();
      // 新歌放在輸入的最前面，確定不是靠輸入順序
      _songsOf(input).insert(0, _rawSong('Link', category: 'POPS＆アニメ'));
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
      _songsOf(input).add(_rawSong('Link', category: 'niconico＆ボーカロイド'));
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
    test('輸入格式對不上：丟 CatalogBuildException', () {
      expect(() => buildCatalog([]), throwsA(isA<CatalogBuildException>()));
      expect(
        () => buildCatalog(_sampleInput()..['updateTime'] = '2026/12/11'),
        throwsA(isA<CatalogBuildException>()),
      );
      for (final edit in <void Function(Map<String, Object?> song)>[
        (song) => song['version'] = '沒這個版本',
        (song) => song['isLocked'] = 0,
        (song) => _sheetOf(song)['type'] = 'new',
        (song) => _sheetOf(song)['difficulty'] = 'new',
        (song) => _sheetOf(song)['internalLevel'] = 13.0,
        (song) => _sheetOf(song)['internalLevel'] = '13+',
        (song) => _sheetOf(song)['regions'] = {'jp': true},
        (song) => _sheetOf(song)['regionOverrides'] = {
          'intl': {'version': '沒這個版本'},
        },
      ]) {
        final song = _rawSong('壞掉的歌', category: 'POPS＆アニメ');
        final input = _sampleInput();
        _songsOf(input).add(song);
        buildCatalog(input); // 改壞之前是好的
        edit(song);
        expect(
          () => buildCatalog(input),
          throwsA(isA<CatalogBuildException>()),
        );
      }
    });
  });

  group('譜面的值', () {
    CatalogChart build(Map<String, Object?> sheet) {
      final song = _rawSong('新歌', category: 'maimai');
      _sheetOf(song).addAll(sheet);
      final input = _sampleInput();
      _songsOf(input).add(song);
      return parseCatalog(jsonDecode(buildCatalog(input).json)).charts.last;
    }

    test('國際版只覆寫定數或版本：其他沿用日版', () {
      final constant = build({
        'regionOverrides': {
          'intl': {'internalLevel': '13.2'},
        },
      });
      expect((constant.levelIntl, constant.constantIntl), ('13', 13.2));
      final version = build({
        'regionOverrides': {
          'intl': {'version': 'CiRCLE PLUS'},
        },
      });
      expect((version.levelIntl, version.constantIntl), ('13', 13.0));
      expect(version.versionIntlId, version.versionJpId! - 1);
    });

    test('譜面沒寫版本：用歌曲的版本', () {
      final c = build({'version': null});
      expect(c.versionJpId, build({}).versionJpId);
    });

    test('物量：沒有 touch 填 0；缺項、是 0 或加總不符就不收', () {
      const counts = {'tap': 1, 'hold': 2, 'slide': 3, 'break': 4};
      expect(
        build({
          'noteCounts': {...counts, 'touch': null, 'total': 10},
        }).notes,
        [1, 2, 3, 0, 4],
      );
      expect(
        build({
          'noteCounts': {...counts, 'touch': 5, 'total': 15},
        }).notes,
        [1, 2, 3, 5, 4],
      );
      for (final bad in [
        null,
        {...counts, 'total': null},
        {...counts, 'total': 0},
        {...counts, 'total': 99},
        {...counts, 'tap': null, 'total': 9},
      ]) {
        expect(build({'noteCounts': bad}).notes, isNull);
      }
    });
  });

  test('currentVersionChanges：目前版本變了要列出來', () {
    final base = buildCatalog(_sampleInput()).json;
    final input = _sampleInput();
    expect(currentVersionChanges(base, parseCatalog(jsonDecode(base))), []);
    // 國際版收錄了日版新版本的歌
    final song = _rawSong('新歌', category: 'maimai');
    _sheetOf(song)['regions'] = {'jp': true, 'intl': true};
    _songsOf(input).add(song);
    final after = parseCatalog(jsonDecode(buildCatalog(input).json));
    expect(currentVersionChanges(base, after), ['國際版：CiRCLE PLUS → MAGiCAL']);
    expect(currentVersionChanges('not json', after), isNull);
  });

  group('missingSongIds', () {
    final base = buildCatalog(_sampleInput()).json;

    test('id 都還在：空清單', () {
      expect(missingSongIds(base, base), isEmpty);
    });

    test('新檔少了某些 id：列出來', () {
      final input = _sampleInput();
      _songsOf(input).removeWhere(
        (s) => s is Map && (s['title'] == 'Fraq' || s['title'] == 'Saika'),
      );
      expect(
        missingSongIds(base, buildCatalog(input).json),
        unorderedEquals(['Fraq', 'Saika']),
      );
    });

    test('新增歌曲不算', () {
      final input = _sampleInput();
      _songsOf(input).add(_rawSong('新歌', category: 'maimai'));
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

  group('完整的 data.json（本機有 mai-bot clone 才跑）', () {
    test('譜面數與 data.json 一致', () {
      if (!_realDataJson.existsSync()) {
        markTestSkipped('找不到 ${_realDataJson.path}');
        return;
      }
      final input = jsonDecode(_realDataJson.readAsStringSync()) as Map;
      final built = buildCatalog(input);

      // 直接數 data.json：排除無前綴的舊宴
      var songs = 0, charts = 0, utageSongs = 0;
      for (final s in (input['songs'] as List).cast<Map>()) {
        if (s['category'] == utageCategoryName &&
            !(s['title'] as String).startsWith('[')) {
          utageSongs++;
          continue;
        }
        songs++;
        charts += (s['sheets'] as List).length;
      }
      expect(built.songCount, songs);
      expect(built.chartCount, charts);
      expect(built.skippedUtageSongs, utageSongs);

      final catalog = parseCatalog(jsonDecode(built.json));
      expect(catalog.songs, hasLength(songs));
      expect(catalog.charts, hasLength(charts));
      expect(catalog.songs.map((s) => s.id).toSet(), hasLength(songs));

      // 內建資料就是用這一天的 data.json 產生的話，內容要完全一樣
      final bundled = bundledCatalogFile.readAsStringSync();
      final bundledDate =
          (jsonDecode(bundled) as Map<String, Object?>)['sourceDate'];
      if ((input['updateTime'] as String).startsWith('$bundledDate')) {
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
