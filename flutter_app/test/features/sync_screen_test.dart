import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/providers/net_session_provider.dart';

Widget _wrap({double textScale = 1.0}) => ProviderScope(
  child: MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: const SyncScreen(),
  ),
);

final _session = NetSession(
  region: NetRegion.intl,
  cookies: const [
    NetCookie(name: 'userId', value: 'SECRET-VALUE-1'),
    NetCookie(name: 'clal', value: 'SECRET-VALUE-2'),
    NetCookie(name: 'a_very_long_cookie_name_for_wrapping_test', value: 'x'),
  ],
  loggedInAt: DateTime(2026, 12, 22, 21, 5),
);

void _login(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SyncScreen)))
        .read(netSessionProvider.notifier)
        .loggedIn(_session);

void main() {
  testWidgets('沒登入：顯示「尚未登入」和登入按鈕', (tester) async {
    await tester.pumpWidget(_wrap());
    expect(find.text('尚未登入'), findsOneWidget);
    expect(find.text('登入 maimai DX NET'), findsOneWidget);
    expect(find.text('已登入'), findsNothing);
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
