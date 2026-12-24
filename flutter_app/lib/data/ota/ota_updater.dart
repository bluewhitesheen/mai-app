/// 檢查一次 OTA：抓版本檔，套用封面設定，需要的話換歌曲資料（T17a）。
///
/// 順序：
/// 1. 距離上次檢查不到 [otaCheckInterval] 就不連線。檢查時間在連線**之前**就記下，
///    所以失敗、或中途 app 被關掉也算檢查過，隔天再試。
/// 2. 抓版本檔，先存下 `covers`。停用封面或換封面網址時 `dataVersion` 不會變，
///    先比資料版本就會漏掉。
/// 3. 用 [shouldImportCatalog] 決定要不要換歌曲資料，要換才下載、驗證、匯入。
///
/// 匯入是一個資料庫交易，同步寫成績也是一個交易；兩邊同時發生時會排隊，後寫的
/// 看得到先寫的結果（換歌曲資料時會重新對應成績）。
library;

import 'package:flutter/foundation.dart';

import '../db/app_database.dart';
import '../songs/bundled_catalog.dart';
import '../songs/catalog_import.dart';
import 'ota_client.dart';
import 'ota_downloader.dart';
import 'ota_manifest.dart';

/// 兩次檢查至少隔多久
const otaCheckInterval = Duration(hours: 24);

enum OtaCheckStatus {
  /// 24 小時內檢查過，沒有連線
  notDue,

  /// 換上了新的歌曲資料
  imported,

  /// 版本檔看過了，歌曲資料不用換
  upToDate,

  /// 失敗；歌曲資料維持原狀（封面設定可能已經更新）
  failed,
}

class OtaCheckResult {
  const OtaCheckResult(this.status, {this.error});

  final OtaCheckStatus status;

  /// 失敗的原因（只給 log 和測試看）
  final Object? error;
}

/// 檢查一次，見檔案開頭。不丟例外。[onCovers] 在存好封面設定後立刻呼叫，不等歌曲
/// 資料下載。
///
/// 呼叫前內建歌曲資料要已經匯入過（不管成不成功），才知道要跟哪一版比。
Future<OtaCheckResult> checkOta(
  AppDatabase db, {
  required OtaClient client,
  required Uri manifestUrl,
  void Function(OtaCovers? covers)? onCovers,
  DateTime Function() now = DateTime.now,
}) async {
  try {
    if (!await db.userDao.claimOtaCheck(interval: otaCheckInterval, now: now)) {
      debugPrint('[ota] checked less than 24h ago, skipped');
      return const OtaCheckResult(OtaCheckStatus.notDue);
    }
    final downloader = OtaDownloader(client);
    final manifest = await downloader.fetchManifest(manifestUrl);
    await db.userDao.saveOtaCovers(manifest.covers);
    onCovers?.call(manifest.covers);

    final entry = manifest.catalog;
    final installed = installedCatalogOf(await db.catalogDao.currentMeta());
    if (!shouldImportCatalog(
      source: CatalogSource.ota,
      dataVersion: entry.dataVersion,
      sourceDate: entry.sourceDate,
      installed: installed,
    )) {
      debugPrint(
        '[ota] keeping ${installed?.source} ${installed?.dataVersion} '
        '(published: ${entry.dataVersion})',
      );
      return const OtaCheckResult(OtaCheckStatus.upToDate);
    }

    // 結果由 importCatalogIfChanged 記 log
    final result = await importCatalogIfChanged(
      db,
      source: CatalogSource.ota,
      loadBytes: () => downloader.fetchCatalogBytes(entry),
      decode: verifyingCatalogDecoder(entry),
      now: now(),
    );
    return switch (result.status) {
      CatalogImportStatus.imported => const OtaCheckResult(
        OtaCheckStatus.imported,
      ),
      CatalogImportStatus.upToDate => const OtaCheckResult(
        OtaCheckStatus.upToDate,
      ),
      CatalogImportStatus.failed => OtaCheckResult(
        OtaCheckStatus.failed,
        error: result.error,
      ),
    };
  } catch (e) {
    // OtaException 只跟公開檔案有關；其他的（資料庫錯誤）只印型別
    debugPrint('[ota] check failed: ${e is OtaException ? e : e.runtimeType}');
    return OtaCheckResult(OtaCheckStatus.failed, error: e);
  }
}
