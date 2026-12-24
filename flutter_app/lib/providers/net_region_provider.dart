import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_regions.dart';
import 'database_provider.dart';

/// 正在看哪一區的卡片，所有畫面都跟著它。只由使用者的選擇決定（首頁、同步頁、設定頁
/// 切換，或匯入檔案），登入、清除登入都不會改變它。存在資料庫的 `app_settings`，
/// 重開 app 還在；沒存過是 [defaultNetRegion]。
///
/// 啟動時先是預設值，讀到存下來的值才換過去。要顯示某一區資料的地方用
/// [viewedRegionProvider]，才不會先閃出預設那一區。
final netRegionProvider = NotifierProvider<NetRegionNotifier, NetRegion>(
  NetRegionNotifier.new,
);

class NetRegionNotifier extends Notifier<NetRegion> {
  /// 使用者選過了：之後才讀到的舊設定不能蓋掉它。
  bool _picked = false;

  /// 存下來的值讀完了（讀失敗也算，不會是 error）。
  late Future<void> restored;

  @override
  NetRegion build() {
    // 不用 watch：資料庫整個 app 只有一個，這個 notifier 不需要重建。
    restored = _restore();
    return defaultNetRegion;
  }

  Future<void> _restore() async {
    try {
      final saved = await ref
          .read(appDatabaseProvider)
          .userDao
          .savedNetRegion();
      if (!ref.mounted || _picked || saved == null) return;
      state = saved;
    } catch (e) {
      debugPrint('[settings] read region failed: ${e.runtimeType}');
    }
  }

  /// 馬上換過去，並存起來。存不進去只影響下次開 app，不擋使用者。
  Future<void> select(NetRegion region) async {
    _picked = true;
    state = region;
    try {
      await ref.read(appDatabaseProvider).userDao.saveNetRegion(region);
    } catch (e) {
      debugPrint('[settings] save region failed: ${e.runtimeType}');
    }
  }
}

/// 等 [netRegionProvider] 讀完存下來的伺服器。
final netRegionReadyProvider = FutureProvider<void>(
  (ref) => ref.watch(netRegionProvider.notifier).restored,
);

/// 正在看的區域；上次選的還沒讀完（剛啟動）是 null。
final viewedRegionProvider = Provider<NetRegion?>(
  (ref) => ref.watch(netRegionReadyProvider).isLoading
      ? null
      : ref.watch(netRegionProvider),
);
