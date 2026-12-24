// 封面顯示：下載中、沒有圖、圖壞掉、停用時是色塊；設定改變跟著換；長清單不搶著下載。
// 用假的 client 和暫存資料夾，不連外網。
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/ota/cover_store.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_view.dart';
import 'package:mai_app/features/rating/suggestion_card.dart';
import 'package:mai_app/providers/ota_provider.dart';
import 'package:mai_app/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../support/ota_support.dart';

/// 要求先停在 [pending]，等測試決定結果
class _FakeClient extends OtaClient {
  final pending = <String, Completer<Uint8List>>{};
  final names = <String>[];

  @override
  Future<Uint8List> getBytes(Uri url, {required int maxBytes}) {
    final name = url.pathSegments.last;
    names.add(name);
    return (pending[name] = Completer()).future;
  }
}

class _Covers extends OtaCoversNotifier {
  _Covers(this.initial);

  final OtaCovers? initial;

  @override
  Future<OtaCovers?> build() async {
    if (initial != null) ref.read(coverStoreProvider).apply(initial).ignore();
    return initial;
  }
}

/// 第 [i] 張封面的檔名
String _name(int i) => '${'$i'.padLeft(64, '0')}.png';

OtaCovers _covers([String host = 'a.example']) =>
    OtaCovers(baseUrl: Uri.parse('https://$host/covers/'));

const _notFound = OtaException(OtaErrorKind.http, 'HTTP 404', statusCode: 404);

