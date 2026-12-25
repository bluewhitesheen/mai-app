import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/data/arcades/bundled_arcades.dart';

import '../../../tool/src/arcade_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('內建機廳 asset 可讀取，沒有營業時間，人工修正有生效', () async {
    final catalog = await loadBundledArcades();
    expect(catalog.arcades, isNotEmpty);
    expect(
      catalog.arcades.any((arcade) => arcade.country == ArcadeCountry.tw),
      isTrue,
    );
    expect(
      catalog.arcades.any((arcade) => arcade.country == ArcadeCountry.jp),
      isTrue,
    );
    final byId = {for (final arcade in catalog.arcades) arcade.id: arcade};
    for (final MapEntry(key: id, value: fix) in arcadeOverrides.entries) {
      expect(byId[id]?.lat, fix.closed ? isNull : fix.lat, reason: id);
      expect(byId[id]?.lng, fix.closed ? isNull : fix.lng, reason: id);
    }
    expect(byId['20079']!.address, contains('武昌街二段134號'));
    final json = await rootBundle.loadString(bundledArcadesAsset);
    expect(json, isNot(contains('"hours')));
  });

  test('拒絕未知版本、無效日期和不完整資料', () {
    for (final json in [
      {'formatVersion': 2, 'sourceDate': '2026-10-26', 'arcades': []},
      {'formatVersion': 1.0, 'sourceDate': '2026-10-26', 'arcades': []},
      {'formatVersion': 1, 'sourceDate': '2026-02-30', 'arcades': []},
      {
        'formatVersion': 1,
        'sourceDate': '2026-10-26',
        'arcades': [{}],
      },
    ]) {
      expect(() => parseArcades(json), throwsFormatException);
    }
  });
}
