import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_login.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/net_session.dart';
import '../../providers/net_session_provider.dart';

/// 登入 maimai DX NET 的 WebView（`/sync/login`）。
///
/// 使用者在官方網頁自己登入；導航到會員首頁 `/maimai-mobile/home/`
/// 就當作登入完成（[isNetLoggedInUrl]），讀出 cookie 存進
/// [region] 的 [netSessionProvider]，然後關掉這頁並回傳 true；取消回傳 null。
/// 同步頁收到 true 就自動開始同步。
///
/// log 只印 host＋path 和 cookie 名稱，不印 query 和 cookie 值。
class NetLoginScreen extends ConsumerStatefulWidget {
  const NetLoginScreen({super.key, this.region = defaultNetRegion});

  final NetRegion region;

  @override
  ConsumerState<NetLoginScreen> createState() => _NetLoginScreenState();
}

class _NetLoginScreenState extends ConsumerState<NetLoginScreen> {
  InAppWebViewController? _controller;

  /// 0～100，100 表示這一頁載完。
  int _progress = 0;

  /// 偵測到登入完成、正在讀 cookie（避免重複處理）。
  bool _finishing = false;

  /// 主頁面載入失敗時的訊息，null 表示沒有錯誤。
  String? _error;

  /// [_error] 是憑證錯誤（[_onServerTrustAuthRequest] 取消了連線）。
  ///
  /// 被取消的頁面沒有 commit，WebView 的 `reload()` 什麼都不做（實機
  /// WebView 159 實測：沒有任何 callback，只剩白畫面），所以 [_retry]
  /// 要改用 `loadUrl` 重新載入。
  bool _sslFailed = false;

  /// 最後一次 [_onLoadStop] 的網址。憑證錯誤時 `onLoadStop` 帶的是被取消的
  /// 網址，`getUrl()` 卻是 null（實機實測），所以 [_retry] 先用這個。
  WebUri? _lastStopUrl;

  /// 該關了，但上面蓋著別的頁，等回到最上面再關（見 [_close]）。
  bool _closing = false;

  /// 登入完成了，關掉時回傳 true。
  bool _loggedIn = false;

