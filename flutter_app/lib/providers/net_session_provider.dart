import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';

/// 某一區的登入狀態：null 表示還沒登入。每區各一個，互不影響。只在記憶體，app
/// 關掉就沒了。
///
/// 跟「正在看哪一區」（`netRegionProvider`）無關：登入、清除都不會換掉正在看的區域。
final netSessionProvider =
    NotifierProvider.family<NetSessionNotifier, NetSession?, NetRegion>(
      NetSessionNotifier.new,
    );

class NetSessionNotifier extends Notifier<NetSession?> {
  NetSessionNotifier(this.region);

  final NetRegion region;

  @override
  NetSession? build() => null;

  /// WebView 登入完成、讀到 cookie 後呼叫。[session] 要是這一區的。
  void loggedIn(NetSession session) {
    assert(session.region == region);
    state = session;
  }

  /// 忘掉這一區的登入（只清記憶體，不動 WebView 自己存的 cookie）。
  void clear() => state = null;
}
