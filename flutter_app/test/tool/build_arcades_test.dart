import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/arcades/arcade.dart';

import '../../tool/src/arcade_builder.dart';
import '../../tool/src/arcade_csv.dart';
import '../../tool/src/arcade_overrides.dart';

const _header =
    '名稱,地址,都道府縣,營業時間,詳細連結,緯度,經度,中文名,'
    'google_place_id,營業時間來源,機台';
const _date = '2026-10-26';

String _row(
  String id, {
  String name = '測試店',
  String address = 'New Taipei City, Taiwan',
  String region = '台灣',
  String source = '',
  String lat = '25',
  String lng = '121',
  String cabinets = '',
}) => [
  name,
  address,
  region,
  '10:00–22:00',
  'https://example.test/?gm=98&sid=$id',
  lat,
  lng,
  '',
  'test-place-id',
  source,
  cabinets,
].map((field) => '"${field.replaceAll('"', '""')}"').join(',');

void main() {
  test('CSV 支援 BOM、逗號、引號、換行、空欄與行尾', () {
    expect(parseArcadeCsv('\uFEFFa,b,c\r\n"甲,乙","多\r\n行","a""b"\n"",尾,'), [
      ['a', 'b', 'c'],
      ['甲,乙', '多\r\n行', 'a"b'],
      ['', '尾', ''],
    ]);
    expect(parseArcadeCsv('""'), [
      [''],
    ]);
    expect(parseArcadeCsv('a,b\r\n'), [
      ['a', 'b'],
    ]);
    for (final invalid in ['"abc', '"abc"d', 'a"b']) {
      expect(() => parseArcadeCsv(invalid), throwsFormatException);
    }
  });

  test('轉檔保留來源順序、修正座標並加總 maimai', () {
    final csv = [
      _header,
      _row('2', source: 'Google'),
      _row(
        '1',
        address: 'Hsinchu County',
        source: 'MGM',
        lat: '99',
        cabinets:
            '[{"g":"maimai","n":2,"upd":"2026-01-02","note":"測試備註"},'
            '{"g":"other","n":9,"upd":"2020-01-01"},'
            '{"g":"maimai","n":3,"upd":"2025-06-02"}]',
      ),
      _row('3'),
      _row('4', lat: '21.7'),
      _row('5', region: '東京都', address: '東京都', lat: '35', lng: '139'),
    ].join('\r\n');
    final overrides = {
      '3': const ArcadeOverride(closed: true),
      '1': const ArcadeOverride(lat: 24.8, address: '新地址'),
      '6': const ArcadeOverride(lng: 121),
    };
    final built = buildArcades(csv, _date, overrides: overrides);
    expect(buildArcades(csv, _date, overrides: overrides).json, built.json);
    expect(built.count, 3);
    expect(built.closed, 1);
    expect(built.invalidCoordinates, 1);
    expect(built.warnings, [contains('（4）'), contains('sid 6')]);
    final decoded = jsonDecode(built.json) as Map<String, dynamic>;
    final rows = decoded['arcades'] as List;
    expect(rows.first, isNot(contains('hours')));
    expect(rows.first, isNot(contains('nameZh')));
    expect(built.json, isNot(contains('測試備註')));
    expect(
      built.json.split('\n').where((line) => line.startsWith('{"id"')),
      hasLength(3),
    );

    final catalog = parseArcades(decoded);
    expect(catalog.sourceDate, _date);
    expect(catalog.arcades.map((arcade) => arcade.id), ['2', '1', '5']);
    final [first, second, third] = catalog.arcades;
    expect(first.region, '新北市');
    expect(second.region, '新竹縣');
    expect(second.address, '新地址');
    expect(second.cabinets, 5);
    expect(second.cabinetsDate, '2025-06-02');
    expect(second.lat, 24.8);
    expect(third.country, ArcadeCountry.jp);
    expect(third.region, '東京都');
  });

  test('缺欄、重複 id 或無法判斷台灣縣市時停止', () {
    expect(() => buildArcades('名稱,地址', _date), throwsFormatException);
    expect(
      () => buildArcades('$_header\n${_row('20079')}\n${_row('20079')}', _date),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          '訊息',
          contains('id 重複'),
        ),
      ),
    );
    expect(
      () => buildArcades(
        '$_header\n${_row('1', name: '甲店', address: 'Taiwan')}'
        '\n${_row('2', name: '乙店', address: 'Taiwan')}',
        _date,
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          '訊息',
          allOf(contains('甲店'), contains('乙店')),
        ),
      ),
    );
  });
}
