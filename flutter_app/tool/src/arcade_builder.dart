/// 轉換 JP-maimai-Net 的機廳資料。檔案讀寫在 tool/build_arcades.dart。
library;

import 'dart:convert';

import 'package:mai_app/data/arcades/arcade.dart';

import 'arcade_csv.dart';
import 'arcade_overrides.dart';

const _columns = [
  '名稱',
  '地址',
  '都道府縣',
  '詳細連結',
  '緯度',
  '經度',
  '中文名',
  'google_place_id',
  '機台',
];

// 先比對容易被較短地名包含的縣市，最後用行政區名稱補判。
const _taiwanRegions = {
  'NEWTAIPEI': '新北市',
  'TAIPEI': '台北市',
  'KEELUNG': '基隆市',
  'TAOYUAN': '桃園市',
  'HSINCHUCOUNTY': '新竹縣',
  'HSINCHU': '新竹市',
  'MIAOLI': '苗栗縣',
  'TAICHUNG': '台中市',
  'CHANGHUA': '彰化縣',
  'NANTOU': '南投縣',
  'YUNLIN': '雲林縣',
  'CHIAYICOUNTY': '嘉義縣',
  'CHIAYI': '嘉義市',
  'TAINAN': '台南市',
  'KAOHSIUNG': '高雄市',
  'PINGTUNG': '屏東縣',
  'YILAN': '宜蘭縣',
  'HUALIEN': '花蓮縣',
  'TAITUNG': '台東縣',
  'PENGHU': '澎湖縣',
  'KINMEN': '金門縣',
  'LIENCHIANG': '連江縣',
  'NANGANGDIST': '台北市',
  'SANMINDIST': '高雄市',
};

String? _taiwanRegion(String address) {
  final letters = address.replaceAll(RegExp('[^a-zA-Z]'), '').toUpperCase();
  for (final MapEntry(:key, :value) in _taiwanRegions.entries) {
    if (letters.contains(key)) return value;
  }
  return null;
}

typedef ArcadeBuild = ({
  String json,
  int count,
  int closed,
  int invalidCoordinates,
  List<String> warnings,
});

ArcadeBuild buildArcades(
  String csv,
  String sourceDate, {
  Map<String, ArcadeOverride> overrides = arcadeOverrides,
}) {
  final records = parseArcadeCsv(csv);
  if (records.isEmpty) throw const FormatException('arcades.csv 沒有表頭');
  final header = records.first;
  if (header.toSet().length != header.length) {
    throw const FormatException('arcades.csv 有重複的表頭');
  }
  final columns = {for (final name in _columns) name: header.indexOf(name)};
  final missing = _columns.where((name) => columns[name] == -1);
  if (missing.isNotEmpty) {
    throw FormatException('arcades.csv 缺少欄位：${missing.join('、')}');
  }

  final ids = <String>{};
  final warnings = <String>[];
  final unknownRegions = <String>[];
  final rows = <Map<String, Object?>>[];
  var closed = 0;
  var invalidCoordinates = 0;
  for (final (i, record) in records.skip(1).indexed) {
    if (record.length != header.length) {
      throw FormatException('arcades.csv 第 ${i + 2} 筆的欄位數不符');
    }
    String field(String key) => record[columns[key]!].trim();
    final name = field('名稱');
    final link = Uri.tryParse(field('詳細連結'));
    final id = link?.queryParameters['sid'];
    if (id == null || !RegExp(r'^\d+$').hasMatch(id)) {
      throw FormatException('找不到機廳 $name 的 sid（第 ${i + 2} 筆）');
    }
    if (!ids.add(id)) throw FormatException('機廳 id 重複：$id（$name）');

    final override = overrides[id];
    if (override?.closed ?? false) {
      closed++;
      continue;
    }

    final address = field('地址');
    final prefecture = field('都道府縣');
    final country = prefecture == '台灣' ? ArcadeCountry.tw : ArcadeCountry.jp;
    final region = country == ArcadeCountry.tw
        ? _taiwanRegion(address)
        : prefecture;
    if (region == null) unknownRegions.add(name);

    final lat = override?.lat ?? double.tryParse(field('緯度'));
    final lng = override?.lng ?? double.tryParse(field('經度'));
    if (lat == null || lng == null || !country.contains(lat, lng)) {
      warnings.add('座標無效或超出${country.label}範圍，略過 $name（$id）');
      invalidCoordinates++;
      continue;
    }

    final (cabinets, cabinetsDate) = _cabinets(field('機台'), name);
    rows.add({
      'id': id,
      'name': name,
      if (field('中文名').isNotEmpty) 'nameZh': field('中文名'),
      'address': override?.address ?? address,
      'country': country.name,
      'region': region,
      'lat': lat,
      'lng': lng,
      if (field('google_place_id').isNotEmpty)
        'placeId': field('google_place_id'),
      'cabinets': ?cabinets,
      'cabinetsDate': ?cabinetsDate,
    });
  }
  if (unknownRegions.isNotEmpty) {
    throw FormatException('判斷不出台灣縣市：${unknownRegions.join('、')}');
  }
  for (final id in overrides.keys) {
    if (!ids.contains(id)) warnings.add('來源找不到人工修正的 sid $id');
  }

  final date = sourceDate.replaceFirst('\uFEFF', '').trim();
  // 寫檔前用 app 的解析器驗證欄位。
  parseArcades({
    'formatVersion': arcadeFormatVersion,
    'sourceDate': date,
    'arcades': rows,
  });
  final json =
      '{\n"formatVersion":$arcadeFormatVersion,\n'
      '"sourceDate":${jsonEncode(date)},\n'
      '"arcades":[\n${rows.map(jsonEncode).join(',\n')}\n]\n}\n';
  return (
    json: json,
    count: rows.length,
    closed: closed,
    invalidCoordinates: invalidCoordinates,
    warnings: List.unmodifiable(warnings),
  );
}

(int?, String?) _cabinets(String text, String name) {
  if (text.isEmpty) return (null, null);
  final Object? entries;
  try {
    entries = jsonDecode(text);
  } on FormatException {
    throw FormatException('機廳 $name 的機台不是有效 JSON');
  }
  if (entries is! List) throw FormatException('機廳 $name 的機台不是陣列');
  int? count;
  String? oldest;
  for (final entry in entries) {
    if (entry is! Map || entry['g'] is! String) {
      throw FormatException('機廳 $name 的機台缺少遊戲名稱');
    }
    if (entry['g'] != 'maimai') continue;
    final n = entry['n'];
    final date = entry['upd'];
    if (n is! int || n < 0 || (date != null && date is! String)) {
      throw FormatException('機廳 $name 的 maimai 機台數量或日期不正確');
    }
    count = (count ?? 0) + n;
    if (date is String &&
        date.isNotEmpty &&
        (oldest == null || date.compareTo(oldest) < 0)) {
      oldest = date;
    }
  }
  return (count, oldest);
}
