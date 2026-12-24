import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/most_played.dart';
import 'package:mai_app/domain/play_stats.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/history/most_played_screen.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/play_stats_provider.dart';
import 'package:mai_app/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

Chart _chart(
  String id, {
  String? song,
  ChartType type = ChartType.dx,
  Difficulty difficulty = Difficulty.master,
}) => Chart(
  id: id,
  songId: song ?? id,
  title: '測試用的很長很長很長很長的曲名$id',
  type: type,
  difficulty: difficulty,
  constant: 13.5,
  isNew: false,
);

PlayStats _stats(int count, int day) => PlayStats(
  playCount: count,
  lastPlayedAt: DateTime.utc(2026, 12, day, 23),
  fetchedAt: DateTime.utc(2026, 12, 31),
);

final _charts = [
  _chart('b', song: 'x', type: ChartType.std),
  _chart('a', song: 'x', difficulty: Difficulty.expert),
  _chart('c'),
  _chart('d'),
  _chart('e'),
  _chart('z'),
];
final _counts = {
  'b': _stats(3, 20),
  'a': _stats(5, 10),
  'c': _stats(5, 11),
  'd': _stats(5, 11),
  'e': _stats(8, 19),
  'z': _stats(0, 21),
  'missing': _stats(90, 1),
};

class _FakeStats extends PlayStatsNotifier {
  _FakeStats(this.counts) : super(NetRegion.jp);
  final Map<String, PlayStats>? counts;
  @override
  Future<RegionPlayStats> build() async => RegionPlayStats(
    charts: counts ?? (throw StateError('讀取失敗')),
    fetchedAt: const {},
  );
}

Future<void> _pump(
  WidgetTester tester,
  Map<String, PlayStats>? counts, {
  List<Chart>? charts,
}) async {
  tester.view.physicalSize = const Size(320, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const MostPlayedScreen()),
      GoRoute(path: AppRoutes.playStats, builder: (_, _) => const Text('補抓頁')),
      GoRoute(path: AppRoutes.song, builder: (_, s) => Text(s.uri.toString())),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        viewedRegionProvider.overrideWithValue(NetRegion.jp),
        regionChartsProvider(NetRegion.jp)
            .overrideWith((_) async => charts ?? _charts),
        playStatsProvider(NetRegion.jp).overrideWith(() => _FakeStats(counts)),
      ],
      child: MaterialApp.router(
        theme: buildMaiTheme(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
      ),
    ),
  );
  expect(find.text('載入遊玩次數…'), findsOneWidget);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('最常玩只顯示一個宴徽章，另標 Buddy', (tester) async {
    await _pump(
      tester,
      _counts,
      charts: const [
        Chart(
          id: 'e',
          songId: 'e',
          title: '[協]ラグトレイン',
          type: ChartType.utage,
          difficulty: Difficulty.utage,
          level: '13?',
          constant: null,
          isNew: false,
          isBuddy: true,
        ),
      ],
    );
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    expect(find.text('宴 13?'), findsOneWidget);
    expect(find.text('宴'), findsNothing);
    expect(find.text('Buddy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('按次數、時間、譜面 id 排序，同歌跨類型與難度加總，略過未知譜面', () {
    for (final catalog in [_charts, _charts.reversed]) {
      final result = mostPlayed(catalog, _counts);
      expect(result.total, 26);
      expect(result.chartCount, 6);
      expect(result.charts.map((e) => e.chart.id), ['e', 'c', 'd', 'a', 'b']);
      expect(result.songs.map((e) => e.chart.id), ['a', 'e', 'c', 'd']);
      expect(result.songs.first.count, 8);
      expect(result.songs.first.lastPlayedAt, _counts['b']!.lastPlayedAt);
    }
  });
  testWidgets('320 寬、1.3 倍字級切換歌曲，開啟日版代表譜面', (tester) async {
    await _pump(tester, _counts);
    expect(find.text('共 26 次 · 6 張譜面已有資料'), findsOneWidget);
    ChartRow first() => tester.widget<ChartRow>(find.byType(ChartRow).first);
    expect(first().chart.id, 'e');
    await tester.tap(find.text('歌曲'));
    await tester.pumpAndSettle();
    expect(first().chart.id, 'a');
    expect(first().detail, dateLabel(_counts['b']!.lastPlayedAt));
    expect(first().value, '8 次');
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(ChartRow).first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        AppRoutes.songFor(
          region: NetRegion.jp,
          songId: 'x',
          type: ChartType.dx,
          difficulty: Difficulty.expert,
        ),
      ),
      findsOneWidget,
    );
  });
  testWidgets('空清單可以前往補抓', (tester) async {
    await _pump(tester, {});
    expect(find.text('還沒有遊玩次數資料'), findsOneWidget);
    await tester.tap(find.text('補抓遊玩次數'));
    await tester.pumpAndSettle();
    expect(find.text('補抓頁'), findsOneWidget);
  });
  testWidgets('讀取失敗', (tester) async {
    await _pump(tester, null);
    expect(find.textContaining('讀取遊玩次數失敗'), findsOneWidget);
  });
  testWidgets('千列延遲建立，窄螢幕大字級顯示四位數名次', (tester) async {
    final charts = List.generate(1000, (i) => _chart('$i'));
    await _pump(tester, {
      for (final c in charts) c.id: _stats(1234, 20),
    }, charts: charts);
    expect(find.byType(ChartRow).evaluate().length, lessThan(30));
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    for (var i = 0; i < 5 && find.text('1000').evaluate().isEmpty; i++) {
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(find.text('1000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
