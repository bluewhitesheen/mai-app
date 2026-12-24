import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/bundled_covers.dart';

import '../../support/catalog_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('封面資料夾和打包資產都符合內建歌曲資料', () async {
    final names = loadBundledCatalogFile().songs
        .map((song) => song.imageName)
        .toSet();
    final expected = names.map(coverAsset).toSet();
    final files = Directory('assets/covers')
        .listSync()
        .map((file) => 'assets/covers/${file.uri.pathSegments.last}')
        .toSet();
    expect(expected.difference(files), isEmpty, reason: '缺少封面');
    expect(files.difference(expected), isEmpty, reason: '多餘的封面');

    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final bundled = manifest
        .listAssets()
        .where((key) => key.startsWith('assets/covers/'))
        .toSet();
    expect(expected.difference(bundled), isEmpty, reason: '漏打包的封面');
    expect(bundled.difference(expected), isEmpty, reason: '多打包的封面');
  });
}
