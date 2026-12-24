// 登入頁用的假 WebView：畫面是空的，頁面載完由測試決定，cookie 是編的。
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

class FakeWebViewPlatform extends InAppWebViewPlatform {
  /// 換成假的平台。`InAppWebViewPlatform.instance` 不能設回 null，同一個測試檔後面的
  /// 測試也會用到它。
  static FakeWebViewPlatform install() {
    final platform = FakeWebViewPlatform();
    InAppWebViewPlatform.instance = platform;
    return platform;
  }

  late PlatformInAppWebViewWidgetCreationParams _params;

  /// 最後建立的 WebView 載完 [url]。
  void loadStop(String url) => _params.onLoadStop!(
    _params.controllerFromPlatform!(_FakeController()),
    WebUri(url),
  );

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    _params = params;
    return _FakeWidget(params);
  }

  @override
  PlatformCookieManager createPlatformCookieManager(
    PlatformCookieManagerCreationParams params,
  ) => _FakeCookies(params);
}

class _FakeWidget extends PlatformInAppWebViewWidget {
  _FakeWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      throw UnimplementedError();

  @override
  void dispose() {}
}

class _FakeController extends PlatformInAppWebViewController {
  _FakeController()
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: 1),
      );
}

class _FakeCookies extends PlatformCookieManager {
  _FakeCookies(super.params) : super.implementation();

  @override
  Future<List<Cookie>> getCookies({
    required WebUri url,
    PlatformInAppWebViewController? iosBelow11WebViewController,
    PlatformInAppWebViewController? webViewController,
  }) async => [Cookie(name: 'n', value: 'v')];
}
