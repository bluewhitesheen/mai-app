import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/providers/cover_provider.dart';
import 'package:mai_app/widgets/jacket.dart';
import 'package:material_ui/material_ui.dart';

import '../support/image_fixture.dart';

/// 測試自己決定每張封面什麼時候下載好。
class _Store implements CoverStore {
  @override
  Future<void> get cacheReady async {}

  final ready = <String, File>{};
  final requests = <String, Completer<File?>>{};
  final cancelled = <String>[];
  final events = StreamController<String?>.broadcast();

  @override
  Stream<String?> get changes => events.stream;

  @override
  bool get paused => false;

  @override
  void resume() {}

  @override
  File? cached(String imageName) => ready[imageName];

  @override
  CoverRequest request(String imageName) => CoverRequest(
    (requests[imageName] = Completer()).future,
    () => cancelled.add(imageName),
  );
}

void main() {
  const first = 'first.png', second = 'second.png';
  late Directory dir;
  late _Store store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('mai_jacket');
    store = _Store();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Finder photo() => find.byWidgetPredicate(
    (widget) => widget is RawImage && widget.image != null,
  );

  Widget app(String? name) => ProviderScope(
    overrides: [coverStoreProvider.overrideWithValue(store)],
    child: MaterialApp(
      theme: buildMaiTheme(),
      home: const SizedBox.shrink(),
      builder: (context, _) => Center(
        child: Jacket(title: '歌曲', imageName: name, size: 24),
      ),
    ),
  );

  Future<void> settleImage(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<File> cover(WidgetTester tester, String name) async {
    final data = (await tester.runAsync(largeTestImage))!;
    return File('${dir.path}/$name')
      ..writeAsBytesSync(data.buffer.asUint8List());
  }

  testWidgets('下載好之前是色塊，封面依顯示大小解碼，換圖時不留舊圖', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final file = await cover(tester, first);

    await tester.pumpWidget(app(first));
    expect(find.text('歌'), findsOneWidget);
    expect(find.bySemanticsLabel('歌'), findsNothing);
    expect(tester.getSize(find.byType(Jacket)), const Size.square(24));

    store.requests[first]!.complete(file);
    await settleImage(tester);
    expect(tester.widget<RawImage>(photo()).image!.width, 48);
    expect(tester.getSize(find.byType(Jacket)), const Size.square(24));
    expect(
      find.ancestor(of: photo(), matching: find.byType(ClipRRect)),
      findsOneWidget,
    );

    await tester.pumpWidget(app(second));
    expect(photo(), findsNothing);
    expect(find.text('歌'), findsOneWidget);
    store.requests[second]!.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('歌'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下載過的直接顯示，不再要一次', (tester) async {
    store.ready[first] = await cover(tester, first);
    await tester.pumpWidget(app(first));
    await settleImage(tester);
    expect(photo(), findsOneWidget);
    expect(store.requests, isEmpty);
  });

  testWidgets('捲走或換歌就取消；晚到的結果不會蓋掉新的', (tester) async {
    final file = await cover(tester, first);
    await tester.pumpWidget(app(first));
    await tester.pumpWidget(app(second));
    expect(store.cancelled, [first]);
    store.requests[first]!.complete(file);
    await settleImage(tester);
    expect(photo(), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(store.cancelled, [first, second]);
  });

  testWidgets('背景抓到就換上；又可以下載時再要一次', (tester) async {
    await tester.pumpWidget(app(first));
    store.requests[first]!.complete(null);
    await tester.pumpAndSettle();
    store.requests.clear();
    store.events.add(second);
    await tester.pumpAndSettle();
    expect(store.requests, isEmpty);
    store.events.add(null);
    await tester.pumpAndSettle();
    expect(store.requests.keys, [first]);
    store.ready[first] = await cover(tester, first);
    store.events.add(first);
    await settleImage(tester);
    expect(photo(), findsOneWidget);
  });

  testWidgets('無檔名時直接顯示色塊，不要封面', (tester) async {
    await tester.pumpWidget(app(null));
    expect(find.text('歌'), findsOneWidget);
    expect(store.requests, isEmpty);
  });

  testWidgets('封面壞掉時顯示色塊', (tester) async {
    store.ready[first] = File('${dir.path}/broken.png')
      ..writeAsBytesSync(List.filled(12, 0));
    await tester.pumpWidget(app(first));
    await settleImage(tester);
    expect(find.text('歌'), findsOneWidget);
    expect(photo(), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
