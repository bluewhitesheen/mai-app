// 在裝置上用正式的開檔方式（openAppDatabase）開資料庫的冒煙測試。
//
// 執行（只用模擬器）：
//   flutter test integration_test/db_open_test.dart -d emulator-5554
//
// 測完會關閉並刪掉資料庫檔，不會留下資料。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mai_app/data/db/open_database.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('openAppDatabase 能開檔、寫入、讀回', (tester) async {
    final dir = await getApplicationSupportDirectory();
    final path = '${dir.path}/$appDatabaseName.sqlite';
    final db = openAppDatabase();
    try {
      final version = await db
          .customSelect('select sqlite_version() as v')
          .getSingle();
      // ignore: avoid_print
      print('[db-smoke] path=$path sqlite=${version.read<String>('v')}');

      // 精簡格式的最小形狀（格式見 README「歌曲資料格式」）
      final catalog = parseCatalog({
        'formatVersion': catalogFormatVersion,
        'dataVersion': '2026-12-11+000000000000',
        'currentVersion': {'jp': 0, 'intl': 0},
        'versions': [
          {'name': 'maimai'},
        ],
        'songs': [
          {
            'id': 'Link',
            'title': 'Link',
            'artist': 'Clean Tears feat. Youna',
            'category': 'maimai',
            'imageName': '721639140a9430475770fe5ba130c76e0298bc5bfa86db1fd5e624a4ed1f7af2.png',
            'charts': [
              {
                'type': 'std',
                'difficulty': 'master',
                'jp': ['12', 12.5, 0, true],
                'intl': ['12', 12.5, 0, true],
              },
            ],
          },
        ],
      });
      await db.catalogDao.replaceCatalog(catalog, source: 'bundled');
      await db.recordsDao.addRatingSnapshot(
        takenAt: DateTime.now(),
        total: 15000,
        newTotal: 4000,
        oldTotal: 11000,
        region: NetRegion.intl,
      );

      final charts = await db.catalogDao.chartsForRegion(NetRegion.intl);
      expect(charts.single.constant, 12.5);
      final meta = (await db.catalogDao.currentMeta())!;
      expect(meta.dataVersion, '2026-12-11+000000000000');
      expect(meta.formatVersion, catalogFormatVersion);
      expect(
        await db.recordsDao.latestSnapshots(NetRegion.intl, 1),
        hasLength(1),
      );
      expect(File(path).existsSync(), isTrue);
    } finally {
      await db.close();
      for (final suffix in ['', '-journal', '-wal', '-shm']) {
        final f = File('$path$suffix');
        if (f.existsSync()) f.deleteSync();
      }
    }
    expect(File(path).existsSync(), isFalse);
  });
}
