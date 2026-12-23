/// WebView 登入 maimai DX NET 用的純函式：判斷登入完成、產生不含機密的 log。
///
/// 規則（PLAN.md）：cookie 的**值**、網址的 query／fragment（可能含 token）
/// 絕不寫進 log。這裡的函式只會輸出 host、path 和 cookie 名稱。
library;

import 'net_regions.dart';

/// 登入後的頁面都在這個路徑底下（例如 `/maimai-mobile/home/`）。
const String netMobilePathPrefix = '/maimai-mobile/';

/// 未登入或 session 失效時官方會導到這裡，不算登入完成。
const String netErrorPathPrefix = '/maimai-mobile/error';

/// [url] 是否表示已經登入 [region] 的 maimai DX NET：
/// host 是 [NetRegion.host]、路徑在 `/maimai-mobile/` 底下、
/// 而且不是 `/maimai-mobile/error…`。query 和 fragment 不影響判斷。
///
/// 實際的登入網址流程還沒在實機上確認過（T12），規則之後可能要調。
bool isNetLoggedInUrl(Uri url, {NetRegion region = defaultNetRegion}) {
  final scheme = url.scheme.toLowerCase();
  if (scheme != 'https' && scheme != 'http') return false;
  if (url.host.toLowerCase() != region.host) return false;
  final path = url.path;
  return path.startsWith(netMobilePathPrefix) &&
      !path.startsWith(netErrorPathPrefix);
}

/// 網址寫進 log 的樣子：`<scheme>://<host><path>`，
/// 不含 userinfo、port、query、fragment。
String netUrlForLog(Uri url) => '${url.scheme}://${url.host}${url.path}';

/// 每次 WebView 導航完成時印的 log 行。
String netNavLogLine(Uri url) => '[sync] nav: ${netUrlForLog(url)}';

/// 讀 cookie 用的網址：`https://<host>/`。
Uri netCookieUrl({NetRegion region = defaultNetRegion}) =>
    Uri(scheme: 'https', host: region.host, path: '/');

/// cookie 名稱去重複、排序（畫面和 log 都用這份）。
List<String> sortedCookieNames(Iterable<String> names) =>
    names.toSet().toList()..sort();

/// 讀到 cookie 後印的 log 行：只有名稱，沒有值。
String netCookiesLogLine(Iterable<String> names) {
  final sorted = sortedCookieNames(names);
  return '[sync] cookies: ${sorted.isEmpty ? '(none)' : sorted.join(', ')}';
}
