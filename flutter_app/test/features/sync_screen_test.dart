import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

/// 測試用路由：`/sync` 是真的 [SyncScreen]；`/sync/login` 換成假的頁面
/// （真的 WebView 在 widget 測試裡跑不起來），用跟 app 一樣的
/// [AppRoutes.regionOf] 讀出區域、顯示成 `login:<name>`。
GoRouter _router() => GoRouter(
  initialLocation: AppRoutes.sync,
  routes: [
    GoRoute(
      path: AppRoutes.sync,
      builder: (context, state) => const SyncScreen(),
      routes: [
        GoRoute(
          path: 'login',
          builder: (context, state) => Scaffold(
            body: Text('login:${AppRoutes.regionOf(state.uri).name}'),
          ),
        ),
      ],
    ),
  ],
);

Widget _wrap({double textScale = 1.0}) => ProviderScope(
  child: MaterialApp.router(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    routerConfig: _router(),
  ),
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SyncScreen)));

/// 區域的 [Segmented]（未登入時才有）。
Finder get _regionPicker => find.byType(Segmented<NetRegion>);

Future<void> _pickRegion(WidgetTester tester, NetRegion region) async {
  await tester.tap(
    find.descendant(of: _regionPicker, matching: find.text(region.label)),
  );
  await tester.pump();
}

/// 按登入（或重新登入），回傳假登入頁顯示的區域名稱，再關掉回同步頁。
Future<String> _openLogin(WidgetTester tester, String button) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
  final label = tester
      .widget<Text>(find.textContaining('login:'))
      .data!
      .substring('login:'.length);
  GoRouter.of(tester.element(find.textContaining('login:'))).pop();
  await tester.pumpAndSettle();
  expect(find.byType(SyncScreen), findsOneWidget);
  return label;
}

final _session = NetSession(
  region: NetRegion.intl,
  cookies: const [
    NetCookie(name: 'userId', value: 'SECRET-VALUE-1'),
    NetCookie(name: 'clal', value: 'SECRET-VALUE-2'),
    NetCookie(name: 'a_very_long_cookie_name_for_wrapping_test', value: 'x'),
  ],
  loggedInAt: DateTime(2026, 12, 22, 21, 5),
);

void _login(WidgetTester tester, [NetSession? session]) =>
    _container(tester)
        .read(netSessionProvider.notifier)
        .loggedIn(session ?? _session);

final _jpSession = NetSession(
  region: NetRegion.jp,
  cookies: const [NetCookie(name: 'userId', value: 'SECRET-VALUE-3')],
  loggedInAt: DateTime(2026, 12, 23, 9, 30),
);

void main() {
  testWidgets('沒登入：顯示「尚未登入」和登入按鈕', (tester) async {
    await tester.pumpWidget(_wrap());
    expect(find.text('尚未登入'), findsOneWidget);
    expect(find.text('登入 maimai DX NET'), findsOneWidget);
    expect(find.text('已登入'), findsNothing);
  });

  testWidgets('區域預設是國際版，按登入開國際版的登入頁', (tester) async {
    await tester.pumpWidget(_wrap());
    expect(defaultNetRegion, NetRegion.intl);
    final picker = tester.widget<Segmented<NetRegion>>(_regionPicker);
    expect(picker.value, NetRegion.intl);
    expect([for (final o in picker.options) o.label], ['國際版', '日版']);
    expect(find.textContaining('（國際版）後'), findsOneWidget);

    expect(await _openLogin(tester, '登入 maimai DX NET'), 'intl');
  });

  testWidgets('切到日版開日版登入頁；切回國際版開國際版；選擇會記住', (tester) async {
    await tester.pumpWidget(_wrap());
    await _pickRegion(tester, NetRegion.jp);
    expect(
      tester.widget<Segmented<NetRegion>>(_regionPicker).value,
      NetRegion.jp,
    );
    expect(find.textContaining('（日版）後'), findsOneWidget);
    expect(_container(tester).read(netRegionProvider), NetRegion.jp);

    expect(await _openLogin(tester, '登入 maimai DX NET'), 'jp');
    // 從登入頁回來，選的還是日版
    expect(
      tester.widget<Segmented<NetRegion>>(_regionPicker).value,
      NetRegion.jp,
    );

    await _pickRegion(tester, NetRegion.intl);
    expect(await _openLogin(tester, '登入 maimai DX NET'), 'intl');
  });

  testWidgets('已登入：顯示 session 的區域、不能切換，重新登入用 session 的區域', (tester) async {
    await tester.pumpWidget(_wrap());
    // 選的是國際版，但登入的是日版：畫面跟重新登入都以 session 為準。
    expect(_container(tester).read(netRegionProvider), NetRegion.intl);
    _login(tester, _jpSession);
    await tester.pump();

    expect(find.text('已登入'), findsOneWidget);
    expect(_regionPicker, findsNothing);
    expect(find.text('日版'), findsOneWidget);
    expect(find.text('國際版'), findsNothing);
    expect(find.text('伺服器 日版（maimaidx.jp），要換伺服器請先清除。'), findsOneWidget);
    expect(_container(tester).read(activeNetRegionProvider), NetRegion.jp);

    expect(await _openLogin(tester, '重新登入'), 'jp');

    // 清除後回到未登入，區域選擇恢復成原本選的國際版，可以再切換。
    await tester.tap(find.text('清除'));
    await tester.pump();
    expect(find.text('尚未登入'), findsOneWidget);
    expect(
      tester.widget<Segmented<NetRegion>>(_regionPicker).value,
      NetRegion.intl,
    );
  });

  testWidgets('登入後：顯示「已登入」、cookie 數量和名稱，不顯示值', (tester) async {
    await tester.pumpWidget(_wrap());
    _login(tester);
    await tester.pump();

    expect(find.text('已登入'), findsOneWidget);
    expect(find.text('尚未登入'), findsNothing);
    expect(find.text('國際版'), findsOneWidget);
    expect(find.text('登入時間 21:05'), findsOneWidget);
    expect(find.text('Cookie 3 個（名稱 3 種）'), findsOneWidget);
    for (final name in ['userId', 'clal']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.textContaining('SECRET'), findsNothing);
    expect(tester.takeException(), isNull);

    // 清除後回到未登入
    await tester.tap(find.text('清除'));
    await tester.pump();
    expect(find.text('尚未登入'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍兩種狀態都不溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(textScale: scale));
      expect(tester.takeException(), isNull);
      _login(tester);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('重新登入'), findsOneWidget);
    });
  }
}
