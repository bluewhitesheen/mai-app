/// 附近機廳的搜尋、篩選與距離，與畫面和定位服務分開。
library;

import 'dart:math' as math;

import '../data/arcades/arcade.dart';
import 'song_list.dart' show normalizeForSearch;

/// 用 haversine 公式算大圓距離（公里）。
double arcadeDistanceKm(
  ({double lat, double lng}) from,
  ({double lat, double lng}) to,
) {
  const radians = math.pi / 180;
  final latDelta = math.sin((to.lat - from.lat) * radians / 2);
  final lngDelta = math.sin((to.lng - from.lng) * radians / 2);
  final a =
      latDelta * latDelta +
      math.cos(from.lat * radians) *
          math.cos(to.lat * radians) *
          lngDelta *
          lngDelta;
  return 6371 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
}

String arcadeDistanceLabel(double km) {
  // 0.995 以上四捨五入會變成 1000 m
  if (km < 0.995) return '${(km * 100).round() * 10} m';
  return '${km.toStringAsFixed(km < 100 ? 1 : 0)} km';
}

/// 選單上的地區名稱，拿掉行政區的字：`富山県` → `富山`、`台北市` → `台北`。
/// 北海道的「道」是名字的一部分，留著。
String arcadeRegionLabel(String region) =>
    region.replaceFirst(RegExp(r'[都府県縣市]$'), '');

typedef ArcadeListEntry = ({Arcade arcade, double? distanceKm});

List<ArcadeListEntry> buildArcadeList(
  List<Arcade> arcades, {
  String query = '',
  ArcadeCountry? country,
  String? region,
  ({double lat, double lng})? location,
}) {
  final normalized = _normalize(query);
  final words = normalized.isEmpty
      ? const <String>[]
      : normalized.split(RegExp(r'\s+'));
  final matches = <(int, ArcadeListEntry)>[];
  for (final (i, arcade) in arcades.indexed) {
    if ((country != null && arcade.country != country) ||
        (region != null && arcade.region != region)) {
      continue;
    }
    if (words.isNotEmpty) {
      final fields = [
        arcade.name,
        ?arcade.nameZh,
        arcade.address,
        arcade.region,
      ].map(_normalize).toList();
      if (!words.every((word) => fields.any((field) => field.contains(word)))) {
        continue;
      }
    }
    matches.add((
      i,
      (
        arcade: arcade,
        distanceKm: location == null
            ? null
            : arcadeDistanceKm(location, (lat: arcade.lat, lng: arcade.lng)),
      ),
    ));
  }
  if (location != null) {
    // 同距離時維持來源的順序。
    matches.sort((a, b) {
      final distanceOrder = a.$2.distanceKm!.compareTo(b.$2.distanceKm!);
      return distanceOrder == 0 ? a.$1.compareTo(b.$1) : distanceOrder;
    });
  }
  return [for (final match in matches) match.$2];
}

Uri arcadeMapUri(Arcade arcade) =>
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': arcade.placeId == null
          ? '${arcade.name} ${arcade.address}'
          : arcade.nameZh ?? arcade.name,
      'query_place_id': ?arcade.placeId,
    });

// 日文店名也可能用半形片假名。先轉全形，再合併濁音和半濁音。
String _normalize(String text) {
  const kana =
      '。「」、・ヲァィゥェォャュョッーアイウエオカキクケコ'
      'サシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン\u3099\u309A';
  final widened = String.fromCharCodes(
    text.runes.map((rune) {
      return rune >= 0xFF61 && rune <= 0xFF9F
          ? kana.codeUnitAt(rune - 0xFF61)
          : rune;
    }),
  );
  final voiced = widened.replaceAllMapped(
    RegExp(r'([ウカキクケコサシスセソタチツテトハヒフヘホワヰヱヲ])\u3099|([ハヒフヘホ])\u309A'),
    (match) {
      if (match[2] case final base?) {
        return String.fromCharCode(base.codeUnitAt(0) + 2);
      }
      final base = match[1]!;
      const bases = 'ウワヰヱヲ';
      final index = bases.indexOf(base);
      return index < 0
          ? String.fromCharCode(base.codeUnitAt(0) + 1)
          : 'ヴヷヸヹヺ'[index];
    },
  );
  return normalizeForSearch(voiced);
}