  /// 關掉這一頁。`context.pop()` 關的是最上面那一頁，而登入完成時上面可能蓋著
  /// 匯入頁（收到分享時 `MaiApp` 推上來的），所以不在最上面就先記著，等
  /// [didChangeDependencies] 看到這一頁回到最上面再關。
  void _close() {
    _closing = !(ModalRoute.isCurrentOf(context) ?? true);
    if (!_closing) context.pop(_loggedIn ? true : null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (!_closing || !current) return;
    // 正在 build，不能馬上換頁。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _closing) _close();
    });
  }

  Future<void> _onLoadStop(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    if (url == null) return;
    _lastStopUrl = url;
    debugPrint(netNavLogLine(url));
    if (_finishing || !isNetLoggedInUrl(url, region: widget.region)) return;
    setState(() => _finishing = true);

    List<Cookie> cookies;
    try {
      cookies = await CookieManager.instance().getCookies(
        url: WebUri.uri(netCookieUrl(region: widget.region)),
        webViewController: controller,
      );
    } catch (e) {
      // 例外訊息理論上不含 cookie 值，但保險起見只印型別。
      debugPrint('[sync] getCookies failed: ${e.runtimeType}');
      cookies = const [];
    }
    final names = [for (final c in cookies) c.name];
    debugPrint(netCookiesLogLine(names));
    if (!mounted) return;

    if (cookies.isEmpty) {
      // 進到會員頁卻讀不到 cookie：留在 WebView，下次導航再試。
      setState(() => _finishing = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('讀不到登入資訊，請重新登入。')));
      return;
    }

    ref
        .read(netSessionProvider(widget.region).notifier)
        .loggedIn(
          NetSession(
            region: widget.region,
            cookies: [
              for (final c in cookies)
                NetCookie(name: c.name, value: c.value?.toString() ?? ''),
            ],
            loggedInAt: DateTime.now(),
          ),
        );
    _loggedIn = true;
    _close();
  }

  void _onReceivedError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    // 圖片、廣告之類的子資源失敗不管，只處理整頁載不出來。
    if (request.isForMainFrame == false) return;
    debugPrint(
      '[sync] error: ${netUrlForLog(request.url)} ${error.type.name()}',
    );
    if (!mounted) return;
    setState(() => _error = '網頁載入失敗，請確認網路連線後重試。');
  }

  /// 伺服器憑證檢查。**絕不放行**：有錯就 CANCEL，沒錯就回 null 交給系統。
  ///
  /// - Android：只在 `onReceivedSslError`（驗證失敗）時呼叫；不接的話
  ///   WebView 只留一片白，也不會進 [_onReceivedError]。
  /// - iOS：**每一個** HTTPS 連線的 server trust challenge 都會呼叫，正常
  ///   憑證也會（`sslError` 是 null 或 code 是 `UNSPECIFIED`）。這時一定要回
  ///   null（plugin 走 `performDefaultHandling`，由系統照常驗證）；回 CANCEL
  ///   的話所有 HTTPS 都會失敗。
  ///
  /// 例：`maimaidx.jp` 的伺服器沒送中繼憑證，模擬器（WebView 113）和實機
  /// （WebView 159）都驗不過（T12b，`net_error -202`）。要不要蓋錯誤畫面見
  /// [netSslFailure]。
  ///
  /// Android 實測順序：這個 callback → `onLoadStop`（帶被取消的網址），
  /// 中間和之後都沒有 `onLoadStart`，所以 `onLoadStart` 清錯誤不會把它蓋掉。
  ServerTrustAuthResponse? _onServerTrustAuthRequest(
    InAppWebViewController controller,
    ServerTrustChallenge challenge,
  ) {
    final space = challenge.protectionSpace;
    final failure = netSslFailure(
      host: space.host,
      hasSslError: space.sslError != null,
      codeName: space.sslError?.code?.name(),
      region: widget.region,
    );
    if (failure == null) return null;
    debugPrint(failure.logLine);
    if (mounted && failure.message != null) {
      setState(() {
        _error = failure.message;
        _sslFailed = true;
      });
    }
    return ServerTrustAuthResponse(
      action: ServerTrustAuthResponseAction.CANCEL,
    );
  }

  /// Android 返回鍵：WebView 能上一頁就上一頁，不能就關掉這頁。
  Future<void> _onBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    if (mounted) _close();
  }

  /// 錯誤畫面的「重試」和右上的重新整理。
  Future<void> _retry() async {
    final sslFailed = _sslFailed;
    setState(() {
      _error = null;
      _sslFailed = false;
    });
    final controller = _controller;
    if (controller == null) return;
    if (!sslFailed) {
      await controller.reload();
      return;
    }
    // 憑證錯誤：重新載入原本要開的網址（不是放行，照樣會再驗一次憑證）。
    final url =
        _lastStopUrl ?? await controller.getUrl() ?? WebUri(widget.region.home);
    await controller.loadUrl(urlRequest: URLRequest(url: url));
  }

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          // 取消：不管 WebView 的上一頁，直接關掉。
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: '取消',
            onPressed: _close,
          ),
          // 標題放不下伺服器名稱，同步頁已經寫了是哪一版。
          title: const Text('登入 maimai DX NET'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: '重新整理',
              onPressed: _finishing ? null : _retry,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress < 100 || _finishing
                ? LinearProgressIndicator(
                    minHeight: 2,
                    value: _finishing ? null : _progress / 100,
                    color: colors.accent,
                    backgroundColor: Colors.transparent,
                  )
                : const SizedBox(height: 2),
          ),
        ),
        // edge-to-edge 下 body 會延伸到導覽列後面，WebView 底部要讓開。
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(widget.region.home)),
                onWebViewCreated: (controller) => _controller = controller,
                onProgressChanged: (controller, progress) {
                  if (mounted) setState(() => _progress = progress);
                },
                onLoadStart: (controller, url) {
                  if (mounted && _error != null) {
                    setState(() {
                      _error = null;
                      _sslFailed = false;
                    });
                  }
                },
                onLoadStop: _onLoadStop,
                onReceivedError: _onReceivedError,
                onReceivedServerTrustAuthRequest: _onServerTrustAuthRequest,
              ),
              if (_error case final error?)
                _ErrorView(message: error, onRetry: _retry),
              if (_finishing) const _FinishingView(),
            ],
          ),
        ),
      ),
    );
  }
}

/// 整頁載入失敗時蓋在 WebView 上面。
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return ColoredBox(
      color: colors.bg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.md,
            children: [
              Icon(Icons.cloud_off, size: 40, color: colors.textMuted),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: colors.text),
              ),
              FilledButton(onPressed: onRetry, child: const Text('重試')),
            ],
          ),
        ),
      ),
    );
  }
}

/// 偵測到登入完成、讀 cookie 的那一下蓋在 WebView 上面。
class _FinishingView extends StatelessWidget {
  const _FinishingView();

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return ColoredBox(
      color: colors.bg.withValues(alpha: 0.85),
      child: Center(
        child: Text(
          '登入完成，讀取中…',
          style: AppText.body.copyWith(color: colors.text),
        ),
      ),
    );
  }
}
