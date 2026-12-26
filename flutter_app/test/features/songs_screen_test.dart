import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/songs/rank_distribution_card.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/main.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/catalog_fixture.dart';
import '../support/mock_data.dart' as mock;
import '../support/mock_screens.dart';
import '../support/song_filters.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) => withTestProviders(
  MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: child,
  ),
);

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _scrollable => find
    .descendant(of: find.byType(SongsScreen), matching: find.byType(Scrollable))
    .first;

/// 一路捲到底，邊捲邊讓 framework 回報溢出之類的錯誤；回傳看過的曲名。
Future<Set<String>> _scrollToEnd(WidgetTester tester) async {
  final seen = <String>{};
  void collect() {
    for (final r in tester.widgetList<ChartRow>(find.byType(ChartRow))) {
      seen.add(r.chart.title);
    }
  }

  collect();
  for (var i = 0; i < 20; i++) {
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    collect();
  }
  return seen;
}

/// 在搜尋框輸入。
Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

Chart _c(
  String id,
  Difficulty d,
  String level, {
  double? constant,
  ChartVersion? version,
}) => Chart(
  id: id,
  title: id,
  type: ChartType.dx,
  difficulty: d,
  constant: constant,
  version: version,
  level: level,
  isNew: false,
);

/// 各難度都有的小目錄：BASIC 3／5、EXPERT 12+／13、MASTER 13／13+／14、
/// Re:MASTER 14+。ADVANCED 沒有譜面。
final _multi = [
  _c('b3', Difficulty.basic, '3'),
  _c('b5', Difficulty.basic, '5'),
  _c('b5b', Difficulty.basic, '5'),
  _c('e12p', Difficulty.expert, '12+'),
  _c('e13', Difficulty.expert, '13'),
  _c('m13', Difficulty.master, '13', constant: 13.2),
  _c('m13p', Difficulty.master, '13+', constant: 13.7),
  _c('m13p2', Difficulty.master, '13+', constant: 13.9),
  _c('m14', Difficulty.master, '14', constant: 14.1),
  _c('r14p', Difficulty.reMaster, '14+', constant: 14.7),
];

List<String> _rowIds(WidgetTester tester) => [
  for (final r in tester.widgetList<ChartRow>(find.byType(ChartRow)))
    r.chart.id,
];

Set<String> _pickedLevels(WidgetTester tester) => tester
    .widget<MultiOptionPicker<String>>(find.byKey(songsLevelPickerKey))
    .values;

Set<Difficulty> _pickedDifficulties(WidgetTester tester) => tester
    .widget<MultiOptionPicker<Difficulty>>(find.byKey(songsDifficultyPickerKey))
    .values;

