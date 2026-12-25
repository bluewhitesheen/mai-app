import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/features/settings/setting_row.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/features/settings/tab_settings_screen.dart';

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
  '歌曲資料日期': '2026-12-11',
  '底部分頁': null,
};

void main() {
  testWidgets('五組設定和各列都在', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('設定'), findsOneWidget);
    for (final group in ['同步', '紀錄', '封面', '資料', '外觀']) {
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
    expect(find.text('分場間隔'), findsNothing);
    expect(find.textContaining('mai-app'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄螢幕放大字級可選換日時間', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const SettingsScreen(), textScale: 1.3));
    await tester.pumpAndSettle();
    final label = find.text('一天的起始時間');
    final value = find.text('04:00');
    await tester.ensureVisible(label);
    await tester.tap(label);
    await tester.pumpAndSettle();
    await tester.ensureVisible(value);
    await tester.tap(value);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SettingRow, '04:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('「用行動數據下載封面」預設關，同步頁也能開', (tester) async {
    tester.view.physicalSize = const Size(320, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = openTestDatabase();
    addTearDown(db.close);
    Future<bool> shown(Widget screen) async {
      await tester.pumpWidget(
        withTestProviders(
          key: UniqueKey(),
          MaterialApp(theme: buildMaiTheme(), home: screen),
          db: db,
        ),
      );
      await tester.pumpAndSettle();
      return tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
    }

    expect(await shown(const SettingsScreen()), isFalse);
    expect(await shown(const SyncScreen()), isFalse);
    expect(find.textContaining('預設只用 Wi-Fi'), findsOneWidget);
    await tester.tap(find.text('用行動數據下載封面'));
    await tester.pumpAndSettle();
    expect(await shown(const SettingsScreen()), isTrue);
    expect(tester.takeException(), isNull);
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

  testWidgets('從設定開啟底部分頁，上一頁回設定', (tester) async {
    await tester.pumpWidget(withTestProviders(const MaiApp()));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('設定'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('附近機廳'), findsNothing);
    final entrance = find.text('底部分頁');
    await tester.scrollUntilVisible(entrance, 200);
    await tester.ensureVisible(entrance);
    await tester.pumpAndSettle();
    await tester.tap(entrance);
    await tester.pumpAndSettle();
    expect(find.byType(TabSettingsScreen), findsOneWidget);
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
      expect(find.text('底部分頁'), findsOneWidget);
      // 值沒被截斷
      for (final v in ['逐首抓取', '00:00']) {
        await tester.scrollUntilVisible(find.text(v), -200);
        final p = tester.renderObject<RenderParagraph>(find.text(v));
        expect(p.didExceedMaxLines, isFalse, reason: v);
      }
    });
  }
}
