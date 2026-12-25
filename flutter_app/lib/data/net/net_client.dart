/// 帶著登入 cookie 抓 maimai DX NET 頁面的 HTTP client（T13，dio）。
///
/// 規則：
/// - cookie 只送給 session 區域的 host（[NetSession.region]），網址只能是
///   `https://<region.host>/maimai-mobile/...`，別的網址直接拒絕。query 只能
///   用白名單裡的參數（[netAllowedQueryParams]）。
/// - **不跟隨轉址**（dio 和底層 `HttpClient` 都關掉）。轉到登入頁、error 頁或
///   別的 host 就當成登入失效（[NetFetchErrorKind.sessionExpired]）。
/// - 一次呼叫只發一個請求，不重試。
/// - log 只印狀態碼、host＋path、內容長度；**不印 HTML、cookie 值、query**。
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import 'net_regions.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 抓頁面時送的 User-Agent：一般的 Android Chrome（精簡版 UA 格式，不帶
/// 裝置型號）。
const String netUserAgent =
    'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

/// 會員頁都在這個路徑底下。
const String netMobilePathPrefix = '/maimai-mobile/';

/// 抓取失敗的種類。
enum NetFetchErrorKind {
  /// 被轉到登入頁、error 頁或別的 host，或回來的是登入頁。
  sessionExpired,

  /// 連不上、逾時。
  network,

  /// TLS 握手失敗（憑證驗不過）。
  certificate,

  /// 伺服器回了不是 200 的狀態碼，或轉到看不懂的頁面。
  http,

  /// 頁面抓到了，但讀不出要的資料。
  parse,

  /// 其他沒料到的錯誤。
  unexpected,
}

/// 抓的是哪一種頁面（錯誤訊息用）。
enum NetPageKind {
  player('玩家資料頁'),
  records('成績清單頁'),
  playlog('最近遊玩紀錄頁'),
  playDetail('遊玩明細頁'),
  musicDetail('單曲頁'),
  collection('收藏品頁');

  const NetPageKind(this.label);
  final String label;
}

/// 抓取失敗。[toString] 和 [message] 都不含 cookie 或 HTML。
class NetFetchException implements Exception {
  const NetFetchException(this.kind, {this.statusCode, this.page});

  final NetFetchErrorKind kind;

  /// [NetFetchErrorKind.http] 時的 HTTP 狀態碼。
  final int? statusCode;

  /// 出錯的頁面種類；null 是不分頁面的錯誤（訊息用通用的寫法）。
  final NetPageKind? page;

  /// 畫面上顯示的訊息。
  String get message => switch (kind) {
    NetFetchErrorKind.sessionExpired => '登入已失效，請按「重新登入」後再試。',
    NetFetchErrorKind.network => '連不上 maimai DX NET，請確認網路連線後再試。',
    NetFetchErrorKind.certificate => '無法驗證 maimai DX NET 的安全憑證，已停止連線。',
    NetFetchErrorKind.http =>
      '官方伺服器回應異常${statusCode == null ? '' : '（HTTP $statusCode）'}，'
          '可能在維護中，請稍後再試。',
    NetFetchErrorKind.parse => '讀不懂${page?.label ?? '官方網頁的內容'}，官方網頁可能改版了。',
    NetFetchErrorKind.unexpected => '抓取失敗，發生未預期的錯誤。',
  };

  @override
  String toString() =>
      'NetFetchException(${kind.name}'
      '${statusCode == null ? '' : ' $statusCode'}'
      '${page == null ? '' : ' ${page!.name}'})';
}

/// 一個抓到的頁面。
class NetPage {
  const NetPage({required this.url, required this.html});

  final Uri url;

  /// 機密（含玩家個資），不要印出來。
  final String html;

  @override
  String toString() => 'NetPage(${url.host}${url.path}, ${html.length} chars)';
}

/// 組 `Cookie` header：`name=value; name2=value2`。名稱空白的略過；同名的只留
/// 第一個（WebView 讀出來的順序）。沒有 cookie 回 null。
String? netCookieHeader(Iterable<NetCookie> cookies) {
  final seen = <String>{};
  final parts = [
    for (final c in cookies)
      if (c.name.isNotEmpty && seen.add(c.name)) '${c.name}=${c.value}',
  ];
  return parts.isEmpty ? null : parts.join('; ');
}

