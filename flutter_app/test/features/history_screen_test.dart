import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/history.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/play.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/history/play_day_card.dart';
import 'package:mai_app/features/home/latest_play_day_card.dart';
import 'package:mai_app/providers/user_data_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/mock_data.dart' as mock;
import '../support/mock_screens.dart';

Widget _wrap(Widget child, {double textScale = 1.0}) => ProviderScope(
  overrides: testAppOverrides(),
  child: MaterialApp(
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
    .descendant(
      of: find.byType(HistoryScreen),
      matching: find.byType(Scrollable),
    )
    .first;

Future<List<DateTime>> _scrollToEnd(WidgetTester tester) async {
  final seen = <DateTime>{};
  for (var i = 0; i < 40; i++) {
    seen.addAll(
      tester
          .widgetList<PlayDayCard>(find.byType(PlayDayCard))
          .map((card) => card.day.date),
    );
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
  return seen.toList();
}

Finder _inside(Finder parent, Finder child) =>
    find.descendant(of: parent, matching: child);

void main() {
  final now = DateTime.now();
  final days = groupPlayDays(mock.plays, startHour: 0);
  final summary = summarizeHistory(days, now: now, startHour: 0);

  testWidgets('紀錄頁顯示近 7 天統計和官方筆數說明', (tester) async {
    await tester.pumpWidget(_wrap(mockHistoryScreen(now: now)));
    await tester.pumpAndSettle();

    expect(find.text('紀錄'), findsOneWidget);
    final card = find.byType(AppCard).first;
    for (final text in [
      '近 7 天',
      '${summary.recentDays} 天',
      '${summary.recentSongs} 首 · ${summary.recentPlays} 次',
      '${summary.recentCredits} 道',
      '官方只提供最近 50 筆，要定期同步才會完整。',
    ]) {
      expect(_inside(card, find.text(text)), findsOneWidget);
    }
    expect(summary.recentDays, lessThan(days.length));
    expect(tester.takeException(), isNull);
  });

  testWidgets('近 7 天沒有遊玩時統計全是 0', (tester) async {
    await tester.pumpWidget(
      _wrap(mockHistoryScreen(now: now.add(const Duration(days: 30)))),
    );
    await tester.pumpAndSettle();
    final card = find.byType(AppCard).first;
    for (final text in ['0 天', '0 道', '0 首 · 0 次']) {
      expect(_inside(card, find.text(text)), findsOneWidget);
    }
  });

  testWidgets('收合跨道取最新三筆，保留整道時間、封面與新紀錄標記', (tester) async {
    await _setSize(tester, const Size(360, 640));
    final start = DateTime(2026, 12, 25, 12, 14);
    const longTitle = '這是一首曲名很長很長很長很長很長很長的測試曲';
    Play play(int minutes, int track, String title, {bool best = false}) =>
        Play(
          playedAt: start.add(Duration(minutes: minutes)),
          title: title,
          chart: mock.charts.first,
          imageName: 'fake-cover.png',
          achievement: best ? 100.5000 : 98.0000,
          track: track,
          isNewBest: best,
        );
    final data = UserData(
      region: mockUserData().region,
      hasRecords: false,
      player: null,
      charts: const [],
      bestRecords: const [],
      ratingSnapshots: const [],
      plays: [
        play(0, 1, '最早', best: true),
        play(4, 2, '較早'),
        play(11, 3, longTitle, best: true),
        play(15, 1, '最新一道的第一首'),
        play(19, 0, '未知編號'),
      ],
    );
    await tester.pumpWidget(
      _wrap(HistoryScreen(now: start, data: data), textScale: 1.3),
    );
    await tester.pumpAndSettle();

    final card = find.byType(PlayDayCard);
    final jackets = _inside(card, find.byType(Jacket));
    List<String> titles() =>
        tester.widgetList<Jacket>(jackets).map((j) => j.title).toList();
    expect(titles(), ['最新一道的第一首', '未知編號', longTitle]);
    for (final text in [
      '12/25（五）',
      '2 道',
      '新紀錄 2',
      '12:14 – 12:25',
      '12:29 – 12:33',
      '01',
      '03',
    ]) {
      expect(_inside(card, find.text(text)), findsOneWidget);
    }
    final unknownTrack = tester.widget<Visibility>(
      find
          .ancestor(of: find.text('00'), matching: find.byType(Visibility))
          .first,
    );
    expect(unknownTrack.visible, isFalse);
    final arrow = find.byIcon(Icons.arrow_upward);
    expect(arrow, findsOneWidget);
    final rateText = find.text('100.5000%');
    final rate = tester.widget<Text>(rateText);
    expect(
      tester.renderObject<RenderParagraph>(rateText).didExceedMaxLines,
      isFalse,
    );
    expect(rate.style!.color, tester.widget<Icon>(arrow).color);
    expect(
      tester.widget<Text>(find.text(longTitle)).overflow,
      TextOverflow.ellipsis,
    );
    expect(tester.widget<Jacket>(jackets.first).size, 40);
    expect(tester.widget<Jacket>(jackets.first).imageName, 'fake-cover.png');

    final toggle = find.text('顯示全部 5 次');
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.widgetWithText(TextButton, '顯示全部 5 次')).height,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(titles(), ['最新一道的第一首', '未知編號', '最早', '較早', longTitle]);
    expect(find.byIcon(Icons.arrow_upward), findsNWidgets(2));

    final collapse = find.text('收起');
    await tester.ensureVisible(collapse);
    await tester.pumpAndSettle();
    await tester.tap(collapse);
    await tester.pumpAndSettle();
    expect(titles(), ['最新一道的第一首', '未知編號', longTitle]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('三筆以內全顯示，單首的小標只有一個時間', (tester) async {
    final time = DateTime(2026, 12, 25, 12, 14);
    final day = groupPlayDays([
      Play(playedAt: time, chart: null, title: '測試曲', achievement: 99),
    ], startHour: 0).single;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: PlayDayCard(day: day, onToggle: () {}),
        ),
      ),
    );
    expect(find.text('測試曲'), findsOneWidget);
    expect(find.textContaining('12:14'), findsOneWidget);
    expect(find.text('12:14'), findsOneWidget);
    expect(find.textContaining('新紀錄'), findsNothing);
    expect(find.textContaining('顯示全部'), findsNothing);
  });

  testWidgets('首頁最近遊玩顯示日期、相對日期、去重首數與道數', (tester) async {
    await _setSize(tester, const Size(360, 640));
    final date = DateTime(2026, 12, 25);
    final day = groupPlayDays([
      for (var i = 0; i < 2; i++)
        Play(
          playedAt: date.add(Duration(hours: 12, minutes: i)),
          chart: mock.charts.first,
          achievement: 99,
          track: 1,
        ),
    ], startHour: 0).single;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: LatestPlayDayCard(
            day: day,
            now: DateTime(2026, 12, 26),
            onTap: () {},
          ),
        ),
        textScale: 1.3,
      ),
    );
    for (final text in ['12/25（五）', '昨天', '1 首 · 2 次', '2 道']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.textContaining('12:0'), findsNothing);
    expect(find.textContaining('分'), findsNothing);
    expect(find.textContaining('新紀錄'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宴遊玩紀錄顯示等級和合計達成率，不溢出', (tester) async {
    await _setSize(tester, const Size(360, 640));
    const chart = Chart(
      id: '宴',
      title: '測試宴譜面',
      type: ChartType.utage,
      difficulty: Difficulty.utage,
      level: '13+?',
      constant: null,
      isNew: false,
      isBuddy: true,
    );
    final day = groupPlayDays([
      Play(
        playedAt: now,
        chart: chart,
        track: 4,
        achievement: 197.5,
        isNewBest: true,
      ),
    ], startHour: 4).single;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: PlayDayCard(day: day, expanded: true),
          ),
        ),
        textScale: 1.3,
      ),
    );
    expect(find.text('197.5000%'), findsOneWidget);
    expect(find.text('宴 13+?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360 寬、字級 $scale 倍捲動不溢出，展開狀態可保留', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(
        _wrap(mockHistoryScreen(now: now), textScale: scale),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlayDayCard).evaluate().length, lessThan(days.length));
      final first = tester.widget<PlayDayCard>(find.byType(PlayDayCard).first);
      expect(first.day.date, days.first.date);
      final firstKey = find.byKey(ValueKey(first.day.date));
      final toggle = _inside(
        firstKey,
        find.text('顯示全部 ${first.day.playCount} 次'),
      );
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(await _scrollToEnd(tester), days.map((day) => day.date).toList());
      expect(firstKey, findsNothing);
      tester.state<ScrollableState>(_scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PlayDayCard>(_inside(firstKey, find.byType(PlayDayCard)))
            .expanded,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
