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

      final catalog = parseCatalog({
        'updateTime': '2026-12-04T13:15:27.784Z',
        'versions': [
          {'version': 'maimai'},
        ],
        'songs': [
          {
            'songId': 'Link',
            'title': 'Link',
            'category': 'maimai',
            'sheets': [
              {
                'type': 'std',
                'difficulty': 'master',
                'level': '12',
                'internalLevel': '12.5',
                'regions': {'jp': true, 'intl': true},
                'version': 'maimai',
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
      );

      final charts = await db.catalogDao.chartsForRegion(NetRegion.intl);
      expect(charts.single.constant, 12.5);
      expect(await db.recordsDao.latestSnapshots(1), hasLength(1));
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
