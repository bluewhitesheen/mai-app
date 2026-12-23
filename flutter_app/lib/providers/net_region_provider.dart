import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_regions.dart';
import 'net_session_provider.dart';

/// 同步頁選的伺服器（未登入時，登入頁用這個開）。預設 [defaultNetRegion]。
///
/// 目前只放記憶體，app 關掉就回到預設：專案還沒有設定的持久化管道
/// （資料庫在正式程式碼裡還沒開，也沒有 shared_preferences）。之後做設定的
/// 持久化時，把 [NetRegionNotifier.build] 改成讀存下來的值、[NetRegionNotifier.select]
/// 順便寫回去就好，呼叫端不用改。
final netRegionProvider = NotifierProvider<NetRegionNotifier, NetRegion>(
  NetRegionNotifier.new,
);

class NetRegionNotifier extends Notifier<NetRegion> {
  @override
  NetRegion build() => defaultNetRegion;

  void select(NetRegion region) => state = region;
}

/// 現在實際用的伺服器：已登入就是 session 的區域（登入中不能切換），
/// 沒登入就是同步頁選的那個。
final activeNetRegionProvider = Provider<NetRegion>(
  (ref) =>
      ref.watch(netSessionProvider)?.region ?? ref.watch(netRegionProvider),
);