void main() {
  testWidgets('320 寬選版本和排序，換地區後版本退回全部、保留排序', (tester) async {
    await _setSize(tester, const Size(320, 900));
    const recent = (id: 3, name: '測試用的長版本名稱 PLUS');
    const old = (id: 0, name: '舊版');
    final a = _c(
      'a',
      Difficulty.master,
      '13+',
      constant: 13.7,
      version: recent,
    );
    final b = _c(
      'b',
      Difficulty.master,
      '13+',
      constant: 13.9,
      version: recent,
    );
    final c = _c('c', Difficulty.master, '13+', constant: 13.8, version: old);
    final d = _c('d', Difficulty.master, '13+', constant: 13.6, version: old);
    await tester.pumpWidget(
      _wrap(
        ProviderScope(
          overrides: [
            regionChartsProvider(NetRegion.intl)
                .overrideWith((ref) async => [c, a, b]),
            regionChartsProvider(NetRegion.jp)
                .overrideWith((ref) async => [c, d]),
          ],
          child: SongsScreen(
            records: {'a': BestRecord(chart: a, achievement: 99)},
          ),
        ),
        textScale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    await showUnplayed(tester);
    expect(find.text('全部版本'), findsOneWidget);
    expect(find.text('定數↓'), findsOneWidget);
    expect(_rowIds(tester), ['b', 'c', 'a']);
    await tester.tap(find.byKey(songsVersionPickerKey));
    await tester.pumpAndSettle();
    expect(sheetOptionLabels(tester), ['版本', '全部', '測試用的長版本名稱+', '舊版']);
    await tapSheetOption(tester, '測試用的長版本名稱+');
    expect(_rowIds(tester), ['b', 'a']);
    expect(find.text('遊玩 1 / 2'), findsOneWidget);
    await tester.tap(find.byKey(songsSortPickerKey));
    await tester.pumpAndSettle();
    expect(sheetOptionLabels(tester), [
      '排序',
      '定數高到低',
      '定數低到高',
      '達成率高到低',
      '達成率低到高',
      '版本新到舊',
    ]);
    await tapSheetOption(tester, '定數低到高');
    expect(_rowIds(tester), ['a', 'b']);
    expect(find.text('遊玩 1 / 2'), findsOneWidget);
    expect(find.text('定數↑'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SongsScreen)),
      listen: false,
    );
    await tester.pumpAndSettle();
    await container.read(netRegionProvider.notifier).select(NetRegion.jp);
    await tester.pumpAndSettle();
    expect(find.text('全部版本'), findsOneWidget);
    expect(_rowIds(tester), ['d', 'c']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('渲染：標題、搜尋框、四個選單按鈕、分布卡、清單；預設全部', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await showUnplayed(tester);

    expect(find.text('歌曲'), findsOneWidget);
    expect(find.text('搜尋歌名'), findsOneWidget);
    final tops = <double>{};
    for (final (key, label) in [
      (songsDifficultyPickerKey, '全難度'),
      (songsLevelPickerKey, '全等級'),
      (songsVersionPickerKey, '全部版本'),
      (songsSortPickerKey, '定數↓'),
    ]) {
      expect(
        find.descendant(of: find.byKey(key), matching: find.text(label)),
        findsOneWidget,
      );
      tops.add(tester.getTopLeft(find.byKey(key)).dy);
    }
    expect(tops, hasLength(1), reason: '四個按鈕在同一列');
    expect(_pickedDifficulties(tester), isEmpty);
    expect(_pickedLevels(tester), isEmpty);
    expect(find.byType(ChartRow), findsNWidgets(mock.charts.length));

    await selectMaster13Plus(tester);
    expect(
      find.descendant(
        of: find.byKey(songsDifficultyPickerKey),
        matching: find.text('MAS'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(songsLevelPickerKey),
        matching: find.text('13+'),
      ),
      findsOneWidget,
    );
    expect(find.text('13+ · MASTER'), findsOneWidget);
    expect(find.text('遊玩 15 / 16'), findsOneWidget);
    expect(find.text('譜面 16 個'), findsOneWidget);
    expect(find.text('隱藏未遊玩'), findsOneWidget);
    // 畫面夠高，16 列都建出來；第一列是定數最高的。
    final rows = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
    expect(rows, hasLength(16));
    expect(rows.first.chart.title, 'マツヨイナイトバグ');
    expect(rows.first.detail, '100.5113%');
    expect(rows.first.sub, 'SSS+ · FC');
    expect(rows.first.value, '13.9');
    expect(find.text('未遊玩'), findsWidgets); // CHAOS 的 detail + 圖例
    expect(tester.takeException(), isNull);
  });

  testWidgets('分布卡：堆疊條和圖例', (tester) async {
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await selectMaster13Plus(tester);
    final card = find.byType(RankDistributionCard);
    // 圖例 8 項都在（含 0 的組）
    for (final label in ['SSS+ 7', 'SSS 3', 'SS+ 2', 'SS 0', 'S+ 0', 'S 1']) {
      expect(
        find.descendant(
          of: card,
          matching: find.text(label, findRichText: true),
        ),
        findsOneWidget,
        reason: label,
      );
    }
    // 堆疊條只畫 >0 的組：SSS+、SSS、SS+、S、未達 S、未遊玩 = 6 段
    final bar = find.descendant(of: card, matching: find.byType(ClipRRect));
    final segments = find.descendant(of: bar, matching: find.byType(Expanded));
    expect(segments, findsNWidgets(6));
    expect(tester.widget<Expanded>(segments.first).flex, 7);
    // 每段都真的有大小（高 10）
    for (final e in segments.evaluate()) {
      final size = tester.getSize(find.byWidget(e.widget));
      expect(size.height, AppSpacing.md);
      expect(size.width, greaterThan(0));
    }
  });

  testWidgets('搜尋會過濾，清除鈕會還原', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await selectMaster13Plus(tester);
    await showUnplayed(tester);

    await _search(tester, 'party');
    expect(find.byType(ChartRow), findsOneWidget);
    expect(find.text('Arty Party'), findsOneWidget);
    expect(find.text('譜面 1 個'), findsOneWidget);
    expect(find.text('遊玩 1 / 1'), findsOneWidget);

    await _search(tester, 'qqqq');
    expect(find.byType(ChartRow), findsNothing);
    expect(find.text('沒有符合的譜面'), findsOneWidget);
    expect(find.text('遊玩 0 / 0'), findsOneWidget);

    await tester.tap(find.byTooltip('清除搜尋'));
    await tester.pumpAndSettle();
    expect(find.byType(ChartRow), findsNWidgets(16));
  });

  testWidgets('等級選單：列出資料裡有的等級（由低到高），選了會過濾', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await selectSongDifficulty(tester, 'MASTER');
    await showUnplayed(tester);

    await openLevelSheet(tester);
    expect(sheetOptionLabels(tester), ['等級', '清除', '12+', '13', '13+']);
    await tapSheetOption(tester, '13');
    await closeSheet(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(_pickedLevels(tester), {'13'});
    expect(find.text('13 · MASTER'), findsOneWidget);
    final lv13 = tester.widgetList<ChartRow>(find.byType(ChartRow)).toList();
    expect(lv13, hasLength(4)); // 13.4×2、13.2×2
    expect(lv13.every((r) => r.chart.level == '13'), isTrue);

    await selectSongLevel(tester, '12+');
    expect(find.byType(ChartRow), findsOneWidget);
    expect(find.text('ネオンの海'), findsOneWidget);

    await selectSongLevel(tester, null);
    expect(_pickedLevels(tester), isEmpty);
    expect(find.text('MASTER'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(songsLevelPickerKey),
        matching: find.text('全等級'),
      ),
      findsOneWidget,
    );
    expect(find.byType(ChartRow), findsNWidgets(mock.charts.length));
  });

  testWidgets('搜尋後開選單再關掉：鍵盤不會又彈出來', (tester) async {
    await _setSize(tester, const Size(400, 900));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    await _search(tester, 'a');
    expect(tester.testTextInput.isVisible, isTrue);

    await openLevelSheet(tester);
    await closeSheet(tester);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('點選單外面關掉：條件不變', (tester) async {
    await _setSize(tester, const Size(400, 900));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await selectMaster13Plus(tester);
    await openLevelSheet(tester);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(_pickedLevels(tester), {'13+'});
    expect(find.text('13+ · MASTER'), findsOneWidget);
  });

  testWidgets('難度選單：6 個難度；換難度時等級選項跟著變，不存在的等級回到全部', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(
      _wrap(SongsScreen(charts: _multi, records: const {})),
    );
    await tester.pumpAndSettle();
    // 預設全部難度；完全沒有成績時不隱藏未遊玩，不然清單是空的
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(_rowIds(tester), hasLength(_multi.length));
    await selectMaster13Plus(tester);
    expect(_rowIds(tester), ['m13p2', 'm13p']);

    await openDifficultySheet(tester);
    expect(sheetOptionLabels(tester), [
      '難度',
      '清除',
      'BASIC',
      'ADVANCED',
      'EXPERT',
      'MASTER',
      'Re:MASTER',
      '宴',
    ]);
    await tapSheetOption(tester, '清除');
    await tapSheetOption(tester, 'BASIC');
    await closeSheet(tester);
    expect(_pickedDifficulties(tester), {Difficulty.basic});
    // BASIC 沒有 13+：回到全部
    expect(_pickedLevels(tester), isEmpty);
    expect(find.text('BASIC'), findsOneWidget);
    expect(_rowIds(tester), ['b5', 'b5b', 'b3']);
    await openLevelSheet(tester);
    expect(sheetOptionLabels(tester), ['等級', '清除', '3', '5']);
    await tapSheetOption(tester, '5');
    await closeSheet(tester);
    expect(find.text('5 · BASIC'), findsOneWidget);
    expect(_rowIds(tester), ['b5', 'b5b']);

    // 換回 MASTER：5 不存在，回到全部（不會自己跳回 13+）
    await selectSongDifficulty(tester, 'MASTER');
    expect(_pickedLevels(tester), isEmpty);
    expect(_rowIds(tester), ['m14', 'm13p2', 'm13p', 'm13']);

    // MASTER 13 → EXPERT 也有 13：保留
    await selectSongLevel(tester, '13');
    await selectSongDifficulty(tester, 'EXPERT');
    expect(_pickedLevels(tester), {'13'});
    expect(find.text('13 · EXPERT'), findsOneWidget);
    expect(_rowIds(tester), ['e13']);

    // 沒有譜面的難度：清單是空的，等級沒得選，按鈕不能按
    await selectSongDifficulty(tester, 'ADVANCED');
    expect(_pickedLevels(tester), isEmpty);
    expect(find.text('沒有符合的譜面'), findsOneWidget);
    expect(find.text('遊玩 0 / 0'), findsOneWidget);
    await openLevelSheet(tester);
    expect(find.byType(BottomSheet), findsNothing);

    await selectSongDifficulty(tester, 'Re:MASTER');
    expect(find.text('Re:MASTER'), findsOneWidget);
    expect(_rowIds(tester), ['r14p']);

    // 全部難度：等級跨難度篩選
    await selectSongDifficulty(tester, null);
    await selectSongLevel(tester, '13');
    expect(_pickedDifficulties(tester), isEmpty);
    expect(_rowIds(tester), unorderedEquals(['e13', 'm13']));
    expect(tester.takeException(), isNull);
  });

  testWidgets('難度、等級多選：選單不關、馬上套用，按鈕寫自定義；清除回到全部', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(
      _wrap(SongsScreen(charts: _multi, records: const {})),
    );
    await tester.pumpAndSettle();
    Finder button(Key key, String text) =>
        find.descendant(of: find.byKey(key), matching: find.text(text));

    await openDifficultySheet(tester);
    await tapSheetOption(tester, 'MASTER');
    expect(button(songsDifficultyPickerKey, 'MAS'), findsOneWidget);
    await tapSheetOption(tester, 'EXPERT');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(button(songsDifficultyPickerKey, '自定義'), findsOneWidget);
    expect(_rowIds(tester), hasLength(6));
    await closeSheet(tester);

    await openLevelSheet(tester);
    expect(sheetOptionLabels(tester), ['等級', '清除', '12+', '13', '13+', '14']);
    await tapSheetOption(tester, '12+');
    await tapSheetOption(tester, '14');
    expect(button(songsLevelPickerKey, '自定義'), findsOneWidget);
    expect(find.text('12+、14 · EXPERT、MASTER'), findsOneWidget);
    expect(_rowIds(tester), ['m14', 'e12p']);
    // 再點一次是取消
    await tapSheetOption(tester, '14');
    expect(_pickedLevels(tester), {'12+'});
    await tapSheetOption(tester, '14');
    await closeSheet(tester);

    // 取消 EXPERT：12+ 沒有了，14 留著
    await openDifficultySheet(tester);
    await tapSheetOption(tester, 'EXPERT');
    expect(_pickedLevels(tester), {'14'});
    await tapSheetOption(tester, '清除');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(_pickedDifficulties(tester), isEmpty);
    expect(button(songsDifficultyPickerKey, '全難度'), findsOneWidget);
    await closeSheet(tester);

    await selectSongLevel(tester, null);
    expect(button(songsLevelPickerKey, '全等級'), findsOneWidget);
    expect(_rowIds(tester), hasLength(_multi.length));
    expect(tester.takeException(), isNull);
  });

  testWidgets('版本選單：兩欄，+ 在左、原版在右；沒有對應的靠左、右邊留空', (tester) async {
    await _setSize(tester, const Size(360, 900));
    ChartVersion v(int id, String name) => (id: id, name: name);
    await tester.pumpWidget(
      _wrap(
        SongsScreen(
          charts: [
            for (final version in [
              v(1, 'maimaiでらっくす PLUS'),
              v(2, 'BUDDiES'),
              v(3, 'BUDDiES PLUS'),
              v(4, 'MAGiCAL'),
            ])
              _c('${version.id}', Difficulty.master, '13', version: version),
          ],
          records: const {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(songsVersionPickerKey));
    await tester.pumpAndSettle();
    expect(sheetOptionLabels(tester), [
      '版本',
      '全部',
      'MAGiCAL',
      'BUDDiES+',
      'BUDDiES',
      'Deluxe+',
    ]);
    Offset at(String label) => tester.getCenter(sheetOption(label));
    expect(at('BUDDiES+').dy, at('BUDDiES').dy);
    expect(at('BUDDiES+').dx, lessThan(180));
    expect(at('BUDDiES').dx, greaterThan(180));
    expect(at('MAGiCAL').dx, closeTo(at('BUDDiES+').dx, 1));
    expect(at('Deluxe+').dx, closeTo(at('BUDDiES+').dx, 1));
    await tapSheetOption(tester, 'Deluxe+');
    expect(_rowIds(tester), ['1']);
    expect(find.text('Deluxe+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('隱藏未遊玩預設開，可以關掉；分布卡不受影響', (tester) async {
    await _setSize(tester, const Size(400, 3000));
    await tester.pumpWidget(_wrap(mockSongsScreen()));
    await tester.pumpAndSettle();
    await selectMaster13Plus(tester);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    // 開關貼齊右側內容邊緣（左右 padding 20）
    expect(
      tester.getRect(find.byType(Switch)).right,
      closeTo(400 - AppSpacing.xl, 8),
    );
    expect(find.text('CHAOS'), findsNothing);
    expect(find.text('譜面 15 個'), findsOneWidget);
    expect(find.text('遊玩 15 / 16'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('CHAOS'), findsOneWidget);
    expect(find.text('譜面 16 個'), findsOneWidget);

    // 點文字也能切換
    await tester.tap(find.text('隱藏未遊玩'));
    await tester.pumpAndSettle();
    expect(find.text('CHAOS'), findsNothing);
  });

  testWidgets('清單是 lazy 的：2000 個譜面只建畫面上的列，捲到底看得到最後一個', (tester) async {
    final charts = [
      for (var i = 0; i < 2000; i++)
        Chart(
          id: 'x$i',
          title: '曲 $i',
          type: i.isEven ? ChartType.dx : ChartType.std,
          difficulty: Difficulty.master,
          constant: 13.6 + (i % 4) / 10,
          isNew: false,
        ),
    ];
    await tester.pumpWidget(
      _wrap(SongsScreen(charts: charts, records: const {})),
    );
    await tester.pumpAndSettle();
    expect(find.text('譜面 2000 個'), findsOneWidget);
    expect(
      tester.widgetList(find.byType(ChartRow, skipOffstage: false)).length,
      lessThan(40),
    );
    // 定數 13.6 的最後一個（輸入順序最後）排在最後
    await tester.scrollUntilVisible(
      find.text('曲 1996'),
      3000,
      scrollable: _scrollable,
      maxScrolls: 200,
    );
    expect(find.text('曲 1996'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍不溢出（全部等級捲到底）', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(_wrap(mockSongsScreen(), textScale: scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await selectSongLevel(tester, null);
      final seen = await _scrollToEnd(tester);
      expect(seen, hasLength(mock.charts.length - 1));
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍：選單打開、所有等級都按得到、不溢出', (tester) async {
      await _setSize(tester, const Size(360, 640));
      // 像真實 MASTER：Lv.8～15 共 15 個等級
      final levels = [
        for (var n = 8; n <= 15; n++) ...['$n', if (n < 15) '$n+'],
      ];
      final charts = [
        for (final (i, l) in levels.indexed) _c('m$i', Difficulty.master, l),
        _c('r', Difficulty.reMaster, '15'),
      ];
      await tester.pumpWidget(
        _wrap(
          SongsScreen(charts: charts, records: const {}),
          textScale: scale,
        ),
      );
      await tester.pumpAndSettle();

      await openLevelSheet(tester);
      expect(tester.takeException(), isNull);
      expect(sheetOptionLabels(tester), ['等級', '清除', ...levels]);
      await tapSheetOption(tester, '15');
      await closeSheet(tester);
      expect(tester.takeException(), isNull);
      expect(_pickedLevels(tester), {'15'});
      expect(_rowIds(tester), hasLength(2));

      await openDifficultySheet(tester);
      expect(tester.takeException(), isNull);
      await tapSheetOption(tester, 'Re:MASTER');
      await closeSheet(tester);
      expect(find.text('15 · Re:MASTER'), findsOneWidget);
      expect(_rowIds(tester), ['r']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 寬、字級 1.3 倍：分布卡圖例縮欄、不溢出', (tester) async {
    await _setSize(tester, const Size(320, 640));
    await tester.pumpWidget(_wrap(mockSongsScreen(), textScale: 1.3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final seen = await _scrollToEnd(tester);
    expect(seen, hasLength(mock.charts.length - 1)); // 隱藏未遊玩的 CHAOS
    expect(tester.takeException(), isNull);
  });

  testWidgets('切到別的分頁再切回來，篩選、搜尋和捲動位置都還在', (tester) async {
    await _setSize(tester, const Size(400, 480));
    // 資料庫：sample 目錄＋每個國際版 MASTER 譜面都有成績（隱藏未遊玩之後還捲得動）
    final db = openTestDatabase();
    addTearDown(db.close);
    await db.recordsDao.upsertBestRecords([
      for (final c in loadCatalogSample().charts)
        if (c.inIntl && c.difficulty == DifficultyCode.master)
          BestRecordInput(
            songId: c.songId,
            type: c.type,
            difficulty: c.difficulty,
            achievement: 1005000,
            rawTitle: c.songId,
          ),
    ], region: NetRegion.intl);
    await tester.pumpWidget(withTestProviders(const MaiApp(), db: db));
    await tester.pumpAndSettle();
    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    await tester.pumpAndSettle();

    await tester.tap(tab('歌曲'));
    await tester.pumpAndSettle();
    await selectSongDifficulty(tester, 'EXPERT');
    await selectSongLevel(tester, null);
    await selectSongDifficulty(tester, 'MASTER');
    await tester.enterText(find.byType(TextField), 'l');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('隱藏未遊玩'),
      100,
      scrollable: _scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('隱藏未遊玩'));
    await tester.pumpAndSettle();
    final count = find.textContaining('譜面 ').evaluate().single.widget as Text;
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    final before = tester.state<ScrollableState>(_scrollable).position.pixels;
    expect(before, greaterThan(0));

    await tester.tap(tab('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(tab('歌曲'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(_scrollable).position.pixels, before);
    // 搜尋框在畫面外時不會被建出來（lazy），捲回頂端再檢查。
    await tester.drag(_scrollable, const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'l',
    );
    expect(_pickedLevels(tester), isEmpty);
    expect(_pickedDifficulties(tester), {Difficulty.master});
    await tester.scrollUntilVisible(
      find.text('隱藏未遊玩'),
      100,
      scrollable: _scrollable,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text(count.data!), findsOneWidget);
  });

  testWidgets('重開 app：難度、等級、版本、排序和隱藏未遊玩還在，搜尋不留', (tester) async {
    await _setSize(tester, const Size(400, 900));
    final db = openTestDatabase();
    addTearDown(db.close);
    const v = (id: 3, name: 'BUDDiES PLUS');
    final charts = [
      _c('a', Difficulty.master, '13+', constant: 13.7, version: v),
      _c('b', Difficulty.master, '13+', constant: 13.9, version: v),
      _c('c', Difficulty.expert, '13', constant: 13.0),
    ];
    Future<void> start() async {
      await tester.pumpWidget(
        withTestProviders(
          MaterialApp(
            theme: buildMaiTheme(),
            home: SongsScreen(
              charts: charts,
              records: {'a': BestRecord(chart: charts[0], achievement: 99)},
            ),
          ),
          key: UniqueKey(),
          db: db,
        ),
      );
      await tester.pumpAndSettle();
    }

    await start();
    await selectMaster13Plus(tester);
    await tester.tap(find.byKey(songsVersionPickerKey));
    await tester.pumpAndSettle();
    await tapSheetOption(tester, 'BUDDiES+');
    await tester.tap(find.byKey(songsSortPickerKey));
    await tester.pumpAndSettle();
    await tapSheetOption(tester, '定數低到高');
    await showUnplayed(tester);
    await _search(tester, 'a');
    expect(_rowIds(tester), ['a']);

    await start();
    expect(_pickedDifficulties(tester), {Difficulty.master});
    expect(_pickedLevels(tester), {'13+'});
    expect(find.text('BUDDiES+'), findsOneWidget);
    expect(find.text('定數↑'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(_rowIds(tester), ['a', 'b']);
  });
}