/// 可以帶 query 的頁面，和各自允許的參數名稱、值的格式（白名單，[netPageUrl]
/// 會檢查）。不在這裡的頁面一律不能帶 query。
///
/// - 成績清單（T14）：`record/musicGenre/search/?genre=99&diff=<0～4 或 10>`，
///   genre 99 是全部類別，diff 是難度（BASIC 0～Re:MASTER 4、宴 10）。
/// - 遊玩紀錄明細（T18）：`record/playlogDetail/?idx=<編號>,<unix 秒>`，
///   值從清單頁的表單來。
/// - 單曲頁（T24）：`record/musicDetail/?idx=<base64>`，值從成績清單頁的表單來，
///   實際長度 172。`+`、`/`、`=` 由 [netPageUrl] 編碼。
final Map<String, Map<String, RegExp>> netAllowedQueryParams = {
  '/maimai-mobile/record/musicGenre/search/': {
    'genre': _smallNumberPattern,
    'diff': _smallNumberPattern,
  },
  '/maimai-mobile/record/playlogDetail/': {
    'idx': RegExp(r'^[0-9]{1,12}(,[0-9]{1,12}){0,3}$'),
  },
  '/maimai-mobile/record/musicDetail/': {
    'idx': RegExp(r'^[A-Za-z0-9+/_-]{1,510}={0,2}$'),
  },
};

final RegExp _smallNumberPattern = RegExp(r'^[0-9]{1,3}$');

/// [path]（`/maimai-mobile/...`）在 [region] 的網址。不在
/// [netMobilePathPrefix] 底下、path 裡含 query／fragment 的丟 [ArgumentError]。
///
/// [query] 只能用在 [netAllowedQueryParams] 列出的頁面，參數名稱要在白名單裡、
/// 值要符合格式，不然也丟 [ArgumentError]。
Uri netPageUrl(
  NetRegion region,
  String path, {
  Map<String, String> query = const {},
}) {
  if (!path.startsWith(netMobilePathPrefix) ||
      path.contains('?') ||
      path.contains('#') ||
      path.contains('//')) {
    throw ArgumentError.value(path, 'path', '只能抓 $netMobilePathPrefix 底下');
  }
  if (query.isNotEmpty) {
    final allowed = netAllowedQueryParams[path];
    if (allowed == null) {
      throw ArgumentError.value(path, 'path', '這個頁面不能帶 query');
    }
    for (final MapEntry(:key, :value) in query.entries) {
      if (!(allowed[key]?.hasMatch(value) ?? false)) {
        throw ArgumentError.value(key, 'query', '不在白名單裡的參數或值');
      }
    }
  }
  return Uri(
    scheme: 'https',
    host: region.host,
    path: path,
    queryParameters: query.isEmpty ? null : query,
  );
}

/// 對 [request] 的 3xx 回應，轉址目的地 [location] 是不是「登入失效」：
/// 沒有 Location、轉到別的 host（例如國際版的 `am-all.net` 登入頁）、或同 host
/// 的首頁、登入頁（`/maimai-mobile/`）、登入表單（`submit`）、error 頁。
/// 其他同 host 的轉址回 false（不跟隨，當成 HTTP 錯誤）。
bool isNetSessionLostRedirect(
  Uri request,
  String? location, {
  required NetRegion region,
}) {
  if (location == null || location.trim().isEmpty) return true;
  final Uri target;
  try {
    target = request.resolve(location.trim());
  } on FormatException {
    return true;
  }
  if (target.host.toLowerCase() != region.host) return true;
  final path = target.path.toLowerCase();
  return path.isEmpty ||
      path == '/' ||
      path == '/maimai-mobile' ||
      path == netMobilePathPrefix ||
      path.startsWith('${netMobilePathPrefix}error') ||
      path.startsWith('${netMobilePathPrefix}submit');
}

/// 回 200 但其實是登入頁（日版登入頁的表單送到 `/maimai-mobile/submit/`）。
///
/// 日版實機抓的會員首頁不會誤判（首頁只有送到 `home/webNewsDetail/` 的表單，
/// `test/fixtures/player_jp.html` 有測）。
bool netLooksLikeLoginPage(String html) =>
    RegExp(r'''action=["'][^"']*maimai-mobile/submit''').hasMatch(html);

final RegExp _errorPagePattern = RegExp(
  r'ERROR CODE\s*[:：]\s*\d',
  caseSensitive: false,
);

/// 回 200 但內容是官方的錯誤頁（`ERROR CODE：<數字>`），通常是登入失效。
bool netLooksLikeErrorPage(String html) => _errorPagePattern.hasMatch(html);

