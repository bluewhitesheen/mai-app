import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/features/b50_image/b50_painter.dart';
import 'package:mai_app/features/b50_image/b50_renderer.dart';

import '../support/app_overrides.dart';
import '../support/image_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('mai_b50_covers'));
  tearDown(() => dir.deleteSync(recursive: true));

  File file(String name, List<int> bytes) =>
      File('${dir.path}/$name')..writeAsBytesSync(bytes);

  test('依輸出大小縮圖，缺圖和壞圖略過', () async {
    final large = (await largeTestImage(side: 600)).buffer.asUint8List();
    final medium = (await largeTestImage()).buffer.asUint8List();
    final progress = <int>[];
    final covers = await loadB50Covers(
      {'large.png', 'medium.png', 'small.png', 'broken.png', 'missing.png'},
      FakeCoverStore({
        'large.png': file('large.png', large),
        'medium.png': file('medium.png', medium),
        'small.png': file('small.png', sampleWebp()),
        'broken.png': file('broken.png', Uint8List(12)),
      }),
      onProgress: progress.add,
    );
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
    expect(progress, [0, 1, 2, 3, 4]);
  });

  test('離開畫面後不再往下抓', () async {
    var asked = 0;
    final covers = await loadB50Covers(
      {'a.png', 'b.png', 'c.png'},
      FakeCoverStore(),
      onProgress: (_) => asked++,
      isCancelled: () => asked == 2,
    );
    expect(asked, 2);
    expect(covers, isEmpty);
  });
}
