// widget 測試用的 ProviderScope：記憶體資料庫，啟動匯入改讀 fixture、
// 在目前的 isolate 解析（widget 測試的假時間裡等不到別的 isolate）。
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/providers/cover_provider.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/data/songs/catalog_update.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/catalog_update_provider.dart';
import 'package:mai_app/providers/database_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/network_provider.dart';
import 'package:mai_app/providers/player_images_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

/// `test/fixtures/catalog_sample.json`（精簡格式 16 首）
const catalogSamplePath = 'test/fixtures/catalog_sample.json';

/// 讀 [path] 的歌曲資料、不開 isolate 的匯入。
CatalogImporter fixtureImporter([String path = catalogSamplePath]) =>
    (db) => importCatalogIfChanged(
      db,
      loadBytes: () async => File(path).readAsBytesSync(),
      decode: decodeCatalogInline,
    );

/// 記憶體資料庫；[ProviderScope] 拆掉時關掉。
AppDatabase openTestDatabase() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}

/// 不連網、不碰檔案的圖片儲存：[load] 一律回傳 [images]，[update] 只記下來。
class FakePlayerImageStore implements PlayerImageStore {
  FakePlayerImageStore([this.images = PlayerImages.none]);

  PlayerImages images;
  final updated = <(NetRegion, NetPlayer)>[];

  @override
  Future<PlayerImages> load(NetRegion region) async => images;

  @override
  Future<void> update(NetRegion region, NetPlayer player) async =>
      updated.add((region, player));

  final frames = <(NetRegion, String)>[];

  @override
  Future<void> updateFrame(NetRegion region, String src) async =>
      frames.add((region, src));
}

/// 不連網的封面：[files] 是 `imageName` → 檔案，沒有的就是沒有封面。
class FakeCoverStore implements CoverStore {
  FakeCoverStore([this.files = const {}]);

  final Map<String, File> files;

  @override
  Future<void> get cacheReady async {}

  @override
  File? cached(String imageName) => files[imageName];

  @override
  CoverRequest request(String imageName) =>
      CoverRequest(Future.value(files[imageName]));

  @override
  Stream<String?> get changes => const Stream.empty();

  @override
  bool get paused => false;

  @override
  void resume() {}
}

/// 給 [ProviderScope.overrides]：資料庫換成 [db]（沒給就開新的記憶體資料庫，
/// scope 拆掉時關掉），匯入換成 [importer]（預設 [fixtureImporter]）。
List<Override> testAppOverrides({
  AppDatabase? db,
  CatalogImporter? importer,
  CatalogUpdater? updater,
  PlayerImageStore? images,
  CoverStore? covers,
  NetworkKind Function()? network,
}) => [
  networkKindProvider.overrideWithValue(
    () async => network?.call() ?? NetworkKind.wifi,
  ),
  appDatabaseProvider.overrideWith((ref) {
    if (db != null) return db;
    final memory = openTestDatabase();
    ref.onDispose(memory.close);
    return memory;
  }),
  playerImageStoreProvider.overrideWithValue(images ?? FakePlayerImageStore()),
  coverStoreProvider.overrideWithValue(covers ?? FakeCoverStore()),
  catalogImporterProvider.overrideWithValue(importer ?? fixtureImporter()),
  // 預設不連網。
  catalogUpdaterProvider.overrideWithValue(
    updater ?? (_) async => CatalogUpdateStatus.upToDate,
  ),
];

/// 等正在看的那一區讀完，回傳畫面會拿到的資料（[userDataProvider]）。
Future<UserData> readUserData(ProviderContainer c) async {
  await c.read(netRegionReadyProvider.future);
  final d = await c.read(
    regionUserDataProvider(c.read(netRegionProvider)).future,
  );
  expect(c.read(userDataProvider).value, same(d));
  return d;
}

/// [child] 包一層測試用的 [ProviderScope]。
Widget withTestProviders(
  Widget child, {
  Key? key,
  AppDatabase? db,
  CatalogImporter? importer,
}) => ProviderScope(
  key: key,
  overrides: testAppOverrides(db: db, importer: importer),
  child: child,
);
