import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/ota/cover_store.dart';
import '../data/ota/ota_client.dart';
import '../data/ota/ota_manifest.dart';
import '../data/ota/ota_updater.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'user_data_provider.dart';

/// OTA 版本檔的網址，建置時用
/// `--dart-define=MAI_CATALOG_MANIFEST_URL=https://<專案ID>.web.app/v1/manifest.json`
/// 設定。空字串（預設）表示不用 OTA。
final otaManifestUrlProvider = Provider<String>(
  (ref) => const String.fromEnvironment('MAI_CATALOG_MANIFEST_URL'),
);

/// 下載公開檔案用的 client（跟登入 maimai DX NET 的無關）。
final otaClientProvider = Provider<OtaClient>((ref) {
  final client = OtaClient();
  ref.onDispose(client.close);
  return client;
});

/// 封面的下載與存放。用之前先等 [otaCoversProvider]，封面設定由它套用。
final coverStoreProvider = Provider<CoverStore>(
  (ref) => CoverStore(client: ref.watch(otaClientProvider)),
);

/// 目前的封面設定，已經套用到 [coverStoreProvider]。啟動時讀上次存的，收到新的
/// 版本檔後跟著變。null 是停用、還沒收過版本檔，或沒設定 OTA 網址。
///
/// 不會變成 error。
final otaCoversProvider = AsyncNotifierProvider<OtaCoversNotifier, OtaCovers?>(
  OtaCoversNotifier.new,
  retry: (_, _) => null,
);

class OtaCoversNotifier extends AsyncNotifier<OtaCovers?> {
  @override
  Future<OtaCovers?> build() async {
    if (ref.watch(otaManifestUrlProvider).isEmpty) return null;
    final store = ref.watch(coverStoreProvider);
    try {
      final saved = await ref
          .watch(appDatabaseProvider)
          .userDao
          .savedOtaCovers();
      // 還沒收過不等於停用，不能刪
      if (saved == null) return null;
      store.apply(saved.covers).ignore();
      return saved.covers;
    } catch (e) {
      debugPrint('[ota] cannot read cover settings: ${e.runtimeType}');
      return null;
    }
  }

  /// 收到版本檔的封面設定（已經存進資料庫）
  void received(OtaCovers? covers) {
    ref.read(coverStoreProvider).apply(covers).ignore();
    state = AsyncData(covers);
  }
}

/// 啟動時檢查一次 OTA（[checkOta]）：等內建歌曲資料匯入完才開始，`MaiApp` 一啟動
/// 就 listen，沒有畫面等它。換上新的歌曲資料後，讓歌曲、成績、歌曲資料日期重讀。
///
/// 不會變成 error。沒設定網址時是 null：不連線，也不碰資料庫。
final otaCheckProvider = FutureProvider<OtaCheckResult?>((ref) async {
  final configured = ref.watch(otaManifestUrlProvider);
  if (configured.isEmpty) return null;
  final url = Uri.tryParse(configured);
  if (url == null) {
    debugPrint('[ota] MAI_CATALOG_MANIFEST_URL is not a URL');
    return null;
  }
  // 用 read：這些在 app 執行期間不會換，不需要因此再檢查一次。
  final db = ref.read(appDatabaseProvider);
  final client = ref.read(otaClientProvider);
  // 先套用上次的封面設定，才不會蓋掉等一下收到的
  await ref.read(otaCoversProvider.future);
  await ref.read(catalogImportProvider.future);
  final result = await checkOta(
    db,
    client: client,
    manifestUrl: url,
    onCovers: (covers) {
      if (ref.mounted) ref.read(otaCoversProvider.notifier).received(covers);
    },
  );
  if (ref.mounted && result.status == OtaCheckStatus.imported) {
    ref.invalidate(regionChartsProvider);
    ref.invalidate(catalogMetaProvider);
    ref.invalidate(regionUserDataProvider);
  }
  return result;
}, retry: (_, _) => null);
