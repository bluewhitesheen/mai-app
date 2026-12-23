/// WebView 登入 maimai DX NET 用的純函式：判斷登入完成、產生不含機密的 log。
///
/// 規則（PLAN.md）：cookie 的**值**、網址的 query／fragment（可能含 token）
/// 絕不寫進 log。這裡的函式只會輸出 host、path 和 cookie 名稱。
library;

import 'net_regions.dart';

/// 登入完成後的會員首頁路徑，兩區相同。使用者提供的實際登入後網址
/// （2026-12-23）：
/// - 日版：`https://maimaidx.jp/maimai-mobile/home/`
/// - 國際版：`https://maimaidx-eng.com/maimai-mobile/home/`
///
/// 不能只看 `/maimai-mobile/` 前綴：日版 `https://maimaidx.jp/` 會 302 到
/// `/maimai-mobile/`，那頁就是登入頁（表單送到 `/maimai-mobile/submit/`）。
const String netHomePath = '/maimai-mobile/home';

/// [url] 是否表示已經登入 [region] 的 maimai DX NET：scheme 是 https、
/// host 是 [NetRegion.host]（大小寫不分），而且路徑是 [netHomePath]
/// （`/maimai-mobile/home` 或 `/maimai-mobile/home/`）本身或它底下的頁面。
/// `/maimai-mobile/homework/` 之類只是開頭相同的路徑不算。
/// query 和 fragment 不影響判斷。兩區用同一套規則。
bool isNetLoggedInUrl(Uri url, {NetRegion region = defaultNetRegion}) {
  if (url.scheme.toLowerCase() != 'https') return false;
  if (url.host.toLowerCase() != region.host) return false;
  final path = url.path;
  return path == netHomePath || path.startsWith('$netHomePath/');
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

/// iOS 的「憑證沒問題」：`SecTrustEvaluate` 對系統信任的正常憑證回
/// `.unspecified`（不是 `.proceed`），flutter_inappwebview 照樣包成一個
/// `SslError`，code 是 `SslErrorType.UNSPECIFIED`。Android 沒有這個值。
const String netSslOkCodeName = 'UNSPECIFIED';

/// WebView 的伺服器憑證檢查（`onReceivedServerTrustAuthRequest`）真的失敗時
/// 要做的事；沒失敗時 [netSslFailure] 回 null。
class NetSslFailure {
  const NetSslFailure({required this.host, required this.code, this.message});

  final String host;

  /// `SslErrorType` 的名稱（例如 `UNTRUSTED`），認不得時是 `unknown`。
  final String code;

  /// 要蓋在 WebView 上的錯誤訊息；null 表示只記 log、不蓋錯誤畫面。
  final String? message;

  /// 寫進 log 的一行（只有 host 和錯誤代碼）。
  String get logLine => '[sync] ssl error: $host $code';
}

/// 判斷一次伺服器憑證檢查是不是失敗，以及要不要蓋錯誤畫面。
///
/// - [hasSslError]：challenge 帶的 `protectionSpace.sslError` 不是 null。
/// - [codeName]：`sslError.code?.name()`。
///
/// 沒有 `sslError`，或 code 是 [netSslOkCodeName]（iOS 的正常憑證）就不算
/// 失敗，回 null。iOS 每個 HTTPS 連線都會問這個 callback，不只出錯時。
///
/// 這個 callback 分不出是不是主頁面，所以只有 [region] 本身的 host 失敗才給
/// [NetSslFailure.message]（蓋錯誤畫面），其他 host（圖片、追蹤碼之類）只記 log。
NetSslFailure? netSslFailure({
  required String host,
  required bool hasSslError,
  String? codeName,
  NetRegion region = defaultNetRegion,
}) {
  if (!hasSslError || codeName == netSslOkCodeName) return null;
  final isNetHost = host.toLowerCase() == region.host;
  return NetSslFailure(
    host: host,
    code: codeName ?? 'unknown',
    message: isNetHost ? '無法驗證 $host 的安全憑證，已停止連線。' : null,
  );
}
