import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/catalog_notes.dart';

void main() {
  test('只改譜面的 notes 與 dataVersion，重跑結果相同', () {
    final input = _catalog([_song('Link', 'Link', 'maimai', 'old.png')])
        .replaceFirst('"dataVersion": "old"', '"dataVersion" : "old"')
        .replaceFirst('"title": "Link"', r'"title": "\u004cink"');
    final source = _source([
      _sourceSong('Link', 'maimai', 'old.png', [_sheet(tap: 9)]),
    ]);
    final result = addCatalogNotes(input, source);

    final beforeVersion = input
        .replaceFirst('"dataVersion" : "old"', '"dataVersion" : ""')
        .replaceFirst(
          '"intl": ["6",null,null,true]',
          '"intl": ["6",null,null,true],"notes":[9,2,3,0,4]',
        );
    final hash = sha256.convert(utf8.encode(beforeVersion)).toString();
    final expected = beforeVersion.replaceFirst(
      '"dataVersion" : ""',
      '"dataVersion" : "2026-12-19+${hash.substring(0, 12)}"',
    );
    expect(result.json, expected);
    expect(addCatalogNotes(result.json, source).json, expected);

    final changed = addCatalogNotes(
      expected,
      _source([
        _sourceSong('Link', 'maimai', 'old.png', [_sheet(tap: 10, touch: 5)]),
      ]),
    );
    expect(changed.catalog.charts.single.notes, [10, 2, 3, 5, 4]);
    expect(
      changed.json.replaceFirst(jsonEncode(changed.catalog.dataVersion), '""'),
      beforeVersion.replaceFirst('[9,2,3,0,4]', '[10,2,3,5,4]'),
    );
  });

  test('同名一般歌曲用類別或封面區分，譜面類型與難度都要相符', () {
    final result = addCatalogNotes(
      _catalog([
        _song('Link', 'Link', 'maimai', 'old.png'),
        _song('Link（VOCALOID）', 'Link', 'VOCALOID', 'new.png'),
        _song('其他歌', '其他歌', 'maimai', 'other.png'),
      ]),
      _source([
        _sourceSong('Link', '舊類別', 'new.png', [_sheet(tap: 50)]),
        _sourceSong('Link', 'maimai', 'alternate.png', [
          _sheet(tap: 60),
          _sheet(type: 'dx', tap: 61),
          _sheet(difficulty: 'advanced', tap: 62),
        ]),
        _sourceSong('其他歌', 'maimai', 'other.png', [_sheet(type: 'dx')]),
      ]),
    );
    expect(result.catalog.charts.map((c) => c.notes?.first), [60, 50, null]);
    expect(result.withNotes, 2);
    expect(result.withoutNotes, 1);
    expect(result.missingRegularTitles, {'其他歌'});
  });

  test('同名宴用等級區分，等級仍不唯一時留空', () {
    final result = addCatalogNotes(
      _catalog([
        _song('宴一', '[宴]曲名', '宴会場', 'cover.png', level: '12?'),
        _song('宴二', '[宴]曲名', '宴会場', 'cover.png', level: '13?'),
        _song('宴三', '[宴]曲名', '宴会場', 'cover.png', level: '14?'),
      ]),
      _source([
        for (final level in ['12?', '13?', '13?'])
          _sourceSong('[宴]曲名', '宴会場', 'cover.png', [
            _sheet(type: 'utage', difficulty: '【宴】', level: level),
          ]),
      ]),
    );
    expect(result.catalog.charts.map((c) => c.notes?.first), [1, null, null]);
    expect(result.withoutNotes, 2);
    expect(result.missingRegularTitles, isEmpty);
  });

  test('同名歌曲或譜面有多個候選時留空，即使只有一筆有有效物量', () {
    final input = _catalog([_song('Link', 'Link', 'maimai', 'cover.png')]);
    for (final source in [
      _source([
        _sourceSong('Link', 'maimai', 'one.png', [_sheet()]),
        _sourceSong('Link', '其他類別', 'cover.png', [_sheet(total: 0)]),
      ]),
      _source([
        _sourceSong('Link', 'maimai', 'cover.png', [
          _sheet(),
          _sheet(total: 0),
        ]),
      ]),
    ]) {
      expect(
        addCatalogNotes(input, source).catalog.charts.single.notes,
        isNull,
      );
    }
  });

  test('總數為 null、零、與加總不符或必要細項為 null 時留空', () {
    final input = _catalog([_song('Link', 'Link', 'maimai', 'cover.png')]);
    for (final sheet in [
      _sheet(total: null),
      _sheet(total: 0),
      _sheet(total: 99),
      _sheet(tap: null, total: 9),
    ]) {
      final source = _source([
        _sourceSong('Link', 'maimai', 'cover.png', [sheet]),
      ]);
      expect(
        addCatalogNotes(input, source).catalog.charts.single.notes,
        isNull,
      );
    }
  });

  test('來源缺物量時保留既有物量', () {
    final input = _catalog([
      _song('Link', 'Link', 'maimai', 'cover.png', notes: [1, 2, 3, 0, 4]),
    ]);
    final result = addCatalogNotes(input, _source([]));
    expect(result.catalog.charts.single.notes, [1, 2, 3, 0, 4]);
    expect(result.withNotes, 1);
  });
}

String _catalog(List<Map<String, Object?>> songs) {
  return '{\n'
      '  "formatVersion": 1,\n'
      '  "dataVersion": "old",\n'
      '  "sourceDate": "2026-12-19",\n'
      '  "currentVersion": {"jp":null,"intl":null},\n'
      '  "versions": [],\n'
      '  "songs": ${jsonEncode(songs).replaceAll('"intl":', '"intl": ')}\n'
      '}\n';
}

Map<String, Object?> _song(
  String id,
  String title,
  String category,
  String imageName, {
  String? level,
  List<int>? notes,
}) {
  return {
    'id': id,
    'title': title,
    'artist': '藝術家',
    'category': category,
    'imageName': imageName,
    'charts': [
      {
        'type': level == null ? 'std' : 'utage',
        'difficulty': level == null ? 'basic' : 'utage',
        'jp': [level ?? '6', null, null, true],
        'intl': [level ?? '6', null, null, true],
        'notes': ?notes,
      },
    ],
  };
}

Map<String, Object?> _source(List<Map<String, Object?>> songs) => {
  'songs': songs,
};

Map<String, Object?> _sourceSong(
  String title,
  String category,
  String imageName,
  List<Map<String, Object?>> sheets,
) => {
  'title': title,
  'category': category,
  'imageName': imageName,
  'sheets': sheets,
};

Map<String, Object?> _sheet({
  String type = 'std',
  String difficulty = 'basic',
  String level = '6',
  int? tap = 1,
  int? touch,
  int? total = -1,
}) => {
  'type': type,
  'difficulty': difficulty,
  'level': level,
  'noteCounts': {
    'tap': tap,
    'hold': 2,
    'slide': 3,
    'touch': touch,
    'break': 4,
    'total': total == -1 ? (tap ?? 0) + (touch ?? 0) + 9 : total,
  },
};
