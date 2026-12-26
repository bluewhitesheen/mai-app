import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/shell.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/share/image_export.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/score_image/score_image_painter.dart';
import 'package:mai_app/features/score_image/score_image_renderer.dart';
import 'package:mai_app/features/history/most_played_screen.dart';
import 'package:mai_app/features/score_image/score_image_screen.dart';
import 'package:mai_app/widgets/widgets.dart';
import 'package:mai_app/features/score_image/score_image_viewer.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/image_export_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/network_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';
import '../support/image_fixture.dart';

final _regionProvider = NotifierProvider<_ViewedRegion, NetRegion>(
  _ViewedRegion.new,
);

class _ViewedRegion extends Notifier<NetRegion> {
  @override
  NetRegion build() => NetRegion.jp;

  void select(NetRegion region) => state = region;
}

class _Exporter implements ImageExporter {
  final shared = <List<ImageExportFile>>[];
  final attempted = <String>[];
  final saved = <String>[];
  String? failOnce;

  @override
  Future<ImageExportSupport> support() async => (share: true, save: true);

  @override
  Future<bool> share(List<ImageExportFile> images) async {
    shared.add(images);
    return true;
  }

  @override
  Future<bool> save(Uint8List png, String fileName) async {
    attempted.add(fileName);
    if (fileName == failOnce) {
      failOnce = null;
      return false;
    }
    saved.add(fileName);
    return true;
  }
}

class _QueuedCovers extends FakeCoverStore {
  _QueuedCovers() : super({});

  final requested = <String>[];
  final cancelled = <String>[];
  Completer<File?>? pending;

  @override
  CoverRequest request(String imageName) {
    requested.add(imageName);
    final gate = pending = Completer<File?>();
    return CoverRequest(gate.future, () => cancelled.add(imageName));
  }
}

UserData _user(
  NetRegion region,
  int count, {
  bool covers = false,
  bool played = true,
}) {
  final charts = [
    for (var i = 0; i < count; i++)
      Chart(
        id: '$i',
        title: '測試 $i',
        imageName: covers ? '$i.png' : null,
        type: ChartType.dx,
        difficulty: Difficulty.master,
        constant: 13.2,
        isNew: false,
      ),
  ];
  return UserData(
    region: region,
    hasRecords: played,
    player: null,
    charts: charts,
    bestRecords: [
      if (played)
        for (final chart in charts)
          BestRecord(chart: chart, achievement: 99.9999),
    ],
    plays: [],
    ratingSnapshots: [],
  );
}

