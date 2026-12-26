// 線上更新：開 app 後自動檢查、更新後畫面用的資料重讀、設定頁手動檢查。
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog_update.dart';
import 'package:mai_app/features/settings/setting_row.dart';
import 'package:mai_app/features/settings/settings_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/catalog_update_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';

void main() {
  test('更新後重讀譜面和日期；同時呼叫只跑一次', () async {
    var runs = 0;
    final c = ProviderContainer(
      overrides: testAppOverrides(
        updater: (db) async {
          runs++;
          await db.catalogDao.replaceCatalog(
            modifiedCatalog(loadCatalogSample(), drop: {'TRUST'}),
          );
          return CatalogUpdateStatus.updated;
        },
      ),
    );
    addTearDown(c.dispose);
    final charts = regionChartsProvider(NetRegion.intl);
    c.listen(charts, (_, _) {});
    bool hasTrust(List<Object?> all) =>
        c.read(charts).value!.any((x) => x.songId == 'TRUST');
    expect(hasTrust(await c.read(charts.future)), isTrue);

    final notifier = c.read(catalogUpdateProvider.notifier);
    await Future.wait([notifier.check(), notifier.check()]);
    expect(runs, 1);
    expect(hasTrust(await c.read(charts.future)), isFalse);
    expect(
      (await c.read(catalogMetaProvider.future))!.sourceDate,
      '2027-01-01',
    );
  });

  testWidgets('開 app 後自動檢查一次', (tester) async {
    var runs = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: testAppOverrides(
          updater: (_) async {
            runs++;
            return CatalogUpdateStatus.upToDate;
          },
        ),
        child: const MaiApp(),
      ),
    );
    await tester.pump(catalogUpdateDelay);
    await tester.pumpAndSettle();
    expect(runs, 1);
  });

  testWidgets('設定頁點日期：檢查中不能再按，完成後說明結果', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var result = Completer<CatalogUpdateStatus>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: testAppOverrides(updater: (_) => result.future),
        child: MaterialApp(
          theme: buildMaiTheme(),
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    SettingRow row() =>
        tester.widget(find.widgetWithText(SettingRow, '歌曲資料日期'));
    for (final (status, message) in [
      (CatalogUpdateStatus.upToDate, '歌曲資料已是最新'),
      (CatalogUpdateStatus.failed, '歌曲資料更新失敗，請稍後再試'),
      (CatalogUpdateStatus.updated, '歌曲資料已更新'),
    ]) {
      result = Completer();
      await tester.tap(find.text('歌曲資料日期'));
      await tester.pumpAndSettle();
      expect(row().value, '檢查中…');
      expect(row().onTap, isNull);
      result.complete(status);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(row().onTap, isNotNull);
    }
  });
}
