/// 登入 maimai DX NET 後拿到的 cookie（只放在記憶體，T13 給 dio 用）。
///
/// cookie 的值是登入憑證：**不寫進檔案、不印進 log**。所以這裡的 `toString`
/// 都只輸出名稱，避免不小心 `print(session)` 把值洩漏出去。
library;

import 'dart:io' show HttpDate;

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
///
/// 官方登入後約每 5 分鐘換一次 `userId`（回應的 `Set-Cookie`），舊的馬上失效，所以
/// [cookies] 會跟著換（[renewCookies]）。物件本身不換：provider 用 identity 判斷是不是
/// 同一次登入。
class NetSession {
  NetSession({
    required this.region,
    required List<NetCookie> cookies,
    required this.loggedInAt,
  }) : _cookies = List.unmodifiable(cookies);

  final NetRegion region;

  /// 從 WebView 讀出來的 cookie，順序照讀到的順序；值是目前有效的。
  List<NetCookie> get cookies => _cookies;
  List<NetCookie> _cookies;
  final DateTime loggedInAt;

  /// 套用回應的 `Set-Cookie`（[headers] 一個元素一個），回傳值有換的 cookie 名稱。只換
  /// 登入時就有的，不加新的；要求刪除的不理會，之後的請求自然會被當成登入失效。
  List<String> renewCookies(Iterable<String> headers, {DateTime? now}) {
    final renewed = <String>[];
    for (final header in headers) {
      final cookie = _parseSetCookie(header, now ?? DateTime.now());
      if (cookie == null ||
          !_cookies.any(
            (c) => c.name == cookie.name && c.value != cookie.value,
          )) {
        continue;
      }
      _cookies = List.unmodifiable([
        for (final c in _cookies) c.name == cookie.name ? cookie : c,
      ]);
      renewed.add(cookie.name);
    }
    return renewed;
  }

  /// 去重複、排序後的 cookie 名稱（畫面上顯示用）。
  List<String> get cookieNames => sortedCookieNames(cookies.map((c) => c.name));

  @override
  String toString() =>
      'NetSession(${region.name}, ${cookies.length} cookies: '
      '${cookieNames.join(', ')})';
}

/// 讀一個 `Set-Cookie`。讀不懂、空值或已過期（刪除）回 null。不用
/// `Cookie.fromSetCookieValue`：它遇到不合規格的值會丟例外，訊息還會帶原值。
NetCookie? _parseSetCookie(String header, DateTime now) {
  final [pair, ...attributes] = header.split(';');
  final eq = pair.indexOf('=');
  if (eq <= 0) return null;
  final name = pair.substring(0, eq).trim();
  final value = pair.substring(eq + 1).trim();
  if (name.isEmpty || value.isEmpty) return null;
  int? maxAge;
  DateTime? expires;
  for (final a in attributes) {
    final i = a.indexOf('=');
    if (i < 0) continue;
    final v = a.substring(i + 1).trim();
    switch (a.substring(0, i).trim().toLowerCase()) {
      case 'max-age':
        maxAge = int.tryParse(v);
      case 'expires':
        try {
          expires = HttpDate.parse(v);
        } on Exception {
          // 格式不標準就當沒寫。
        }
    }
  }
  final expired = maxAge != null
      ? maxAge <= 0
      : expires != null && !expires.isAfter(now);
  return expired ? null : NetCookie(name: name, value: value);
}
