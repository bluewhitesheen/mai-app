/// 把歌曲資料匯入資料庫：啟動時的內建資料（`assets/catalog.json`），以及 OTA
/// 下載的資料（T17a）。
///
/// 流程（[importCatalogIfChanged]）：
/// 1. 讀資料庫的 `catalog_meta`（目前裝的是哪一版）。
/// 2. 讀資料的 bytes（內建的是 asset；主 isolate，只是複製檔案內容）。
/// 3. 在**另一個 isolate**（[decodeCatalogInBackground]，`Isolate.run`）解 UTF-8、
///    解 JSON，先決定要不要換（[shouldImportCatalog]），要匯入才完整解析。
///    不用換的話什麼都不回傳，主 isolate 不用接 7000 多個譜面。
/// 4. 檢查內容合不合理（[checkCatalogContent]：空目錄、OTA 數量大減）。
/// 5. 通過才用 [CatalogDao.replaceCatalog]（一個交易；正式 app 的資料庫本身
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
  int formatVersion,
  int songCount,
  int chartCount,
});

InstalledCatalog? installedCatalogOf(DbCatalogMeta? meta) => meta == null
    ? null
    : (
        dataVersion: meta.dataVersion,
        source: meta.source,
        sourceDate: meta.sourceDate,
        formatVersion: meta.formatVersion,
        songCount: meta.songCount,
        chartCount: meta.chartCount,
      );

/// 要不要用新來的資料（[source]、[dataVersion]、[sourceDate]）換掉資料庫裡的
/// [installed]。
///
/// | 已安裝 | 新來的 | 規則 |
/// |---|---|---|
/// | 沒有 | 任何 | 換 |
/// | 格式版本和 [catalogFormatVersion] 不同 | 內建 | 直接換 |
/// | OTA | OTA | `dataVersion` 不同就換，不看日期（同日修正版、Roll back） |
/// | 內建 | OTA | `dataVersion` 不同，且 `sourceDate` 不早於內建才換 |
/// | OTA | 內建 | `dataVersion` 不同，且內建的 `sourceDate` 嚴格較新才換 |
/// | 內建 | 內建 | `dataVersion` 不同就換（通常是 app 更新了） |
///
/// `dataVersion` 只比一不一樣，不比大小。要比日期的兩列，任一邊沒有日期就無法
/// 確認新舊，一律**不換**，保留現有資料；不看日期的列不受影響。
bool shouldImportCatalog({
  required String source,
  required String dataVersion,
  required String? sourceDate,
  required InstalledCatalog? installed,
}) {
  if (installed == null) return true;
  final fromOta = source == CatalogSource.ota;
  if (!fromOta && installed.formatVersion != catalogFormatVersion) return true;
  if (installed.dataVersion == dataVersion) return false;
  final installedOta = installed.source == CatalogSource.ota;
  if (fromOta == installedOta) return true;

  final mine = sourceDate, theirs = installed.sourceDate;
  if (mine == null || theirs == null) return false;
  final order = mine.compareTo(theirs);
  return fromOta ? order >= 0 : order > 0;
}

/// 資料格式沒錯，但內容不合理，不匯入（[checkCatalogContent]）。
class CatalogRejectedException implements Exception {
  const CatalogRejectedException(this.message);

  final String message;

  @override
  String toString() => 'CatalogRejectedException: $message';
}

/// 匯入前的檢查，不通過丟 [CatalogRejectedException]：
///
/// - 沒有歌曲或沒有譜面：不管來源都拒絕。
/// - OTA 的歌曲數或譜面數比 [installed] 少 10% 以上（剛好 10% 也算）：拒絕。
///   資料庫是空的時不比；內建資料跟著 app 發佈，也不比。
void checkCatalogContent(
  Catalog catalog, {
  required String source,
  required InstalledCatalog? installed,
}) {
  final songs = catalog.songs.length, charts = catalog.charts.length;
  if (songs == 0 || charts == 0) {
    throw CatalogRejectedException('歌曲資料是空的（$songs 首、$charts 個譜面）');
  }
  if (source != CatalogSource.ota || installed == null) return;
  void check(String what, int count, int before) {
    // 用整數比，剛好 10% 時不受浮點誤差影響
    if (count * 10 <= before * 9) {
      throw CatalogRejectedException('$what比現有的少 10% 以上（$before → $count）');
    }
  }

  check('歌曲數', songs, installed.songCount);
  check('譜面數', charts, installed.chartCount);
}

/// 解 [bytes]（UTF-8 的精簡格式 JSON，來源是 [source]）。不用換掉 [installed] 時
/// 回傳 null，要換才完整解析。格式錯誤丟 [FormatException]
/// （含 [UnsupportedCatalogFormatException]）。在呼叫端的 isolate 跑。
Catalog? decodeCatalogIfChanged(
  Uint8List bytes,
  InstalledCatalog? installed,
  String source,
) {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is Map &&
      json['formatVersion'] == catalogFormatVersion &&
      json['dataVersion'] is String &&
      (json['sourceDate'] == null || json['sourceDate'] is String) &&
      !shouldImportCatalog(
        source: source,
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
  String source,
);

/// [decodeCatalogIfChanged] 放在新的 isolate 跑（正式 app 用這個）。
Future<Catalog?> decodeCatalogInBackground(
  Uint8List bytes,
  InstalledCatalog? installed,
  String source,
) => Isolate.run(
  () => decodeCatalogIfChanged(bytes, installed, source),
  debugName: 'catalog decode',
);

/// [decodeCatalogIfChanged] 直接在目前的 isolate 跑（widget 測試的假時間裡
/// 等不到別的 isolate，用這個）。
Future<Catalog?> decodeCatalogInline(
  Uint8List bytes,
  InstalledCatalog? installed,
  String source,
) async => decodeCatalogIfChanged(bytes, installed, source);

enum CatalogImportStatus {
  /// 匯入了新的資料
  imported,

  /// 資料庫裡已經是這份，或依 [shouldImportCatalog] 不該換，沒動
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
  var writing = false;
  try {
    meta = await db.catalogDao.currentMeta();
    final installed = installedCatalogOf(meta);
    final catalog = await decode(await loadBytes(), installed, source);
    if (catalog == null) {
      return CatalogImportResult(
        status: CatalogImportStatus.upToDate,
        dataVersion: meta?.dataVersion,
      );
    }
    checkCatalogContent(catalog, source: source, installed: installed);
    writing = true;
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
    // 寫入時會重新對應成績，資料庫例外可能帶著使用者的曲名，不印內容。寫入前的
    // 錯誤只跟歌曲資料檔有關；FormatException 的 toString 會附上一大段原始內容，
    // 只印 message。
    final detail = writing
        ? 'database write'
        : e is FormatException
        ? e.message
        : '$e';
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
