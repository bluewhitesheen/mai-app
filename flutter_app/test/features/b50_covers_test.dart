import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/bundled_covers.dart';
import 'package:mai_app/features/b50_image/b50_painter.dart';
import 'package:mai_app/features/b50_image/b50_renderer.dart';

import '../support/catalog_fixture.dart';
import '../support/image_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('從 asset 解碼，依輸出大小縮圖，缺圖和壞圖略過', () async {
    final large = await largeTestImage(side: 600);
    final medium = await largeTestImage();
    final bundle = TestImageBundle((key) async {
      if (key == coverAsset('large.png')) return large;
      if (key == coverAsset('medium.png')) return medium;
      if (key == coverAsset('small.png')) {
        return ByteData.sublistView(sampleWebp());
      }
      if (key == coverAsset('broken.png')) return ByteData(12);
      throw StateError('缺圖');
    });
    final covers = await loadB50Covers({
      'large.png',
      'medium.png',
      'small.png',
      'broken.png',
      'missing.png',
    }, bundle: bundle);
    addTearDown(() {
      for (final image in covers.values) {
        image.dispose();
      }
    });
    expect(
      covers.keys,
      unorderedEquals(['large.png', 'medium.png', 'small.png']),
    );
    final side = (b50CoverSize * b50ImageScale).round();
    expect(covers['large.png']!.width, side);
    expect(covers['medium.png']!.width, side);
    expect(covers['small.png']!.width, 1);
  });

  test('預設從內建資產讀封面', () async {
    final name = loadBundledCatalogFile().songs.first.imageName;
    final covers = await loadB50Covers({name});
    addTearDown(() {
      for (final image in covers.values) {
        image.dispose();
      }
    });
    expect(covers.keys, [name]);
  });
}
