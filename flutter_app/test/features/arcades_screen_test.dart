import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/arcades/arcade.dart';
import 'package:mai_app/features/arcades/arcades_screen.dart';
import 'package:mai_app/providers/arcades_provider.dart';
import 'package:mai_app/providers/location_provider.dart';

const _arcades = [
  Arcade(
    id: '1',
    name: '東京店',
    address: '東京都の長い住所 台東区 浅草 1丁目 2番 3号',
    country: ArcadeCountry.jp,
    region: '東京都',
    lat: 35.7,
    lng: 139.7,
  ),
  Arcade(
    id: '2',
    name: 'Taipei Arcade',
    nameZh: '台北店',
    address: 'Taipei City',
    country: ArcadeCountry.tw,
    region: '台北市',
    lat: 25,
    lng: 121.5,
    cabinets: 3,
    cabinetsDate: '2026-01-01',
    placeId: 'test-place-id',
  ),
];

Future<void> _open(
  WidgetTester tester, {
  required Future<GeoPoint> Function() locate,
  Future<bool> Function(Uri)? openMap,
  double scale = 1,
  List<Arcade> arcades = _arcades,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        arcadesProvider.overrideWith(
          (ref) async =>
              ArcadeCatalog(sourceDate: '2026-10-26', arcades: arcades),
        ),
        currentLocationProvider.overrideWith((ref) => locate),
        if (openMap != null) openMapProvider.overrideWithValue(openMap),
      ],
      child: MaterialApp(
        theme: buildMaiTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const ArcadesScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 點 [button] 打開選單，回傳選單裡依序的文字。
Future<List<String?>> _sheetTexts(WidgetTester tester, String button) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
  return [
    for (final t in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Text),
      ),
    ))
      t.data,
  ];
}

void main() {
  testWidgets('只在按下按鈕後定位，等待中禁止重按，成功後按距離排序', (tester) async {
    var calls = 0;
    final pending = Completer<GeoPoint>();
    await _open(
      tester,
      locate: () {
        calls++;
        return pending.future;
      },
    );
    expect(calls, 0);
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(y('東京店'), lessThan(y('台北店')));
    await tester.tap(find.text('用目前位置'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '定位中…'))
          .onPressed,
      isNull,
    );
    expect(calls, 1);
    pending.complete((lat: 25.0, lng: 121.5));
    await tester.pumpAndSettle();
    expect(y('台北店'), lessThan(y('東京店')));
    expect(find.text('0 m'), findsOneWidget);
  });

  for (final (failure, text) in [
    (LocationFailure.denied, '沒有定位權限，可以到系統設定開啟，或用地區篩選'),
    (LocationFailure.disabled, '手機的定位功能沒有開'),
    (LocationFailure.unavailable, '現在拿不到位置，請再試一次'),
  ]) {
    testWidgets('定位失敗仍可搜尋（${failure.name}）', (tester) async {
      await _open(tester, locate: () async => throw LocationException(failure));
      await tester.tap(find.text('用目前位置'));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      await tester.enterText(find.byType(TextField), '台北');
      await tester.pumpAndSettle();
      expect(find.text('台北店'), findsOneWidget);
      expect(find.text('東京店'), findsNothing);
    });
  }

  testWidgets('離開頁面後才收到位置也不會更新已卸載的畫面', (tester) async {
    final pending = Completer<GeoPoint>();
    await _open(tester, locate: () => pending.future);
    await tester.tap(find.text('用目前位置'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete((lat: 25.0, lng: 121.5));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('按 Google 地圖按鈕開那間店，打不開時顯示 SnackBar', (tester) async {
    Uri? opened;
    await _open(
      tester,
      locate: () async => throw StateError('不該定位'),
      openMap: (uri) async {
        opened = uri;
        return false;
      },
    );
    expect(find.text('maimai 3 台（2026-01-01）'), findsOneWidget);
    expect(find.textContaining('營業時間'), findsNothing);
    await tester.tap(find.text('Google 地圖').last);
    await tester.pumpAndSettle();
    expect(opened?.queryParameters['query_place_id'], 'test-place-id');
    expect(opened?.queryParameters['query'], '台北店');
    expect(find.text('打不開地圖，請再試一次'), findsOneWidget);
  });

  testWidgets('機廳清單延遲建立，搜尋框捲出畫面後保留文字', (tester) async {
    await _open(
      tester,
      locate: () async => throw StateError('不該定位'),
      arcades: [
        for (var i = 0; i < 50; i++)
          Arcade(
            id: '$i',
            name: '測試機廳 ${i.toString().padLeft(2, '0')}',
            address: '測試地址',
            country: ArcadeCountry.tw,
            region: '測試地區',
            lat: 25,
            lng: 121,
          ),
      ],
    );
    final search = find.byType(TextField);
    expect(find.text('測試機廳 49'), findsNothing);
    await tester.enterText(search, '測試');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final scroll = find.byType(CustomScrollView);
    await tester.drag(scroll, const Offset(0, -1800));
    await tester.pumpAndSettle();
    expect(search, findsNothing);
    final scrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(search, -300, scrollable: scrollable);
    expect(tester.widget<TextField>(search).controller?.text, '測試');
  });

  testWidgets('地區選單：日本、台灣各一區、照資料順序；選了國家只剩那一區', (tester) async {
    Arcade at(String id, ArcadeCountry country, String region) => Arcade(
      id: id,
      name: '店 $id',
      address: '地址',
      country: country,
      region: region,
      lat: 25,
      lng: 121,
    );
    await _open(
      tester,
      locate: () async => throw StateError('不該定位'),
      arcades: [
        at('1', ArcadeCountry.tw, '高雄市'),
        at('2', ArcadeCountry.jp, '東京都'),
        at('3', ArcadeCountry.tw, '台東縣'),
        at('4', ArcadeCountry.jp, '三重県'),
      ],
    );
    const jp = ['日本', '東京', '三重'];
    expect(await _sheetTexts(tester, '全部地區'), [
      '地區',
      '全部',
      ...jp,
      '台灣',
      '高雄',
      '台東',
    ]);
    await tester.tap(find.text('台東'));
    await tester.pumpAndSettle();
    expect(find.text('店 3'), findsOneWidget);
    expect(find.text('店 1'), findsNothing);

    await _sheetTexts(tester, '全部國家');
    await tester.tap(find.text('日本'));
    await tester.pumpAndSettle();
    expect(await _sheetTexts(tester, '全部地區'), ['地區', '全部', ...jp]);
  });

  testWidgets('320 寬大字級可開選單、篩選、捲到資料來源', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, locate: () async => throw StateError('不該定位'), scale: 2);
    await tester.tap(find.text('全部國家'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('台灣'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部地區'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('台北'));
    await tester.pumpAndSettle();
    expect(find.text('東京店'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('資料日期 2026-10-26'),
      150,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.pumpAndSettle();
    expect(find.text('沒有符合的機廳'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
