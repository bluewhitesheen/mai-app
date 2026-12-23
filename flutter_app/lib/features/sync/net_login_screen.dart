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
/// 使用者在官方網頁自己登入；導航到 `/maimai-mobile/` 底下（不是 error 頁）
/// 就當作登入完成（[isNetLoggedInUrl]），讀出 cookie 存進
/// [netSessionProvider]，然後關掉這頁回同步頁。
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

  Future<void> _onLoadStop(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    if (url == null) return;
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
        .read(netSessionProvider.notifier)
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
    context.pop();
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

  /// Android 返回鍵：WebView 能上一頁就上一頁，不能就關掉這頁。
  Future<void> _onBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }
    if (mounted) context.pop();
  }

  void _retry() {
    setState(() => _error = null);
    _controller?.reload();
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
            onPressed: () => context.pop(),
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
                  if (mounted && _error != null) setState(() => _error = null);
                },
                onLoadStop: _onLoadStop,
                onReceivedError: _onReceivedError,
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