/// 300x300 的 PNG
Future<Uint8List> _bigPng() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(const Color(0xff336699), BlendMode.src);
  final image = await recorder.endRecording().toImage(300, 300);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  late Directory root;
  late _FakeClient client;
  late ProviderContainer container;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mai_jacket_test');
    client = _FakeClient();
    PaintingBinding.instance.imageCache.clear();
  });
  tearDown(() async {
    client.close();
    // Windows 上正在讀的檔案刪不掉，等它讀完
    for (var i = 0; root.existsSync(); i++) {
      try {
        root.deleteSync(recursive: true);
      } on FileSystemException {
        if (i == 100) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    OtaCovers? covers,
    double textScale = 1,
  }) async {
    final original = debugPrint;
    debugPrint = (_, {wrapWidth}) {};
    addTearDown(() => debugPrint = original);
    container = ProviderContainer(
      overrides: [
        otaCoversProvider.overrideWith(() => _Covers(covers)),
        coverStoreProvider.overrideWithValue(
          CoverStore(
            client: client,
            openDirectory: () async => Directory('${root.path}/covers'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildMaiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: child),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// 讓檔案、解碼真的跑，直到 [done]
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  /// 給背景工作一點時間，確認沒有多做事
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
  }

  /// 每一列（含畫面外預先建好的）都換成封面了。存檔到一半就結束測試的話，
  /// 檔案會一直開著，Windows 上刪不掉，所以測試結束前要等到這裡
  bool allShown(WidgetTester tester) =>
      tester
          .widgetList<RawImage>(find.byType(RawImage, skipOffstage: false))
          .where((raw) => raw.image != null)
          .length ==
      find.byType(Jacket, skipOffstage: false).evaluate().length;

  /// 回應所有還在等的要求
  void answerAll() {
    for (final c in client.pending.values) {
      if (!c.isCompleted) c.complete(sampleWebp());
    }
  }

  /// 畫面上已經解碼好的封面
  List<ui.Image> images(WidgetTester tester) => [
    for (final raw in tester.widgetList<RawImage>(find.byType(RawImage)))
      ?raw.image,
  ];

  /// 真的顯示封面（色塊已經換掉）
  bool shown(WidgetTester tester) =>
      images(tester).isNotEmpty && find.text('A').evaluate().isEmpty;

  testWidgets('下載到之前是色塊，之後換成封面：大小不變、用顯示的尺寸解碼、不進無障礙', (tester) async {
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await pump(
      tester,
      Jacket(title: 'Arty', imageName: _name(1), size: 40),
      covers: _covers(),
    );
    await until(tester, () => client.names.isNotEmpty);
    expect(find.text('A'), findsOneWidget);
    expect(tester.getSize(find.byType(Jacket)), const Size(40, 40));

    client.pending[_name(1)]!.complete(await tester.runAsync(_bigPng));
    await until(tester, () => shown(tester));
    expect(tester.getSize(find.byType(Jacket)), const Size(40, 40));
    expect(tester.getSize(find.byType(RawImage)), const Size(40, 40));
    final image = images(tester).single;
    expect((image.width, image.height), (100, 100));
    expect(find.semantics.byFlag(ui.SemanticsFlag.isImage), findsNothing);
    expect(client.names, [_name(1)]);
  });

  testWidgets('捲回來：第一幀就是封面，不閃色塊', (tester) async {
    final show = ValueNotifier(true);
    addTearDown(show.dispose);
    await pump(
      tester,
      ValueListenableBuilder(
        valueListenable: show,
        builder: (_, on, _) =>
            on ? Jacket(title: 'Arty', imageName: _name(1)) : const SizedBox(),
      ),
      covers: _covers(),
    );
    await until(tester, () => client.names.isNotEmpty);
    client.pending[_name(1)]!.complete(sampleWebp());
    await until(tester, () => shown(tester));

    show.value = false;
    await tester.pump();
    expect(find.byType(RawImage), findsNothing);
    show.value = true;
    await tester.pump();
    expect(shown(tester), isTrue);
    expect(client.names, hasLength(1));
  });

  testWidgets('沒有圖（404）：一直是色塊', (tester) async {
    await pump(
      tester,
      Jacket(title: 'Arty', imageName: _name(1)),
      covers: _covers(),
    );
    await until(tester, () => client.names.isNotEmpty);
    client.pending[_name(1)]!.completeError(_notFound);
    await settle(tester);
    expect(find.text('A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('檔頭正確但解不開的圖：改回色塊，不丟例外', (tester) async {
    await pump(
      tester,
      Jacket(title: 'Arty', imageName: _name(1)),
      covers: _covers(),
    );
    await until(tester, () => client.names.isNotEmpty);
    // 只留檔頭和結尾，中間清成 0
    final broken = samplePng();
    broken.fillRange(8, broken.length - 12, 0);
    expect(isCompleteCover(broken), isTrue);
    client.pending[_name(1)]!.complete(broken);
    await until(tester, () => find.byType(Image).evaluate().isNotEmpty);
    await settle(tester);
    expect(images(tester), isEmpty);
    expect(find.text('A'), findsOneWidget);
    expect(tester.getSize(find.byType(Jacket)), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('封面設定從沒有變有、換網址、變沒有、再變有：畫面跟著換', (tester) async {
    await pump(tester, Jacket(title: 'Arty', imageName: _name(1)));
    await settle(tester);
    expect(find.text('A'), findsOneWidget);
    expect(client.names, isEmpty);

    final notifier = container.read(otaCoversProvider.notifier);
    notifier.received(_covers('old.example'));
    await until(tester, () => client.names.length == 1);
    // 舊網址還沒回應就換新的：用新網址再抓，不必等使用者捲動
    final old = client.pending[_name(1)]!;
    notifier.received(_covers('new.example'));
    await until(tester, () => client.names.length == 2);
    old.completeError(_notFound);
    client.pending[_name(1)]!.complete(sampleWebp());
    await until(tester, () => shown(tester));

    notifier.received(null);
    await tester.pump();
    expect(find.byType(RawImage), findsNothing);
    expect(find.text('A'), findsOneWidget);

    notifier.received(_covers());
    await until(tester, () => client.names.length == 3);
    client.pending[_name(1)]!.complete(sampleWebp());
    await until(tester, () => shown(tester));
  });

  testWidgets('捲動長清單：同時最多 4 個要求，捲過去的不抓', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pump(
      tester,
      ListView.builder(
        controller: scroll,
        itemExtent: 60,
        itemCount: 1000,
        itemBuilder: (_, i) => Jacket(title: 'Arty', imageName: _name(i)),
      ),
      covers: _covers(),
    );
    await until(tester, () => client.names.length >= 4);
    await settle(tester);
    expect(client.names, hasLength(4));
    for (var y = 0.0; y <= 30000; y += 3000) {
      scroll.jumpTo(y);
      await settle(tester);
    }
    expect(client.names, hasLength(4));

    // 開始時的 4 張抓完，接著只抓現在畫面附近的（第 500 列）
    for (var round = 0; round < 60 && !allShown(tester); round++) {
      answerAll();
      await settle(tester);
      final waiting = client.pending.values.where((c) => !c.isCompleted);
      expect(waiting.length, lessThanOrEqualTo(4));
    }
    expect(allShown(tester), isTrue);
    final rows = [
      for (final name in client.names.skip(4)) int.parse(name.split('.').first),
    ];
    expect(rows, everyElement(inInclusiveRange(490, 520)));
    expect(rows.toSet(), hasLength(rows.length)); // 沒有重複抓
  });

  testWidgets('分頁被蓋住時不抓，回來再抓', (tester) async {
    final tab = ValueNotifier(true);
    addTearDown(tab.dispose);
    await pump(
      tester,
      ValueListenableBuilder(
        valueListenable: tab,
        builder: (_, on, child) => TickerMode(enabled: on, child: child!),
        child: Column(
          children: [
            for (var i = 0; i < 6; i++)
              Jacket(title: 'Arty', imageName: _name(i)),
          ],
        ),
      ),
      covers: _covers(),
    );
    await until(tester, () => client.names.length == 4);
    await settle(tester);
    tab.value = false;
    await tester.pump();
    answerAll();
    await settle(tester);
    expect(client.names, hasLength(4));

    tab.value = true;
    await until(tester, () => client.names.length == 6);
    answerAll();
    await until(tester, () => allShown(tester));
  });

  testWidgets('分頁被蓋住時封面設定改變：回來時畫面跟著換', (tester) async {
    final tab = ValueNotifier(false);
    addTearDown(tab.dispose);
    await pump(
      tester,
      ValueListenableBuilder(
        valueListenable: tab,
        builder: (_, on, child) => Offstage(
          offstage: !on,
          child: TickerMode(enabled: on, child: child!),
        ),
        child: Jacket(title: 'Arty', imageName: _name(1)),
      ),
    );
    final notifier = container.read(otaCoversProvider.notifier);
    notifier.received(_covers());
    await settle(tester);
    expect(client.names, isEmpty);

    tab.value = true;
    await until(tester, () => client.names.length == 1);
    client.pending[_name(1)]!.complete(sampleWebp());
    await until(tester, () => shown(tester));

    tab.value = false;
    await tester.pump();
    notifier.received(null);
    await settle(tester);
    tab.value = true;
    await tester.pump();
    expect(find.byType(RawImage), findsNothing);
    expect(find.text('A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x640、字級 1.3：換成封面後版面一樣、不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chart = Chart(
      id: 'a',
      title: 'Arty Party とても長い曲名とても長い曲名とても長い曲名',
      type: ChartType.dx,
      difficulty: Difficulty.reMaster,
      constant: 13.8,
      isNew: false,
      imageName: _name(1),
    );
    await pump(
      tester,
      Column(
        children: [
          ChartRow(
            chart: chart,
            index: 35,
            detail: '100.5242%',
            value: '310',
            sub: 'SSS+',
          ),
          SuggestionCard(
            suggestions: [
              RatingSuggestion(
                record: RatedRecord(
                  chart: chart,
                  achievement: 99,
                  rating: 285,
                  rank: 'SS',
                ),
                targetAchievement: 100.5,
                gain: 25,
              ),
            ],
          ),
        ],
      ),
      covers: _covers(),
      textScale: 1.3,
    );
    await until(tester, () => client.names.isNotEmpty);
    List<Rect> layout() => [
      for (final type in [ChartRow, SuggestionCard, Jacket, Text])
        for (final e in find.byType(type).evaluate())
          if (e.widget case Text(data: 'A'))
            ...[]
          else
            tester.getRect(find.byElementPredicate((x) => x == e)),
    ];
    final before = layout();
    expect(find.byType(Jacket), findsNWidgets(2));
    client.pending[_name(1)]!.complete(sampleWebp());
    await until(tester, () => images(tester).length == 2 && shown(tester));
    expect(layout(), before);
    expect(client.names, hasLength(1)); // 同一張圖共用
    expect(tester.takeException(), isNull);
  });
}
