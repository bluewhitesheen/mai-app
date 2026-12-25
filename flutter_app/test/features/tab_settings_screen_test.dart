import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/tab_preferences.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/tab_preferences_provider.dart';

import '../support/app_overrides.dart';
import '../support/real_fonts.dart';

final _bar = find.byType(NavigationBar);
Finder _tab(String label) => find.widgetWithText(NavigationDestination, label);
Finder _toggle(String label) => find.widgetWithText(SwitchListTile, label);

List<String> _labels(WidgetTester tester) => tester
    .widget<NavigationBar>(_bar)
    .destinations
    .cast<NavigationDestination>()
    .map((destination) => destination.label)
    .toList();

class _PendingPreferences extends TabPreferencesNotifier {
  _PendingPreferences(this.pending);

  final Future<List<TabPreference>> pending;

  @override
  Future<List<TabPreference>> build() => pending;
}

void main() {
  setUpAll(loadRoboto);

  testWidgets('讀取前保留空白導覽列，讀完才進第一個顯示的分頁', (tester) async {
    final pending = Completer<List<TabPreference>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          tabPreferencesProvider.overrideWith(
            () => _PendingPreferences(pending.future),
          ),
        ],
        child: const MaiApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(_bar, findsNothing);
    final viewport = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(CustomScrollView),
    );
    final before = tester.getBottomLeft(viewport).dy;

    pending.complete(parseTabPreferences('-home,rating,songs'));
    await tester.pumpAndSettle();
    expect(find.byType(RatingScreen), findsOneWidget);
    expect(_labels(tester), ['Rating', '歌曲', '紀錄', '機廳', '設定']);
    expect(tester.getTopLeft(_bar).dy, before);
    expect(tester.widget<NavigationBar>(_bar).selectedIndex, 0);
  });

  testWidgets('深層連結保留可見分頁，目前分頁被隱藏時切至第一項', (tester) async {
    final db = openTestDatabase();
    addTearDown(db.close);
    await db.userDao.saveTabPreferences(parseTabPreferences('rating,home'));
    final router = createAppRouter(initialLocation: AppRoutes.history);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      withTestProviders(
        MaterialApp.router(theme: buildMaiTheme(), routerConfig: router),
        db: db,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.history,
    );
    expect(tester.widget<NavigationBar>(_bar).selectedIndex, 3);
    final container = ProviderScope.containerOf(tester.element(_bar));
    await container
        .read(tabPreferencesProvider.notifier)
        .setVisible(AppTab.history, false);
    await tester.pumpAndSettle();
    expect(find.byType(RatingScreen), findsOneWidget);
    expect(tester.widget<NavigationBar>(_bar).selectedIndex, 0);

    router.go(AppRoutes.history);
    await tester.pumpAndSettle();
    expect(find.byType(RatingScreen), findsOneWidget);
  });

  testWidgets('360 寬與 1.3 倍字級可顯示六項、拖曳、語意排序及調整開關', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final db = openTestDatabase();
    addTearDown(db.close);
    await tester.pumpWidget(withTestProviders(const MaiApp(), db: db));
    await tester.pumpAndSettle();

    expect(_labels(tester), ['首頁', '歌曲', 'Rating', '紀錄', '機廳', '設定']);
    for (final label in _labels(tester)) {
      final text = find.descendant(of: _tab(label), matching: find.text(label));
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      expect(tester.getSize(text).height, lessThan(24), reason: label);
      expect(
        tester.getRect(text).bottom,
        lessThanOrEqualTo(tester.getRect(_bar).bottom),
      );
    }

    await tester.tap(_tab('設定'));
    await tester.pumpAndSettle();
    final entrance = find.text('底部分頁');
    await tester.scrollUntilVisible(entrance, 160);
    await tester.ensureVisible(entrance);
    await tester.pumpAndSettle();
    await tester.tap(entrance);
    await tester.pumpAndSettle();

    final handles = find.byType(ReorderableDragStartListener);
    expect(handles, findsNWidgets(6));
    final handle = handles.at(1);
    final start = tester.getCenter(handle);
    final target = tester.getCenter(handles.first) + const Offset(0, 6);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, -22));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await gesture.up();
    await tester.pumpAndSettle();
    expect((await db.userDao.savedTabPreferences()).first.tab, AppTab.songs);

    final semantics = find.ancestor(
      of: _toggle('設定'),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.customSemanticsActions != null,
      ),
    );
    final actions = tester
        .widget<Semantics>(semantics.first)
        .properties
        .customSemanticsActions!;
    final moveStart = WidgetsLocalizations.of(tester.element(semantics.first))
        .reorderItemToStart;
    actions[CustomSemanticsAction(label: moveStart)]!();
    await tester.pumpAndSettle();
    expect((await db.userDao.savedTabPreferences()).first.tab, AppTab.settings);

    for (final label in ['首頁', 'Rating', '紀錄', '機廳']) {
      await tester.tap(_toggle(label));
      await tester.pumpAndSettle();
    }
    expect(tester.widget<SwitchListTile>(_toggle('設定')).onChanged, isNull);
    expect(tester.widget<SwitchListTile>(_toggle('歌曲')).onChanged, isNull);
    expect(find.text('除了設定，至少要顯示一個分頁。'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(_labels(tester), ['設定', '歌曲']);
    expect(tester.widget<NavigationBar>(_bar).selectedIndex, 0);

    await tester.ensureVisible(entrance);
    await tester.pumpAndSettle();
    await tester.tap(entrance);
    await tester.pumpAndSettle();
    final reset = find.text('恢復預設');
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(await db.userDao.savedTabPreferences(), defaultTabPreferences());

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(tester.widget<NavigationBar>(_bar).selectedIndex, 5);
    expect(tester.takeException(), isNull);
  });
}
