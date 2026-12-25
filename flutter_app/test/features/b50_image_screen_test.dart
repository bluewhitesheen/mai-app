// B50 圖片的入口和預覽頁：載入、隱藏名稱、分享、存檔、失敗、換區。
// 產圖換成假的（真的在 b50_painter_test.dart 測）。
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/data/share/image_export.dart';
import 'package:mai_app/data/songs/bundled_covers.dart';
import 'package:mai_app/domain/player.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/b50_image/b50_image_screen.dart';
import 'package:mai_app/features/b50_image/b50_painter.dart';
import 'package:mai_app/features/b50_image/b50_renderer.dart';
import 'package:mai_app/providers/image_export_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';
import '../support/b50_fixture.dart';
import '../support/image_fixture.dart';

class _FakeExporter implements ImageExporter {
  ImageExportSupport supported = (share: true, save: true);
  bool ok = true;

  /// 有值就等它完成才回
  Completer<void>? gate;
  final shared = <(Uint8List, String)>[];
  final saved = <(Uint8List, String)>[];

  @override
  Future<ImageExportSupport> support() async => supported;

  @override
  Future<bool> share(Uint8List png, String fileName) async {
    shared.add((png, fileName));
    await gate?.future;
    return ok;
  }

  @override
  Future<bool> save(Uint8List png, String fileName) async {
    saved.add((png, fileName));
    await gate?.future;
    return ok;
  }
}

UserData _user(NetRegion region, {bool empty = false, bool player = true}) {
  final b50 = fakeB50(old: 5, fresh: 0);
  return UserData(
    region: region,
    hasRecords: true,
    player: player
        ? Player(
            name: 'NAME-${region.name}',
            title: null,
            officialRating: 1,
            fetchedAt: DateTime(2026),
          )
        : null,
    charts: const [],
    bestRecords: empty ? const <BestRecord>[] : b50.old,
    plays: const [],
    ratingSnapshots: const [],
  );
}

