import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_session.dart';

/// 目前的登入狀態：null 表示還沒登入。只在記憶體，app 關掉就沒了。
final netSessionProvider = NotifierProvider<NetSessionNotifier, NetSession?>(
  NetSessionNotifier.new,
);

class NetSessionNotifier extends Notifier<NetSession?> {
  @override
  NetSession? build() => null;

  /// WebView 登入完成、讀到 cookie 後呼叫。
  void loggedIn(NetSession session) => state = session;

  /// 忘掉這次登入（只清記憶體，不動 WebView 自己存的 cookie）。
  void clear() => state = null;
}
