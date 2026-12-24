import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/songs/bundled_covers.dart';
import 'package:mai_app/widgets/jacket.dart';
import 'package:material_ui/material_ui.dart';

import '../support/image_fixture.dart';

void main() {
  const first = 'first.png', second = 'second.png';
  Finder photo() => find.byWidgetPredicate(
    (widget) => widget is RawImage && widget.image != null,
  );

  Widget app(String? name, AssetBundle bundle) => MaterialApp(
    theme: buildMaiTheme(),
    home: const SizedBox.shrink(),
    builder: (context, _) => DefaultAssetBundle(
      bundle: bundle,
      child: Center(
        child: Jacket(title: '歌曲', imageName: name, size: 24),
      ),
    ),
  );

  testWidgets('第一幀前是色塊，封面依顯示大小解碼，換圖時不留舊圖', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final data = (await tester.runAsync(largeTestImage))!;
    final next = Completer<ByteData>();
    final bundle = TestImageBundle((key) {
      if (key == coverAsset(first)) return Future.value(data);
      if (key == coverAsset(second)) return next.future;
      throw StateError('預期直接載入封面 asset');
    });

    await tester.pumpWidget(app(first, bundle));
    expect(find.text('歌'), findsOneWidget);
    final hasInitialSemantics = find
        .bySemanticsLabel('歌')
        .evaluate()
        .isNotEmpty;
    semantics.dispose();
    expect(hasInitialSemantics, isFalse);
    expect(tester.getSize(find.byType(Jacket)), const Size.square(24));

    for (var i = 0; i < 100 && photo().evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(tester.widget<RawImage>(photo()).image!.width, 48);
    expect(tester.getSize(find.byType(Jacket)), const Size.square(24));
    expect(
      find.ancestor(of: photo(), matching: find.byType(ClipRRect)),
      findsOneWidget,
    );

    await tester.pumpWidget(app(second, bundle));
    expect(photo(), findsNothing);
    expect(find.text('歌'), findsOneWidget);
    next.completeError(StateError('缺圖'));
    await tester.pumpAndSettle();
    expect(find.text('歌'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('無檔名時直接顯示色塊', (tester) async {
    final bundle = TestImageBundle((_) => throw StateError('不應讀取 asset'));
    await tester.pumpWidget(app(null, bundle));
    expect(find.text('歌'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('封面壞掉時顯示色塊', (tester) async {
    final bundle = TestImageBundle((_) async => ByteData(12));
    await tester.pumpWidget(app(first, bundle));
    final widget = tester.widget<Image>(find.byType(Image));
    final stream = widget.image.resolve(ImageConfiguration(bundle: bundle));
    final failed = Completer<void>();
    final listener = ImageStreamListener(
      (image, _) => image.dispose(),
      onError: (_, _) => failed.complete(),
    );
    stream.addListener(listener);
    addTearDown(() => stream.removeListener(listener));
    await tester.runAsync(
      () => failed.future.timeout(const Duration(seconds: 3)),
    );
    await tester.pumpAndSettle();
    expect(find.text('歌'), findsOneWidget);
    expect(photo(), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