void main() {
  late _FakeExporter exporter;
  late ProviderContainer container;

  /// 每次產圖的內容，和各自的結果（null 是還在產生）
  late List<B50ImageData> rendered;
  late Future<Uint8List> Function(int index) respond;

  setUp(() {
    exporter = _FakeExporter();
    rendered = [];
    respond = (_) async => samplePng();
  });

  Future<void> open(
    WidgetTester tester, {
    UserData Function(NetRegion region) user = _user,
    String location = AppRoutes.rating,
    Size size = const Size(360, 640),
    double textScale = 1.3,
    AssetBundle? coverBundle,
    PlayerImages images = PlayerImages.none,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    container = ProviderContainer(
      overrides: [
        ...testAppOverrides(images: FakePlayerImageStore(images)),
        netRegionReadyProvider.overrideWithValue(const AsyncData(null)),
        regionUserDataProvider.overrideWith((ref, region) => user(region)),
        imageExporterProvider.overrideWithValue(exporter),
        b50RendererProvider.overrideWithValue((data, covers) {
          rendered.add(data);
          return respond(rendered.length - 1);
        }),
      ],
    );
    addTearDown(container.dispose);
    final router = createAppRouter(initialLocation: location);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: buildMaiTheme(),
          routerConfig: router,
          builder: (_, child) => DefaultAssetBundle(
            bundle:
                coverBundle ?? TestImageBundle((_) => throw StateError('缺圖')),
            child: child!,
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  final entry = find.byTooltip('產生 B50 圖片');
  Future<void> openPreview(WidgetTester tester) async {
    await tester.tap(entry);
    // 轉圈時不會停，不能用 pumpAndSettle
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(B50ImageScreen), findsOneWidget);
  }

  bool enabled(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  testWidgets('從 Rating 頁打開：這一區的成績和名稱，分享、存檔都是同一張圖', (tester) async {
    await open(tester);
    await openPreview(tester);
    expect(find.text('B50 圖片 · 國際版'), findsOneWidget);
    expect(rendered.single.playerName, 'NAME-intl');
    expect(rendered.single.regionLabel, '國際版');
    expect(rendered.single.b50.old, hasLength(5));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    final preview = find.descendant(
      of: find.byType(InteractiveViewer),
      matching: find.byType(AspectRatio),
    );
    final size = tester.getSize(preview);
    expect(size.width, lessThanOrEqualTo(360));
    expect(size.aspectRatio, closeTo(b50ImageWidth / b50ImageHeight, 0.001));
    for (final label in ['分享', '存到相簿', '顯示玩家名稱']) {
      final control = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton || widget is SwitchListTile,
        ),
      );
      expect(tester.getSize(control).height, greaterThanOrEqualTo(44));
    }

    await tester.tap(find.text('分享'));
    await tester.pump();
    final (png, name) = exporter.shared.single;
    expect(png, samplePng());
    expect(name, matches(RegExp(r'^mai-app_B50_intl_\d{8}_\d{6}\.png$')));

    await tester.tap(find.text('存到相簿'));
    await tester.pumpAndSettle();
    expect(exporter.saved.single.$2, name);
    expect(find.text('已存到相簿的「mai-app」'), findsOneWidget);
    // 存過就不用再存
    expect(enabled(tester, '已儲存'), isFalse);
    expect(enabled(tester, '分享'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('新曲版本用譜面 ID 從目錄查，舊曲目錄版本不帶入', (tester) async {
    final b50 = fakeB50(old: 1, fresh: 2);
    const current = (id: 3, name: '測試本版');
    await open(
      tester,
      location: AppRoutes.b50Image,
      user: (region) => UserData(
        region: region,
        hasRecords: true,
        player: null,
        charts: [
          for (final record in [b50.fresh.first, b50.old.first])
            Chart(
              id: record.chart.id,
              title: record.chart.title,
              type: record.chart.type,
              difficulty: record.chart.difficulty,
              constant: record.chart.constant,
              isNew: record.chart.isNew,
              version: current,
            ),
        ],
        bestRecords: [...b50.old, ...b50.fresh],
        plays: const [],
        ratingSnapshots: const [],
      ),
    );
    expect(rendered.single.b50.fresh, hasLength(2));
    expect(rendered.single.versionsByChartId, {
      b50.fresh.first.chart.id: current,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('缺少封面時用色塊並顯示張數', (tester) async {
    await open(tester);
    await openPreview(tester);
    expect(find.text('有 5 張封面沒拿到，用色塊代替。'), findsOneWidget);
    expect(enabled(tester, '分享'), isTrue);
  });

  testWidgets('載入封面時離開，完成解碼的圖片會釋放', (tester) async {
    final gate = Completer<ByteData>();
    final disposed = Completer<void>();
    final oldDispose = ui.Image.onDispose;
    ui.Image.onDispose = (image) {
      oldDispose?.call(image);
      if (image.width == 1 && !disposed.isCompleted) disposed.complete();
    };
    addTearDown(() => ui.Image.onDispose = oldDispose);
    final bundle = TestImageBundle((key) {
      if (key == coverAsset(b50CoverName(0))) return gate.future;
      throw StateError('缺圖');
    });
    await open(
      tester,
      location: AppRoutes.b50Image,
      coverBundle: bundle,
      settle: false,
    );
    await tester.pump();
    expect(find.text('準備封面…'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    gate.complete(ByteData.sublistView(sampleWebp()));
    await tester.pump();
    for (var i = 0; i < 100 && !disposed.isCompleted; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(disposed.isCompleted, isTrue);
    expect(rendered, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('關掉名稱：重新產生，好了之前不能分享', (tester) async {
    final second = Completer<Uint8List>();
    respond = (i) => i == 0 ? Future.value(samplePng()) : second.future;
    await open(tester);
    await openPreview(tester);

    await tester.tap(find.text('顯示玩家名稱'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(rendered.last.playerName, isNull);
    expect(find.text('產生圖片…'), findsOneWidget);
    expect(enabled(tester, '分享'), isFalse);
    expect(enabled(tester, '存到相簿'), isFalse);

    second.complete(sampleWebp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('分享'));
    await tester.pump();
    expect(exporter.shared.single.$1, sampleWebp());
  });

  testWidgets('官方圖片傳給產圖；隱藏名稱時大頭貼也隱藏', (tester) async {
    final png = samplePng();
    await open(
      tester,
      images: PlayerImages(icon: png, courseRank: png, ratingBase: png),
    );
    await tester.tap(entry);
    // 解碼要真的時間
    for (var i = 0; i < 20 && rendered.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(rendered.single.icon, isNotNull);
    expect(rendered.single.courseRank, isNotNull);
    expect(rendered.single.ratingBase, isNotNull);

    await tester.tap(find.text('顯示玩家名稱和大頭貼'));
    await tester.pumpAndSettle();
    expect(rendered.last.playerName, isNull);
    expect(rendered.last.icon, isNull);
    expect(rendered.last.courseRank, isNotNull);
    expect(rendered.last.ratingBase, isNotNull);
  });

  testWidgets('連續切換名稱：先產生的比較慢好，也不會蓋掉後面的', (tester) async {
    final jobs = [for (var i = 0; i < 3; i++) Completer<Uint8List>()];
    respond = (i) => jobs[i].future;
    await open(tester);
    await openPreview(tester);
    await tester.tap(find.text('顯示玩家名稱'));
    await tester.pump();
    jobs[1].complete(sampleWebp());
    await tester.pump();
    jobs[0].complete(samplePng());
    await tester.pumpAndSettle();
    await tester.tap(find.text('分享'));
    await tester.pump();
    expect(exporter.shared.single.$1, sampleWebp());
  });

  testWidgets('產生失敗：顯示訊息，可以再試一次', (tester) async {
    respond = (i) async => i == 0 ? throw StateError('x') : samplePng();
    await open(tester);
    await openPreview(tester);
    expect(find.text('圖片產生失敗'), findsOneWidget);
    expect(enabled(tester, '分享'), isFalse);
    await tester.tap(find.text('再試一次'));
    await tester.pumpAndSettle();
    expect(find.text('圖片產生失敗'), findsNothing);
    expect(enabled(tester, '分享'), isTrue);
  });

  testWidgets('分享、存檔失敗：顯示訊息，可以再試', (tester) async {
    exporter.ok = false;
    await open(tester);
    await openPreview(tester);
    await tester.tap(find.text('存到相簿'));
    await tester.pumpAndSettle();
    expect(find.textContaining('存檔失敗'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('分享'));
    await tester.pumpAndSettle();
    expect(find.textContaining('打不開分享選單'), findsOneWidget);
    expect(find.textContaining('存檔失敗'), findsNothing);
    expect(tester.takeException(), isNull);

    exporter.ok = true;
    await tester.tap(find.text('存到相簿'));
    await tester.pumpAndSettle();
    expect(find.textContaining('打不開分享選單'), findsNothing);
    expect(find.text('已儲存'), findsOneWidget);
  });

  testWidgets('存檔途中不能重複按；途中換過圖，新的那張不算存過', (tester) async {
    exporter.gate = Completer();
    await open(tester);
    await openPreview(tester);
    await tester.tap(find.text('存到相簿'));
    await tester.pump();
    expect(enabled(tester, '存到相簿'), isFalse);
    expect(enabled(tester, '分享'), isFalse);
    await tester.tap(find.text('顯示玩家名稱'));
    await tester.pump();
    exporter.gate!.complete();
    await tester.pumpAndSettle();
    expect(enabled(tester, '存到相簿'), isTrue);
  });

  testWidgets('打開後換區：圖還是打開時那一區的', (tester) async {
    await open(tester);
    await openPreview(tester);
    unawaited(container.read(netRegionProvider.notifier).select(NetRegion.jp));
    await tester.pumpAndSettle();
    await tester.tap(find.text('顯示玩家名稱'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('顯示玩家名稱'));
    await tester.pumpAndSettle();
    expect(rendered.map((d) => d.regionLabel).toSet(), {'國際版'});
    expect(rendered.last.playerName, 'NAME-intl');
    await tester.tap(find.text('分享'));
    await tester.pump();
    expect(exporter.shared.single.$2, contains('_intl_'));
  });

  testWidgets('Android 9 以下只有分享；其他平台都沒有', (tester) async {
    exporter.supported = (share: true, save: false);
    await open(tester);
    await openPreview(tester);
    expect(find.text('分享'), findsOneWidget);
    expect(find.text('存到相簿'), findsNothing);

    exporter.supported = (share: false, save: false);
    container.invalidate(imageExportSupportProvider);
    await tester.pumpAndSettle();
    expect(find.text('分享'), findsNothing);
    expect(find.textContaining('請先用截圖'), findsOneWidget);
  });

  testWidgets('沒有玩家資料：沒有名稱開關', (tester) async {
    await open(tester, user: (r) => _user(r, player: false));
    await openPreview(tester);
    expect(rendered.single.playerName, isNull);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('沒有能算 Rating 的成績：不顯示入口，直接打開也只有說明', (tester) async {
    await open(tester, user: (r) => _user(r, empty: true));
    expect(find.text('Rating'), findsWidgets);
    expect(entry, findsNothing);
    await tester.pumpWidget(const SizedBox());

    await open(
      tester,
      user: (r) => _user(r, empty: true),
      location: AppRoutes.b50Image,
    );
    expect(find.textContaining('不能產生圖片'), findsOneWidget);
    expect(rendered, isEmpty);
  });
}
