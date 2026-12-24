import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/db/domain_mapping.dart';
import '../data/net/net_regions.dart';
import '../data/songs/catalog_import.dart';
import '../domain/rating.dart';
import 'database_provider.dart';

/// 啟動時匯入歌曲資料的做法（widget 測試換成讀 fixture、不開 isolate 的版本）。
typedef CatalogImporter = Future<CatalogImportResult> Function(AppDatabase db);

final catalogImporterProvider = Provider<CatalogImporter>(
  (ref) => importBundledCatalog,
);

/// 啟動時匯入內建歌曲資料（見 `catalog_import.dart`）。整個 app 只跑一次；
/// `MaiApp` 一啟動就開始 listen，畫面不用等它（要歌曲資料的 provider 才等）。
///
/// 不會變成 error：失敗時是 [CatalogImportStatus.failed]，資料庫維持原狀。
final catalogImportProvider = FutureProvider<CatalogImportResult>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ref.watch(catalogImporterProvider)(db);
}, retry: _noRetry);

/// 某一區的全部譜面：該地區可玩、還在目錄裡的，等級、定數、新曲旗標都依地區。
/// 等啟動匯入做完才讀；資料庫沒有歌曲資料時是空的。
final regionChartsProvider = FutureProvider.family<List<Chart>, NetRegion>((
  ref,
  region,
) async {
  final db = ref.watch(appDatabaseProvider);
  await ref.watch(catalogImportProvider.future);
  final rows = await db.catalogDao.chartsForRegion(region);
  final names = {
    for (final v in await db.catalogDao.allVersions()) v.id: v.name,
  };
  return List.unmodifiable([
    for (final r in rows) ?chartOfRegion(r, versionNames: names),
  ]);
}, retry: _noRetry);

/// 目前歌曲資料的版本、日期（設定頁顯示）。等啟動匯入做完才讀；資料庫沒有
/// 歌曲資料時是 null。
final catalogMetaProvider = FutureProvider<DbCatalogMeta?>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  await ref.watch(catalogImportProvider.future);
  return db.catalogDao.currentMeta();
}, retry: _noRetry);

/// 資料庫錯誤不是暫時性的，不用 Riverpod 預設的自動重試。
Duration? _noRetry(int retryCount, Object error) => null;
