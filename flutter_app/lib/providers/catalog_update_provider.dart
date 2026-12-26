import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/songs/catalog_update.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_play_stats_provider.dart';

/// 線上更新的做法（widget 測試換成不連網的）。
typedef CatalogUpdater = Future<CatalogUpdateStatus> Function(AppDatabase db);

final catalogUpdaterProvider = Provider<CatalogUpdater>((ref) => updateCatalog);

/// 檢查歌曲資料有沒有新的；載入中是正在檢查，null 是還沒檢查過。
final catalogUpdateProvider =
    NotifierProvider<CatalogUpdateNotifier, AsyncValue<CatalogUpdateStatus?>>(
      CatalogUpdateNotifier.new,
    );

class CatalogUpdateNotifier extends Notifier<AsyncValue<CatalogUpdateStatus?>> {
  Future<CatalogUpdateStatus>? _running;

  @override
  AsyncValue<CatalogUpdateStatus?> build() => const AsyncData(null);

  /// 正在檢查時再呼叫，等的是同一次。
  Future<CatalogUpdateStatus> check() =>
      _running ??= _check().whenComplete(() => _running = null);

  Future<CatalogUpdateStatus> _check() async {
    state = const AsyncLoading();
    final db = ref.read(appDatabaseProvider);
    final update = ref.read(catalogUpdaterProvider);
    // 內建資料先匯入完，才知道要跟哪一份比。
    await ref.read(catalogImportProvider.future);
    final status = await update(db);
    if (!ref.mounted) return status;
    if (status == CatalogUpdateStatus.updated) {
      // 成績、單曲頁都跟著 regionChartsProvider 重讀。
      ref
        ..invalidate(regionChartsProvider)
        ..invalidate(catalogMetaProvider)
        ..invalidate(playStatsPlanProvider);
    }
    state = AsyncData(status);
    return status;
  }
}

/// 開 app 後等一下再檢查，不跟啟動搶。
const Duration catalogUpdateDelay = Duration(seconds: 3);

/// app 一直開著時，回到畫面上隔多久再檢查一次。
const Duration catalogUpdateInterval = Duration(hours: 6);

/// 檢查失敗後，回到畫面上隔多久再試。
const Duration catalogUpdateRetry = Duration(minutes: 10);

/// 開 app 時、和隔一陣子回到 app 時自動檢查。沒變只有一個很小的請求，有變約
/// 0.4 MB，所以不分 Wi-Fi 和行動數據。
final catalogAutoUpdateProvider = Provider<void>((ref) {
  DateTime? next;
  Future<void> check() async {
    final status = await ref.read(catalogUpdateProvider.notifier).check();
    next = DateTime.now().add(
      status == CatalogUpdateStatus.failed
          ? catalogUpdateRetry
          : catalogUpdateInterval,
    );
  }

  final timer = Timer(catalogUpdateDelay, () => unawaited(check()));
  final lifecycle = AppLifecycleListener(
    onShow: () {
      if (next?.isBefore(DateTime.now()) ?? false) unawaited(check());
    },
  );
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
});
