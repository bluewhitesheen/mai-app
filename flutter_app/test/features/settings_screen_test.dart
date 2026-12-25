import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/features/arcades/arcades_screen.dart';
import 'package:mai_app/features/settings/setting_row.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/arcades_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';

import '../support/app_overrides.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) => withTestProviders(
  MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: child,
  ),
);

const _rows = {
  '伺服器': '國際版',
  '登入並同步': '開啟',
  '補抓遊玩次數': '逐首抓取',
  '一天的起始時間': '00:00',
  '分場間隔': '30 分鐘',
  '歌曲資料日期': '2026-12-11',
  '備份與還原': null,
  '清除本機資料': null,
  '附近機廳': null,
};

void main() {
  testWidgets('四組設定和各列都在；還沒做的標「之後」', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('設定'), findsOneWidget);
    for (final group in ['同步', '紀錄', '資料', '機廳']) {
      expect(find.text(group), findsOneWidget);
    }
    for (final MapEntry(key: label, value: value) in _rows.entries) {
      final row = find.widgetWithText(SettingRow, label);
      expect(row, findsOneWidget, reason: label);
      final widget = tester.widget<SettingRow>(row);
      expect(widget.value, value, reason: label);
      expect(
        widget.comingSoon,
        const {'備份與還原', '清除本機資料'}.contains(label),
        reason: label,
      );
    }
    expect(find.text('之後'), findsNWidgets(2));
    expect(find.textContaining('mai-app'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('「伺服器」列顯示正在看的區域；點了可以切換', (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    String value() => tester
        .widget<SettingRow>(find.widgetWithText(SettingRow, '伺服器'))
        .value!;
    expect(value(), '國際版');
    ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
        .read(netRegionProvider.notifier)
        .select(NetRegion.jp);
    await tester.pumpAndSettle();
    expect(value(), '日版');

    await tester.tap(find.text('伺服器'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('國際版'));
    await tester.pumpAndSettle();
    expect(value(), '國際版');
    // 點外面關掉：不變
    await tester.tap(find.text('伺服器'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(value(), '國際版');
    expect(find.text('日版'), findsNothing);
  });

  testWidgets('窄螢幕放大字級可選換日時間和分場間隔', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const SettingsScreen(), textScale: 1.3));
    await tester.pumpAndSettle();
    for (final (label, value) in [('一天的起始時間', '04:00'), ('分場間隔', '120 分鐘')]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(value));
      await tester.tap(find.text(value));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SettingRow, value), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('點還沒做的項目只顯示「之後加入」，不換頁', (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('備份與還原'));
    await tester.pump();
    expect(find.text('「備份與還原」之後加入，現在還不能用。'), findsOneWidget);
    expect(find.byType(SettingsScreen), findsOneWidget);

    // 再點別的，前一個提示會被換掉
    await tester.tap(find.text('清除本機資料'));
    await tester.pumpAndSettle();
    expect(find.text('「備份與還原」之後加入，現在還不能用。'), findsNothing);
    expect(find.text('「清除本機資料」之後加入，現在還不能用。'), findsOneWidget);
  });

  testWidgets('在 app 裡從設定點「登入並同步」進 /sync，關掉回設定', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('設定'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('登入並同步'));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsOneWidget);
    expect(find.text('尚未登入'), findsOneWidget);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(SyncScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('從設定開啟附近機廳，上一頁回設定', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          arcadesProvider.overrideWith((ref) async {
            loads++;
            return ArcadeCatalog(sourceDate: '2026-10-26', arcades: []);
          }),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('設定'),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 0);
    final entrance = find.text('附近機廳');
    await tester.scrollUntilVisible(entrance, 200);
    await tester.ensureVisible(entrance);
    await tester.pumpAndSettle();
    await tester.tap(entrance);
    await tester.pumpAndSettle();
    expect(find.byType(ArcadesScreen), findsOneWidget);
    expect(loads, 1);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出（捲到底）', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(const SettingsScreen(), textScale: scale));
      expect(tester.takeException(), isNull);
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 6; i++) {
        await tester.drag(scrollable, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('附近機廳'), findsOneWidget);
      // 值沒被截斷
      for (final v in ['國際版', '逐首抓取', '30 分鐘']) {
        await tester.scrollUntilVisible(find.text(v), -200);
        final p = tester.renderObject<RenderParagraph>(find.text(v));
        expect(p.didExceedMaxLines, isFalse, reason: v);
      }
    });
  }
}
