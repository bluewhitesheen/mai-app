/// 下載公開檔案（版本檔、歌曲資料、封面）的 HTTP client（T17a）。
///
/// 跟 `lib/data/net/` 的 `NetClient` 完全無關：那個帶著 maimai DX NET 的登入
/// cookie，不能拿來連別的地方。這裡直接用 `dart:io` 的 [HttpClient]，不存也不送
/// 任何 cookie。
///
/// 規則：
/// - 只連 https。自己跟隨轉址（最多 [OtaClient.maxRedirects] 次），**每一跳**都先
///   檢查網址才連過去。
/// - 邊下載邊算大小（解壓後），超過上限立刻中斷，不會先整份收完。
/// - 逾時就中斷；不自動重試。
/// - 失敗一律丟 [OtaException]。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// OTA 失敗的種類。
enum OtaErrorKind {
  /// 版本檔或歌曲資料的格式版本，這個 app 不支援
  unsupportedVersion,

  /// 伺服器回了不是 200 的狀態碼（[OtaException.statusCode]）
  http,

  /// 連不上、斷線、逾時、TLS 握手失敗、傳輸內容損壞
  network,

  /// 網址不能用：不是 https、主機或埠號不合法、轉址太多次，或轉址沒給可用的目標
  badUrl,

  /// 超過大小上限
  tooLarge,

  /// sha256 不符
  hashMismatch,

  /// 內容讀不懂，或和版本檔寫的不一致
  invalidContent,
}

/// 可以從別的 isolate 丟回來（欄位都是簡單的值）。
class OtaException implements Exception {
  const OtaException(this.kind, this.message, {this.statusCode});

  final OtaErrorKind kind;

  /// 給 log 看的說明，只跟公開檔案有關，沒有個資
  final String message;

  /// [OtaErrorKind.http] 時的狀態碼
  final int? statusCode;

  @override
  String toString() => 'OtaException(${kind.name}): $message';
}

/// 這個網址可不可以用。正式 app 一律用 [isHttpsUrl]。
typedef OtaUrlPolicy = bool Function(Uri url);

/// 只收 https，而且不能帶帳號密碼。
bool isHttpsUrl(Uri url) =>
    url.isScheme('https') && url.host.isNotEmpty && url.userInfo.isEmpty;

/// 除了 https，也收連到本機的 http（測試用的 `HttpServer`）。
@visibleForTesting
bool isHttpsOrLoopbackUrl(Uri url) =>
    isHttpsUrl(url) ||
    (url.isScheme('http') &&
        url.userInfo.isEmpty &&
        const {'127.0.0.1', 'localhost', '::1'}.contains(url.host));

class OtaClient {
  OtaClient({
    this.allowUrl = isHttpsUrl,
    this.maxRedirects = 5,
    this.totalTimeout = const Duration(seconds: 60),
    this.idleTimeout = const Duration(seconds: 15),
  }) : _http = HttpClient()
         ..connectionTimeout = idleTimeout
         ..userAgent = 'mai-app';

  final OtaUrlPolicy allowUrl;
  final int maxRedirects;

  /// 一次 [getBytes]（含轉址）最多花多久
  final Duration totalTimeout;

  /// 連線，或下載中等下一段資料，最多等多久
  final Duration idleTimeout;

  final HttpClient _http;

  /// 下載 [url] 的內容（已解壓）。解壓後超過 [maxBytes] 就中斷，丟
  /// [OtaErrorKind.tooLarge]。
  Future<Uint8List> getBytes(Uri url, {required int maxBytes}) async {
    final watch = Stopwatch()..start();
    Duration left() {
      final rest = totalTimeout - watch.elapsed;
      return rest.isNegative ? Duration.zero : rest;
    }

    try {
      var current = url;
      for (var redirects = 0; ; redirects++) {
        if (!allowUrl(current)) {
          throw OtaException(
            OtaErrorKind.badUrl,
            '${redirects == 0 ? '' : '轉址後的'}網址不是 https：${_show(current)}',
          );
        }
        final response = await _send(current, left);
        final status = response.statusCode;
        if (_redirectCodes.contains(status)) {
          _discard(response);
          if (redirects >= maxRedirects) {
            throw OtaException(OtaErrorKind.badUrl, '轉址超過 $maxRedirects 次');
          }
          final location = response.headers.value(HttpHeaders.locationHeader);
          final target = location == null ? null : Uri.tryParse(location);
          if (target == null) {
            throw OtaException(
              OtaErrorKind.badUrl,
              'HTTP $status 沒有可用的轉址目標：${_show(current)}',
            );
          }
          current = current.resolveUri(target);
          continue;
        }
        if (status != HttpStatus.ok) {
          _discard(response);
          throw OtaException(
            OtaErrorKind.http,
            'HTTP $status：${_show(current)}',
            statusCode: status,
          );
        }
        return await _readBody(response, maxBytes, left);
      }
    } on TimeoutException {
      throw OtaException(OtaErrorKind.network, '逾時：${_show(url)}');
    } on IOException catch (e) {
      // SocketException、TlsException、HttpException（傳到一半斷線）都在這裡
      throw OtaException(
        OtaErrorKind.network,
        '連線失敗（${e.runtimeType}）：${_show(url)}',
      );
    } on FormatException {
      // gzip 解不開
      throw OtaException(OtaErrorKind.network, '傳輸內容損壞：${_show(url)}');
    } on StateError {
      // 已經 close()
      throw OtaException(OtaErrorKind.network, 'client 已關閉：${_show(url)}');
    }
  }

  Future<HttpClientResponse> _send(Uri url, Duration Function() left) async {
    final HttpClientRequest request;
    try {
      final opening = _http.getUrl(url);
      request = await opening.timeout(
        left(),
        onTimeout: () {
          // 之後才連上的話就關掉，不要留著
          opening.then((r) => r.abort()).ignore();
          throw TimeoutException('open');
        },
      );
    } on ArgumentError {
      // 埠號超出範圍
      throw OtaException(OtaErrorKind.badUrl, '網址不能用：${_show(url)}');
    } on FormatException {
      // 主機名稱有不能用的字元
      throw OtaException(OtaErrorKind.badUrl, '網址不能用：${_show(url)}');
    }
    request.followRedirects = false;
    return request.close().timeout(
      left(),
      onTimeout: () {
        request.abort();
        throw TimeoutException('response');
      },
    );
  }

  Future<Uint8List> _readBody(
    HttpClientResponse response,
    int maxBytes,
    Duration Function() left,
  ) async {
    OtaException tooLarge() =>
        OtaException(OtaErrorKind.tooLarge, '內容超過 $maxBytes bytes，已中斷下載');

    // 有壓縮時 Content-Length 是壓縮後的大小，不能拿來比
    if (response.compressionState ==
            HttpClientResponseCompressionState.notCompressed &&
        response.contentLength > maxBytes) {
      _discard(response);
      throw tooLarge();
    }
    final body = BytesBuilder(copy: false);
    // 在迴圈裡丟例外會取消訂閱，連線跟著關掉
    await for (final chunk in response.timeout(idleTimeout)) {
      if (body.length + chunk.length > maxBytes) throw tooLarge();
      if (left() == Duration.zero) throw TimeoutException('body');
      body.add(chunk);
    }
    return body.takeBytes();
  }

  void close() => _http.close(force: true);
}

const _redirectCodes = {301, 302, 303, 307, 308};

/// 不讀內容，直接放掉這個回應
void _discard(HttpClientResponse response) =>
    response.listen((_) {}, onError: (_) {}).cancel().ignore();

/// log 用：不含 query
String _show(Uri url) => '${url.scheme}://${url.host}${url.path}';
