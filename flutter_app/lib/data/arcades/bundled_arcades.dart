import 'dart:convert';

import 'package:flutter/services.dart';

import 'arcade.dart';

const bundledArcadesAsset = 'assets/arcades.json';

/// 讀取轉檔工具產生的內建機廳資料。
Future<ArcadeCatalog> loadBundledArcades([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(bundledArcadesAsset);
  return parseArcades(jsonDecode(text));
}
