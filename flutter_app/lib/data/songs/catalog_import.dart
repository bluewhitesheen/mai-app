/// 啟動時匯入內建歌曲資料。在背景解析，只在比裝著的新時寫入資料庫
/// （[shouldImportCatalog]；線上更新在 `catalog_update.dart`）。
/// 失敗時記錄原因，保留原有資料並回傳 [CatalogImportStatus.failed]。
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../db/app_database.dart';
import '../db/catalog_dao.dart';
import 'bundled_catalog.dart';
import 'catalog.dart';

/// 資料庫裡目前裝的歌曲資料（`catalog_meta` 的一部分），可以傳給別的 isolate。
typedef InstalledCatalog = ({
  String dataVersion,
  int formatVersion,
  String? sourceDate,
  bool downloaded,
});

InstalledCatalog? installedCatalogOf(DbCatalogMeta? meta) => meta == null
    ? null
    : (
        dataVersion: meta.dataVersion,
        formatVersion: meta.formatVersion,
        sourceDate: meta.sourceDate,
        downloaded: meta.source == CatalogSource.downloaded,
      );

/// 要不要用這一份換掉 [installed]：內容不同，而且日期不比它舊。同一天的，內建的
/// （[bundled]）不蓋掉下載的。
bool shouldImportCatalog({
  required String dataVersion,
  required String? sourceDate,
  required InstalledCatalog? installed,
  bool bundled = true,
}) {
  if (installed == null || installed.formatVersion != catalogFormatVersion) {
    return true;
  }
  if (installed.dataVersion == dataVersion) return false;
  final installedDate = installed.sourceDate;
  if (sourceDate == null || installedDate == null) return true;
  // 都是 YYYY-MM-DD，照字串比就是照日期比。
  final order = sourceDate.compareTo(installedDate);
  return order > 0 || order == 0 && !(bundled && installed.downloaded);
}

/// 資料格式沒錯，但內容不合理，不匯入（[checkCatalogContent]）。
class CatalogRejectedException implements Exception {
  const CatalogRejectedException(this.message);

  final String message;

  @override
  String toString() => 'CatalogRejectedException: $message';
}

void checkCatalogContent(Catalog catalog) {
  final songs = catalog.songs.length, charts = catalog.charts.length;
  if (songs == 0 || charts == 0) {
    throw CatalogRejectedException('歌曲資料是空的（$songs 首、$charts 個譜面）');
  }
}

/// 解 [bytes]（UTF-8 的精簡格式 JSON）。不用換掉 [installed] 時
/// 回傳 null，要換才完整解析。格式錯誤丟 [FormatException]
/// （含 [UnsupportedCatalogFormatException]）。在呼叫端的 isolate 跑。
Catalog? decodeCatalogIfChanged(Uint8List bytes, InstalledCatalog? installed) {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is Map &&
      json['formatVersion'] == catalogFormatVersion &&
      json['dataVersion'] is String &&
      (json['sourceDate'] == null || json['sourceDate'] is String) &&
      !shouldImportCatalog(
        dataVersion: json['dataVersion'] as String,
        sourceDate: json['sourceDate'] as String?,
        installed: installed,
      )) {
    return null;
  }
  return parseCatalog(json);
}

/// 把 [bytes] 解碼、解析成 [Catalog]；不用換掉 [installed] 時回傳 null。
typedef CatalogDecoder = Future<Catalog?> Function(
  Uint8List bytes,
  InstalledCatalog? installed,
);

/// [decodeCatalogIfChanged] 放在新的 isolate 跑（正式 app 用這個）。
Future<Catalog?> decodeCatalogInBackground(
  Uint8List bytes,
  InstalledCatalog? installed,
) => Isolate.run(
  () => decodeCatalogIfChanged(bytes, installed),
  debugName: 'catalog decode',
);

/// [decodeCatalogIfChanged] 直接在目前的 isolate 跑（widget 測試的假時間裡
/// 等不到別的 isolate，用這個）。
Future<Catalog?> decodeCatalogInline(
  Uint8List bytes,
  InstalledCatalog? installed,
) async => decodeCatalogIfChanged(bytes, installed);

enum CatalogImportStatus {
  /// 匯入了新的資料
  imported,

  /// 資料庫裡已經是這份，沒動
  upToDate,

  /// 失敗；資料庫沒動
  failed,
}

class CatalogImportResult {
  const CatalogImportResult({
    required this.status,
    required this.dataVersion,
    this.replaced,
    this.error,
  });

  final CatalogImportStatus status;

  /// 匯入之後資料庫裡的資料版本；null 表示資料庫裡沒有歌曲資料
  /// （第一次啟動就匯入失敗）
  final String? dataVersion;

  /// 有匯入時 [CatalogDao.replaceCatalog] 的結果
  final CatalogReplaceResult? replaced;

  /// 失敗的原因（只給 log 和測試看）
  final Object? error;

  /// 資料庫裡有歌曲資料可以用（新的或舊的）
  bool get hasCatalog => dataVersion != null;
}

/// 讀 [loadBytes] 的歌曲資料，跟資料庫比對後決定要不要匯入。不丟例外，見檔案開頭。
Future<CatalogImportResult> importCatalogIfChanged(
  AppDatabase db, {
  required Future<Uint8List> Function() loadBytes,
  CatalogDecoder decode = decodeCatalogInBackground,
  DateTime? now,
}) async {
  DbCatalogMeta? meta;
  var writing = false;
  try {
    meta = await db.catalogDao.currentMeta();
    final installed = installedCatalogOf(meta);
    final catalog = await decode(await loadBytes(), installed);
    if (catalog == null) {
      return CatalogImportResult(
        status: CatalogImportStatus.upToDate,
        dataVersion: meta?.dataVersion,
      );
    }
    checkCatalogContent(catalog);
    writing = true;
    final replaced = await db.catalogDao.replaceCatalog(catalog, now: now);
    debugPrint(
      '[catalog] imported ${catalog.dataVersion}: '
      '${replaced.songs} songs, ${replaced.charts} charts '
      '(was ${meta?.dataVersion ?? 'empty'})',
    );
    return CatalogImportResult(
      status: CatalogImportStatus.imported,
      dataVersion: catalog.dataVersion,
      replaced: replaced,
    );
  } catch (e) {
    // 寫入時會重新對應成績，資料庫例外可能帶著使用者的曲名，不印內容。寫入前的
    // 錯誤只跟歌曲資料檔有關；FormatException 的 toString 會附上一大段原始內容，
    // 只印 message。
    final detail = writing
        ? 'database write'
        : e is FormatException
        ? e.message
        : '$e';
    debugPrint(
      '[catalog] import failed (${e.runtimeType}): $detail; '
      'keeping ${meta?.dataVersion ?? 'no catalog'}',
    );
    return CatalogImportResult(
      status: CatalogImportStatus.failed,
      dataVersion: meta?.dataVersion,
      error: e,
    );
  }
}

/// 匯入 app 內建的歌曲資料（[bundledCatalogAsset]）。
Future<CatalogImportResult> importBundledCatalog(
  AppDatabase db, {
  AssetBundle? bundle,
  CatalogDecoder decode = decodeCatalogInBackground,
  DateTime? now,
}) => importCatalogIfChanged(
  db,
  loadBytes: () async {
    final data = await (bundle ?? rootBundle).load(bundledCatalogAsset);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  },
  decode: decode,
  now: now,
);