/// 一個登入 session 用的 client。用完要 [close]。
class NetClient {
  /// [adapter] 測試時可以換成假的；正式用 [NetClient.forSession]。
  NetClient(this.session, {required HttpClientAdapter adapter})
    : _dio = Dio(
        BaseOptions(
          followRedirects: false,
          maxRedirects: 0,
          // 每個請求開新連線：重用的話，官方剛好在這時關掉閒置的連線，請求就會失敗
          // （HttpException），而我們不重試。
          persistentConnection: false,
          // 狀態碼自己判斷（3xx 要看 Location）。
          validateStatus: (_) => true,
          responseType: ResponseType.bytes,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          headers: {
            HttpHeaders.userAgentHeader: netUserAgent,
            HttpHeaders.acceptHeader:
                'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
          },
        ),
      )..httpClientAdapter = adapter;

  /// 正式用：底層是 [netHttpClient]（日版多信任中繼憑證，見 `net_tls.dart`）。
  factory NetClient.forSession(NetSession session, {List<int>? extraPem}) =>
      NetClient(
        session,
        adapter: IOHttpClientAdapter(
          createHttpClient: () =>
              netHttpClient(session.region, extraPem: extraPem),
        ),
      );

  final NetSession session;
  final Dio _dio;

  NetRegion get region => session.region;

  /// 抓 [path]（`/maimai-mobile/...`）一次。失敗丟 [NetFetchException]。
  /// [query] 的規則見 [netPageUrl]（白名單）。log 只印 host＋path，不印 query。
  Future<NetPage> getPage(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final url = netPageUrl(region, path, query: query);
    // 保險：cookie 只送給 session 區域的 host。
    if (url.host != region.host) {
      throw StateError('cookie 只能送給 ${region.host}');
    }
    final cookie = netCookieHeader(session.cookies);

    final Response<List<int>> response;
    try {
      response = await _dio.getUri<List<int>>(
        url,
        options: Options(headers: {HttpHeaders.cookieHeader: ?cookie}),
      );
    } on DioException catch (e) {
      // HttpException 的 toString 會帶網址（含 idx），只印 message。
      final error = e.error;
      debugPrint(
        '[sync] fetch failed: ${url.host}${url.path} '
        '${e.type.name} ${error.runtimeType}'
        '${error is HttpException ? ' ${error.message}' : ''}',
      );
      throw _fromDio(e);
    }

    final status = response.statusCode ?? 0;
    final bytes = response.data ?? const <int>[];
    debugPrint(
      '[sync] fetch: $status ${url.host}${url.path} ${bytes.length} bytes',
    );

    if (status >= 300 && status < 400) {
      final location = response.headers.value(HttpHeaders.locationHeader);
      debugPrint('[sync] redirect: ${_locationForLog(url, location)}');
      if (isNetSessionLostRedirect(url, location, region: region)) {
        throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      }
      throw NetFetchException(NetFetchErrorKind.http, statusCode: status);
    }
    if (status != 200) {
      throw NetFetchException(NetFetchErrorKind.http, statusCode: status);
    }

    final html = utf8.decode(bytes, allowMalformed: true);
    if (netLooksLikeLoginPage(html)) {
      debugPrint('[sync] fetch: got login page');
      throw const NetFetchException(NetFetchErrorKind.sessionExpired);
    }
    final renewed = session.renewCookies(
      response.headers[HttpHeaders.setCookieHeader] ?? const [],
    );
    if (renewed.isNotEmpty) {
      debugPrint('[sync] cookies renewed: ${renewed.join(', ')}');
    }
    return NetPage(url: url, html: html);
  }

  void close() => _dio.close(force: true);
}

/// 轉址目的地寫進 log 的樣子：host＋path，不含 query。
String _locationForLog(Uri request, String? location) {
  if (location == null) return '(none)';
  try {
    final t = request.resolve(location.trim());
    return '${t.host}${t.path}';
  } on FormatException {
    return '(unparsable)';
  }
}

NetFetchException _fromDio(DioException e) {
  final error = e.error;
  if (e.type == DioExceptionType.badCertificate ||
      error is HandshakeException ||
      error is TlsException) {
    return const NetFetchException(NetFetchErrorKind.certificate);
  }
  return switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError => const NetFetchException(
      NetFetchErrorKind.network,
    ),
    _ when error is SocketException || error is HttpException =>
      const NetFetchException(NetFetchErrorKind.network),
    _ => const NetFetchException(NetFetchErrorKind.unexpected),
  };
}
