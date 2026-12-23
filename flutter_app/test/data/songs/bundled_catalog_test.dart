// 內建歌曲資料：透過 Flutter 的 asset bundle 讀（同時確認 pubspec.yaml 有登記
// assets/catalog.json），再匯入記憶體資料庫。
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/bundled_catalog.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/catalog_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('loadBundledCatalog 讀得到 asset，內容和檔案一樣', () async {
    final catalog = await loadBundledCatalog();
    final fromFile = loadBundledCatalogFile();
    expect(catalog.formatVersion, catalogFormatVersion);
    expect(catalog.dataVersion, fromFile.dataVersion);
    expect(catalog.sourceDate, fromFile.sourceDate);
    expect(catalog.songs, hasLength(fromFile.songs.length));
    expect(catalog.charts, hasLength(fromFile.charts.length));
    expect(catalog.songs, hasLength(1714));
  });

  test('loadBundledCatalog 可以傳別的 AssetBundle', () async {
    final catalog = await loadBundledCatalog(rootBundle);
    expect(catalog.songs, isNotEmpty);
  });

  test('內建資料匯入記憶體資料庫', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final catalog = await loadBundledCatalog();
    final r = await db.catalogDao.replaceCatalog(
      catalog,
      source: CatalogSource.bundled,
    );
    expect(r.songs, catalog.songs.length);
    expect(r.charts, catalog.charts.length);
    expect(r.removedSongs, 0);

    final meta = (await db.catalogDao.currentMeta())!;
    expect(meta.source, CatalogSource.bundled);
    expect(meta.dataVersion, catalog.dataVersion);
    expect(meta.formatVersion, catalogFormatVersion);
    expect(meta.sourceDate, catalog.sourceDate);
    expect(meta.currentVersionJpId, catalog.currentVersionJp);
    expect(meta.currentVersionIntlId, catalog.currentVersionIntl);

    final intl = await db.catalogDao.chartsForRegion(NetRegion.intl);
    expect(intl, hasLength(catalog.charts.where((c) => c.inIntl).length));
    final w = intl.firstWhere(
      (c) =>
          c.song.id == 'ワードワードワード' &&
          c.chart.type == 'dx' &&
          c.chart.difficulty == 'master',
    );
    expect((w.level, w.constant), ('13', 13.4));
  });
}