void main() {
  late _Exporter exporter;
  late List<(ScoreImageData, int)> rendered;
  late Map<String, ui.Image> decoded;
  late ProviderContainer container;

  setUp(() {
    exporter = _Exporter();
    rendered = [];
    decoded = {};
  });

  Future<void> open(
    WidgetTester tester,
    FutureOr<UserData> Function(NetRegion) user, {
    bool fromSongs = false,
    CoverStore? covers,
    NetworkKind network = NetworkKind.wifi,
  }) async {
    tester.view.physicalSize = const Size(420, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        ...testAppOverrides(covers: covers, network: () => network),
        netRegionReadyProvider.overrideWithValue(const AsyncData(null)),
        viewedRegionProvider.overrideWith((ref) => ref.watch(_regionProvider)),
        regionChartsProvider.overrideWith(
          (ref, region) => _user(region, 1).charts,
        ),
        regionUserDataProvider.overrideWith((ref, region) => user(region)),
        imageExporterProvider.overrideWithValue(exporter),
        scoreImageRendererProvider.overrideWithValue((
          data,
          layout,
          index,
          covers,
        ) async {
          rendered.add((data, index));
          decoded = Map.of(covers);
          return samplePng();
        }),
      ],
    );
    addTearDown(container.dispose);
    Widget app;
    if (fromSongs) {
      final router = createAppRouter(initialLocation: AppRoutes.songs);
      addTearDown(router.dispose);
      app = MaterialApp.router(theme: buildMaiTheme(), routerConfig: router);
    } else {
      app = MaterialApp(
        theme: buildMaiTheme(),
        home: ScoreImageScreen(
          region: NetRegion.intl,
          now: DateTime(2026, 12, 26, 15, 30, 45),
        ),
      );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: app),
    );
    await tester.pump();
  }

  final generate = find.widgetWithText(FilledButton, '產生');
  final share = find.widgetWithText(FilledButton, '分享');
  final save = find.widgetWithText(OutlinedButton, '存到相簿');
  final from = find.widgetWithText(TextField, '從');

  for (final scale in [1.0, 1.3]) {
    testWidgets('歌曲頁標題列：最常玩在成績圖左邊，320 寬、字級 $scale 倍不折行，點了開最常玩', (tester) async {
      await open(tester, (region) async => _user(region, 0), fromSongs: true);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final mostPlayed = find.byTooltip('看最常玩的歌');
      final scoreImage = find.byTooltip('產生成績圖');
      expect(
        tester.getRect(mostPlayed).right,
        lessThan(tester.getRect(scoreImage).left),
      );
      final title = find.descendant(
        of: find.byType(AppScreen),
        matching: find.text('歌曲'),
      );
      expect(tester.getSize(title).height, lessThan(50));
      expect(tester.takeException(), isNull);
      await tester.tap(mostPlayed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(MostPlayedScreen), findsOneWidget);
    });
  }

  testWidgets('歌曲頁的入口開在 shell 外，等原區資料好後固定成績和譜面', (tester) async {
    final gate = Completer<UserData>();
    var jp = gate.future;
    await open(
      tester,
      (region) => region == NetRegion.jp ? jp : _user(region, 0),
      fromSongs: true,
    );
    await tester.tap(find.byTooltip('產生成績圖'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final preview = find.byType(ScoreImageScreen);
    expect(preview, findsOneWidget);
    expect(
      find.ancestor(of: preview, matching: find.byType(MainShell)),
      findsNothing,
    );
    expect(find.text('載入歌曲與成績…'), findsOneWidget);
    expect(generate, findsNothing);
    container.read(_regionProvider.notifier).select(NetRegion.intl);
    gate.complete(_user(NetRegion.jp, 2));
    await tester.pumpAndSettle();
    expect(find.text('符合條件 2 個譜面，已遊玩 2 個'), findsOneWidget);
    jp = Future.value(_user(NetRegion.jp, 0));
    container.invalidate(regionUserDataProvider(NetRegion.jp));
    await tester.pumpAndSettle();
    expect(find.text('符合條件 2 個譜面，已遊玩 2 個'), findsOneWidget);
    expect(rendered, isEmpty);
    await tester.tap(generate);
    await tester.pumpAndSettle();
    expect(rendered.single.$1.region, NetRegion.jp);
  });

  testWidgets('輸入驗證、預設隱藏未遊玩、難度改選及舊圖失效', (tester) async {
    await open(tester, (region) => _user(region, 1, played: false));
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(tester.widget<FilledButton>(generate).onPressed, isNull);
    expect(find.textContaining('都還沒遊玩'), findsOneWidget);
    await tester.enterText(from, '');
    await tester.pump();
    expect(find.text('請輸入「從」的定數。'), findsOneWidget);
    await tester.enterText(from, '13.234');
    await tester.pump();
    expect(find.textContaining('最多一位小數'), findsOneWidget);
    await tester.enterText(from, '13,6');
    await tester.pump();
    expect(find.text('「從」的定數不能大於「到」。'), findsOneWidget);
    await tester.enterText(from, '13,2');
    await tester.tap(find.text('隱藏未遊玩'));
    await tester.pumpAndSettle();
    expect(rendered, isEmpty);
    await tester.tap(generate);
    await tester.pumpAndSettle();
    expect(rendered.single.$1.range, (from: 132, to: 135));
    expect(share, findsOneWidget);
    for (final label in ['BSC', 'ADV', 'EXP', 'MAS', 'ReM']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('宴'), findsNothing);
    await tester.tap(find.text('EXP'));
    await tester.tap(find.text('ReM'));
    await tester.pumpAndSettle();
    expect(find.text('符合條件 0 個譜面，已遊玩 0 個'), findsOneWidget);
    expect(tester.widget<FilledButton>(generate).onPressed, isNull);
    expect(share, findsNothing);
    expect(save, findsNothing);
    expect(rendered, hasLength(1));
    // 全部取消就是不篩選。
    await tester.tap(find.text('EXP'));
    await tester.tap(find.text('ReM'));
    await tester.pumpAndSettle();
    expect(find.text('符合條件 0 個譜面，已遊玩 0 個'), findsNothing);
    expect(tester.widget<FilledButton>(generate).onPressed, isNotNull);
  });

  testWidgets('略過下載會取消等待，也會使用前後所有已快取的封面', (tester) async {
    final store = _QueuedCovers();
    final dir = Directory.systemTemp.createTempSync('mai_score_covers');
    addTearDown(() => dir.deleteSync(recursive: true));
    final bytes = await tester.runAsync(largeTestImage);
    final file = File('${dir.path}/cached.png')
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
    store.files['0.png'] = file;
    store.files['3.png'] = file;
    await open(
      tester,
      (region) => _user(region, 4, covers: true),
      covers: store,
      network: NetworkKind.mobile,
    );
    await tester.tap(generate);
    for (var i = 0; i < 100 && store.requested.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(store.requested, ['1.png']);
    expect(find.textContaining('準備封面'), findsOneWidget);
    await tester.tap(find.text('先用現有的產生'));
    for (var i = 0; i < 100 && rendered.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(store.cancelled, ['1.png']);
    expect(store.requested, ['1.png']);
    expect(decoded.keys, unorderedEquals(['0.png', '3.png']));
    expect(
      decoded.values.every(
        (image) => image.width == 190 && image.debugDisposed,
      ),
      isTrue,
    );
    expect(find.textContaining('有 2 張封面沒拿到'), findsOneWidget);
    expect(find.textContaining('現在只用 Wi-Fi'), findsOneWidget);
  });

  testWidgets('等封面時改條件或離開會取消請求', (tester) async {
    final store = _QueuedCovers();
    await open(
      tester,
      (region) => _user(region, 2, covers: true),
      covers: store,
    );
    await tester.tap(generate);
    await tester.pump();
    final previous = store.pending!;
    await tester.enterText(from, '13.1');
    await tester.pumpAndSettle();
    previous.complete(null);
    expect(store.cancelled, ['0.png']);
    expect(rendered, isEmpty);
    await tester.tap(generate);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(store.cancelled, ['0.png', '0.png']);
    expect(store.requested, ['0.png', '0.png']);
    expect(rendered, isEmpty);
  });

  testWidgets('多頁預覽可滑動、點開全螢幕，一次分享，存檔失敗從未成功的頁面重試', (tester) async {
    await open(tester, (region) => _user(region, 160));
    await tester.tap(generate);
    await tester.pumpAndSettle();
    expect(rendered.map((page) => page.$2), [0, 1]);
    expect(find.text('1/2'), findsOneWidget);
    final pager = find.byType(PageView);
    await tester.ensureVisible(pager);
    await tester.pumpAndSettle();
    await tester.drag(pager, const Offset(-340, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(pager);
    await tester.pumpAndSettle();
    expect(find.byType(ScoreImageViewer), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ScoreImageViewer), findsNothing);

    const first = '星軌_score_13.0-13.5_intl_20261226_153045_1.png';
    const second = '星軌_score_13.0-13.5_intl_20261226_153045_2.png';
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(exporter.shared.single.map((file) => file.name), [first, second]);
    exporter.failOnce = second;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(exporter.saved, [first]);
    expect(find.textContaining('已存 1／2 張。存檔失敗'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(exporter.attempted, [first, second, second]);
    expect(exporter.saved, [first, second]);
    expect(find.text('已儲存'), findsOneWidget);
  });
}
