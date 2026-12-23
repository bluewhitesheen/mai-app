/// 啟動時把內建歌曲資料（`assets/catalog.json`）匯入資料庫。
///
/// 流程（[importCatalogIfChanged]）：
/// 1. 讀資料庫的 `catalog_meta`（目前裝的是哪一版）。
/// 2. 讀 asset 的 bytes（主 isolate，只是複製檔案內容）。
/// 3. 在**另一個 isolate**（[decodeCatalogInBackground]，`Isolate.run`）解 UTF-8、
///    解 JSON，先比對 `dataVersion`（[shouldImportCatalog]），要匯入才完整解析。
///    一樣的話什麼都不回傳，主 isolate 不用接 7000 多個譜面。
/// 4. 要匯入就用 [CatalogDao.replaceCatalog]（一個交易；正式 app 的資料庫本身
///    就在 drift_flutter 的背景 isolate）。
///
/// 任何一步失敗都**不丟例外**：記 log、回傳 [CatalogImportStatus.failed]，
/// 資料庫維持原狀（有舊資料就照用）。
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
  String source,
  String? sourceDate,
});

InstalledCatalog? installedCatalogOf(DbCatalogMeta? meta) => meta == null
    ? null
    : (
        dataVersion: meta.dataVersion,
        source: meta.source,
        sourceDate: meta.sourceDate,
      );

/// 要不要用這份資料（[dataVersion]、[sourceDate]）換掉資料庫裡的 [installed]。
///
/// - 資料庫還沒有歌曲資料：要。
/// - `dataVersion` 一樣：不要（只比一不一樣，不比大小）。
/// - 資料庫裡的是 OTA 下載的（T17a）：只有這份的 `sourceDate` 比較新才要，
///   避免 app 每次啟動都用內建的舊資料蓋掉 OTA 的新資料。日期缺一個就不要。
/// - 其他（資料庫裡是舊的內建資料，通常是 app 更新了）：要。
bool shouldImportCatalog({
  required String dataVersion,
  required String? sourceDate,
  required InstalledCatalog? installed,
}) {
  if (installed == null) return true;
  if (installed.dataVersion == dataVersion) return false;
  if (installed.source == CatalogSource.ota) {
    final mine = sourceDate, theirs = installed.sourceDate;
    if (mine == null || theirs == null) return false;
    return mine.compareTo(theirs) > 0;
  }
  return true;
}

/// 解 [bytes]（UTF-8 的精簡格式 JSON）。不用換掉 [installed] 時回傳 null，
/// 要換才完整解析。格式錯誤丟 [FormatException]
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

  /// 資料庫裡已經是這份（或更新的 OTA 資料），沒動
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
  String source = CatalogSource.bundled,
  DateTime? now,
}) async {
  DbCatalogMeta? meta;
  try {
    meta = await db.catalogDao.currentMeta();
    final catalog = await decode(await loadBytes(), installedCatalogOf(meta));
    if (catalog == null) {
      return CatalogImportResult(
        status: CatalogImportStatus.upToDate,
        dataVersion: meta?.dataVersion,
      );
    }
    final replaced = await db.catalogDao.replaceCatalog(
      catalog,
      source: source,
      now: now,
    );
    debugPrint(
      '[catalog] imported $source ${catalog.dataVersion}: '
      '${replaced.songs} songs, ${replaced.charts} charts '
      '(was ${meta?.dataVersion ?? 'empty'})',
    );
    return CatalogImportResult(
      status: CatalogImportStatus.imported,
      dataVersion: catalog.dataVersion,
      replaced: replaced,
    );
  } catch (e) {
    // 錯誤訊息只跟歌曲資料檔有關，沒有個資。FormatException 的 toString 會附上
    // 一大段原始內容，只印 message。
    final detail = e is FormatException ? e.message : '$e';
    debugPrint(
      '[catalog] import $source failed (${e.runtimeType}): $detail; '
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
