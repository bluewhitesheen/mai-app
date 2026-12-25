/// 內建機廳資料，格式由 tool/build_arcades.dart 產生。
library;

const arcadeFormatVersion = 1;

enum ArcadeCountry {
  tw('台灣'),
  jp('日本');

  const ArcadeCountry(this.label);
  final String label;

  bool contains(double lat, double lng) => switch (this) {
    jp => lat >= 24 && lat <= 45.6 && lng >= 122.9 && lng <= 146,
    tw => lat >= 21.8 && lat <= 26.5 && lng >= 118 && lng <= 122.1,
  };
}

class Arcade {
  const Arcade({
    required this.id,
    required this.name,
    required this.address,
    required this.country,
    required this.region,
    required this.lat,
    required this.lng,
    this.nameZh,
    this.placeId,
    this.cabinets,
    this.cabinetsDate,
  });

  final String id;
  final String name;
  final String address;
  final ArcadeCountry country;
  final String region;
  final double lat;
  final double lng;
  final String? nameZh;
  final String? placeId;
  final int? cabinets;
  final String? cabinetsDate;
}

class ArcadeCatalog {
  ArcadeCatalog({required this.sourceDate, required List<Arcade> arcades})
    : arcades = List.unmodifiable(arcades);

  final String sourceDate;
  final List<Arcade> arcades;
}

ArcadeCatalog parseArcades(Object? json) {
  if (json is! Map) throw const FormatException('機廳資料最上層不是物件');
  final version = json['formatVersion'];
  if (version is! int || version != arcadeFormatVersion) {
    throw FormatException('不支援的機廳資料格式版本：$version');
  }
  final sourceDate = _date(json['sourceDate'], 'sourceDate');
  final rows = json['arcades'];
  if (rows is! List) throw const FormatException('arcades 不是陣列');

  final ids = <String>{};
  final arcades = <Arcade>[];
  for (final (i, row) in rows.indexed) {
    if (row is! Map) throw FormatException('arcades[$i] 不是物件');
    String requiredText(String key) => _nonEmpty(row[key], 'arcades[$i].$key');
    String? optionalText(String key) =>
        row.containsKey(key) ? requiredText(key) : null;

    final id = requiredText('id');
    if (!RegExp(r'^\d+$').hasMatch(id) || !ids.add(id)) {
      throw FormatException('機廳 id 格式錯誤或重複：$id');
    }
    final country = ArcadeCountry.values.asNameMap()[requiredText('country')];
    final lat = row['lat'];
    final lng = row['lng'];
    if (country == null ||
        lat is! num ||
        lng is! num ||
        !country.contains(lat.toDouble(), lng.toDouble())) {
      throw FormatException('機廳 $id 的國家或座標不正確');
    }

    final cabinets = row['cabinets'];
    final cabinetsDate = row.containsKey('cabinetsDate')
        ? _date(row['cabinetsDate'], '機廳 $id 的 cabinetsDate')
        : null;
    if ((row.containsKey('cabinets') && (cabinets is! int || cabinets < 0)) ||
        (cabinetsDate != null && cabinets == null)) {
      throw FormatException('機廳 $id 的機台資料不正確');
    }
    arcades.add(
      Arcade(
        id: id,
        name: requiredText('name'),
        nameZh: optionalText('nameZh'),
        address: requiredText('address'),
        country: country,
        region: requiredText('region'),
        lat: lat.toDouble(),
        lng: lng.toDouble(),
        placeId: optionalText('placeId'),
        cabinets: cabinets as int?,
        cabinetsDate: cabinetsDate,
      ),
    );
  }
  return ArcadeCatalog(sourceDate: sourceDate, arcades: arcades);
}

String _nonEmpty(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('$field 必須是非空字串');
}

String _date(Object? value, String field) {
  if (value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    final date = DateTime.tryParse(value);
    if (date != null && date.toIso8601String().startsWith('${value}T')) {
      return value;
    }
  }
  throw FormatException('$field 必須是有效的 YYYY-MM-DD 日期');
}
