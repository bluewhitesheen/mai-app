import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/features/arcades/arcades_screen.dart';
import 'package:mai_app/features/sync/net_login_screen.dart';
import 'package:mai_app/providers/arcades_provider.dart';

import '../support/app_overrides.dart';

void main() {
  testWidgets('/arcades 在分頁 shell 內開啟附近機廳', (tester) async {
    final router = createAppRouter(initialLocation: '/arcades');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          arcadesProvider.overrideWith(
            (ref) async => ArcadeCatalog(sourceDate: '2026-10-26', arcades: []),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ArcadesScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('附近機廳'), findsOneWidget);
  });

  group('登入頁的區域參數', () {
    test('syncLoginFor 帶 region 名稱', () {
      expect(AppRoutes.syncLoginFor(NetRegion.jp), '/sync/login?region=jp');
      expect(AppRoutes.syncLoginFor(NetRegion.intl), '/sync/login?region=intl');
    });

    test('regionOf 讀得回 syncLoginFor 的區域', () {
      for (final region in NetRegion.values) {
        expect(
          AppRoutes.regionOf(Uri.parse(AppRoutes.syncLoginFor(region))),
          region,
        );
      }
    });

    test('沒帶或認不得的 region 用預設（國際版）', () {
      expect(
        AppRoutes.regionOf(Uri.parse(AppRoutes.syncLogin)),
        NetRegion.intl,
      );
      expect(
        AppRoutes.regionOf(Uri.parse('/sync/login?region=kr')),
        defaultNetRegion,
      );
    });
  });

  test('netRegionByName', () {
    expect(netRegionByName('jp'), NetRegion.jp);
    expect(netRegionByName('intl'), NetRegion.intl);
    expect(netRegionByName('JP'), isNull);
    expect(netRegionByName(null), isNull);
  });

  for (final region in NetRegion.values) {
    testWidgets('app 的路由用 region 參數建 NetLoginScreen（${region.name}）', (
      tester,
    ) async {
      final router = createAppRouter(
        initialLocation: AppRoutes.syncLoginFor(region),
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        withTestProviders(MaterialApp.router(routerConfig: router)),
      );
      // widget 測試沒有 WebView 的平台實作，InAppWebView 會丟例外；這裡只看
      // 路由交給登入頁的區域。
      expect(
        tester.takeException().toString(),
        contains('InAppWebViewPlatform.instance != null'),
      );
      final screen = tester.widget<NetLoginScreen>(find.byType(NetLoginScreen));
      expect(screen.region, region);
    });
  }
}
