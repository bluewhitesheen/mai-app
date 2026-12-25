import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/features/arcades/arcades_screen.dart';
import 'package:mai_app/features/settings/setting_row.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/arcades_provider.dart';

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
  '登入並同步': null,
  '補抓遊玩次數': '逐首抓取',
  '一天的起始時間': '00:00',
  '分場間隔': '30 分鐘',
  '歌曲資料日期': '2026-12-11',
  '附近機廳': null,
};

void main() {
  testWidgets('四組設定和各列都在', (tester) async {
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
    }
    // 看哪一區在首頁、同步頁切換
    expect(find.text('伺服器'), findsNothing);
    expect(find.textContaining('mai-app'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    expect(find.text('尚未登入'), findsWidgets);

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
      for (final v in ['逐首抓取', '30 分鐘']) {
        await tester.scrollUntilVisible(find.text(v), -200);
        final p = tester.renderObject<RenderParagraph>(find.text(v));
        expect(p.didExceedMaxLines, isFalse, reason: v);
      }
    });
  }
}
