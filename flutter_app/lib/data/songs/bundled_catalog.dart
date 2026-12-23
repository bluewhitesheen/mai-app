/// 內建在 app 裡的歌曲資料（第一次啟動、OTA 失敗時的備援）。
///
/// 檔案由 `tool/build_catalog.dart` 產生，在 `pubspec.yaml` 登記成 asset。
/// 啟動時匯入資料庫的流程（比對 `catalog_meta.data_version`、在 isolate 解析）
/// 見 `catalog_import.dart`。
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'catalog.dart';

const bundledCatalogAsset = 'assets/catalog.json';

/// `catalog_meta.source` 的值
abstract final class CatalogSource {
  static const bundled = 'bundled';
  static const ota = 'ota';
}

/// 讀內建的歌曲資料。格式版本不對丟 [UnsupportedCatalogFormatException]，
/// 其他格式錯誤丟 [FormatException]。
Future<Catalog> loadBundledCatalog([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(bundledCatalogAsset);
  return parseCatalog(jsonDecode(text));
}
