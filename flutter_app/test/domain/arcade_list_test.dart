import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/domain/arcade_list.dart';

const _taipei = Arcade(
  id: '1',
  name: 'ＧｉＧＯ ガガ',
  nameZh: '測試店 & 夥伴',
  address: 'Taipei Central',
  country: ArcadeCountry.tw,
  region: '台北市',
  lat: 25,
  lng: 121.5,
  placeId: 'place+id',
);
const _tokyo = Arcade(
  id: '2',
  name: 'SEGA',
  address: '昭和通り 1-2',
  country: ArcadeCountry.jp,
  region: '東京都',
  lat: 35.7,
  lng: 139.7,
);

void main() {
  test('arcadeRegionLabel：拿掉都府県縣市，北海道不變', () {
    expect(
      [
        for (final r in ['富山県', '神奈川県', '東京都', '京都府', '北海道', '台北市', '苗栗縣'])
          arcadeRegionLabel(r),
      ],
      ['富山', '神奈川', '東京', '京都', '北海道', '台北', '苗栗'],
    );
  });

  test('實際資料的地區拿掉縣市後不會撞名（例如新竹市和新竹縣）', () {
    final json =
        jsonDecode(File('assets/arcades.json').readAsStringSync()) as Map;
    final regions = {
      for (final a in json['arcades'] as List) (a as Map)['region'] as String,
    };
    expect(regions.map(arcadeRegionLabel).toSet(), hasLength(regions.length));
  });

  test('大圓距離及顯示門檻', () {
    const origin = (lat: 0.0, lng: 0.0);
    expect(arcadeDistanceKm(origin, origin), 0);
    expect(arcadeDistanceKm(origin, (lat: 0, lng: 1)), closeTo(111.195, .001));
    expect(
      arcadeDistanceKm(origin, (lat: 0, lng: 180)),
      closeTo(20015.09, .01),
    );
    expect(arcadeDistanceLabel(.386), '390 m');
    expect(arcadeDistanceLabel(1), '1.0 km');
    expect(arcadeDistanceLabel(10.27), '10.3 km');
    expect(arcadeDistanceLabel(100.7), '101 km');
  });

  test('多詞可跨欄比對，搭配國家與地區篩選', () {
    const arcades = [_tokyo, _taipei];
    expect(
      buildArcadeList(arcades, query: 'gigo　ｶﾞｶﾞ 測試店 ＣＥＮＴＲＡＬ 台北').single.arcade,
      _taipei,
    );
    expect(buildArcadeList(arcades, query: 'gigo 東京'), isEmpty);
    expect(
      buildArcadeList(arcades, country: ArcadeCountry.jp).single.arcade,
      _tokyo,
    );
    expect(buildArcadeList(arcades, region: '台北市').single.arcade, _taipei);
    expect(
      buildArcadeList(arcades, country: ArcadeCountry.jp, region: '台北市'),
      isEmpty,
    );
  });

  test('沒位置保留原順序，有位置按距離排序，同距離保留原順序', () {
    const other = Arcade(
      id: '3',
      name: '另一家',
      address: 'Taipei',
      country: ArcadeCountry.tw,
      region: '台北市',
      lat: 25,
      lng: 121.5,
    );
    const arcades = [_tokyo, _taipei, other];
    expect(buildArcadeList(arcades).map((entry) => entry.arcade), arcades);
    final sorted = buildArcadeList(arcades, location: (lat: 25, lng: 121.5));
    expect(sorted.map((entry) => entry.arcade), [_taipei, other, _tokyo]);
    expect(sorted.first.distanceKm, 0);
  });

  test('地圖網址正確編碼中文、空白和特殊字元', () {
    final uri = arcadeMapUri(_taipei);
    expect(uri.origin, 'https://www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {
      'api': '1',
      'query': '測試店 & 夥伴',
      'query_place_id': 'place+id',
    });
    expect(arcadeMapUri(_tokyo).queryParameters, {
      'api': '1',
      'query': 'SEGA 昭和通り 1-2',
    });
  });
}
