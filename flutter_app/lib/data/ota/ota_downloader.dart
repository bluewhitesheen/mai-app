/// 下載版本檔和歌曲資料，並驗證歌曲資料（T17a）。不碰資料庫。
///
/// 接到 `importCatalogIfChanged` 的用法（`entry` 是版本檔的 `catalog`，先用
/// `shouldImportCatalog` 決定要不要下載）：
///
/// ```dart
/// importCatalogIfChanged(
///   db,
///   source: CatalogSource.ota,
///   loadBytes: () => downloader.fetchCatalogBytes(entry),
///   decode: verifyingCatalogDecoder(entry),
/// );
/// ```
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import '../songs/catalog.dart';
import '../songs/catalog_import.dart';
import 'ota_client.dart';
import 'ota_manifest.dart';

/// 版本檔的大小上限（實際約 0.5 KB）
const otaMaxManifestBytes = 64 * 1024;

/// 歌曲資料解壓後的大小上限（實際約 1.1 MB）
const otaMaxCatalogBytes = 10 * 1024 * 1024;

class OtaDownloader {
  const OtaDownloader(this._client);

  final OtaClient _client;

  /// 下載並解析版本檔。版本檔裡的網址也要通過 [OtaClient.allowUrl]。
  Future<OtaManifest> fetchManifest(Uri url) async => parseOtaManifest(
    await _client.getBytes(url, maxBytes: otaMaxManifestBytes),
    allowUrl: _client.allowUrl,
  );

  /// 下載 [entry] 的歌曲資料。格式版本不支援，或寫的大小超過
  /// [otaMaxCatalogBytes]，就不下載。
  ///
  /// 回傳的內容**還沒驗證**，要交給 [verifyingCatalogDecoder]。
  Future<Uint8List> fetchCatalogBytes(OtaCatalogEntry entry) async {
    if (entry.formatVersion != catalogFormatVersion) {
      throw OtaException(
        OtaErrorKind.unsupportedVersion,
        '歌曲資料的格式版本是 ${entry.formatVersion}，'
        '這個 app 只支援 $catalogFormatVersion',
      );
    }
    if (entry.bytes > otaMaxCatalogBytes) {
      throw OtaException(
        OtaErrorKind.tooLarge,
        '歌曲資料有 ${entry.bytes} bytes，上限是 $otaMaxCatalogBytes',
      );
    }
    return _client.getBytes(entry.url, maxBytes: entry.bytes);
  }
}

/// 驗證並解析下載的歌曲資料（[verifyCatalogBytes]），在另一個 isolate 跑，算雜湊
/// 和解析都不會卡住畫面。依 [shouldImportCatalog] 不用換時回 null。
CatalogDecoder verifyingCatalogDecoder(OtaCatalogEntry entry) =>
    (bytes, installed, source) => Isolate.run(() {
      final catalog = verifyCatalogBytes(bytes, entry);
      final import = shouldImportCatalog(
        source: source,
        dataVersion: catalog.dataVersion,
        sourceDate: catalog.sourceDate,
        installed: installed,
      );
      return import ? catalog : null;
    }, debugName: 'ota catalog verify');

/// 確認 [bytes] 就是 [entry] 說的那份：大小、sha256，解析後再核對格式版本、
/// 資料版本、日期、歌曲數、譜面數。在呼叫端的 isolate 跑。
///
/// 雜湊不符丟 [OtaErrorKind.hashMismatch]，其他不符丟
/// [OtaErrorKind.invalidContent]。
Catalog verifyCatalogBytes(Uint8List bytes, OtaCatalogEntry entry) {
  void check(String what, Object? actual, Object? expected) {
    if (actual != expected) {
      throw OtaException(
        OtaErrorKind.invalidContent,
        '歌曲資料的$what是 $actual，版本檔寫 $expected',
      );
    }
  }

  check('大小', bytes.length, entry.bytes);
  final hash = '${crypto.sha256.convert(bytes)}';
  if (hash != entry.sha256) {
    throw OtaException(
      OtaErrorKind.hashMismatch,
      '歌曲資料的 sha256 是 $hash，版本檔寫 ${entry.sha256}',
    );
  }

  final Catalog catalog;
  try {
    catalog = parseCatalog(jsonDecode(utf8.decode(bytes)));
  } on FormatException catch (e) {
    // 只留 message：FormatException 會帶著整份原始內容
    throw OtaException(OtaErrorKind.invalidContent, e.message);
  }
  check('格式版本', catalog.formatVersion, entry.formatVersion);
  check('資料版本', catalog.dataVersion, entry.dataVersion);
  check('日期', catalog.sourceDate, entry.sourceDate);
  check('歌曲數', catalog.songs.length, entry.songCount);
  check('譜面數', catalog.charts.length, entry.chartCount);
  return catalog;
}
