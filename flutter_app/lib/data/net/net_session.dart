/// 登入 maimai DX NET 後拿到的 cookie（只放在記憶體，T13 給 dio 用）。
///
/// cookie 的值是登入憑證：**不寫進檔案、不印進 log**。所以這裡的 `toString`
/// 都只輸出名稱，避免不小心 `print(session)` 把值洩漏出去。
library;

import 'net_login.dart';
import 'net_regions.dart';

/// 一個 cookie。[toString] 不含值。
class NetCookie {
  const NetCookie({required this.name, required this.value});

  final String name;

  /// 機密，不要印出來。
  final String value;

  @override
  String toString() => 'NetCookie($name)';
}

/// 一次登入的結果。
class NetSession {
  NetSession({
    required this.region,
    required List<NetCookie> cookies,
    required this.loggedInAt,
  }) : cookies = List.unmodifiable(cookies);

  final NetRegion region;

  /// 從 WebView 讀出來的 cookie，順序照讀到的順序。
  final List<NetCookie> cookies;
  final DateTime loggedInAt;

  /// 去重複、排序後的 cookie 名稱（畫面上顯示用）。
  List<String> get cookieNames => sortedCookieNames(cookies.map((c) => c.name));

  @override
  String toString() =>
      'NetSession(${region.name}, ${cookies.length} cookies: '
      '${cookieNames.join(', ')})';
}
