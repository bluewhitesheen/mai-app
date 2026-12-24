import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/history.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/sessions.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/history/session_card.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/mock_data.dart' as mock;
import '../support/mock_screens.dart';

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
    .descendant(
      of: find.byType(HistoryScreen),
      matching: find.byType(Scrollable),
    )
    .first;

/// 一路捲到底，邊捲邊收集看過的場次 id，並讓 framework 回報溢出之類的錯誤。
Future<List<String>> _scrollToEnd(WidgetTester tester) async {
  final seen = <String>[];
  void collect() {
    for (final c in tester.widgetList<SessionCard>(find.byType(SessionCard))) {
      if (!seen.contains(c.session.id)) seen.add(c.session.id);
    }
  }

  collect();
  for (var i = 0; i < 40; i++) {
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    collect();
  }
  return seen;
}

void main() {
  final now = DateTime.now();
  final sessions = splitSessions(mock.plays);
  final summary = summarizeHistory(sessions, now: now);

  test('假資料有場次，近 7 天和總場次不同（測試才有意義）', () {
    expect(sessions.length, greaterThan(5));
    expect(summary.recentSessions, lessThan(summary.totalSessions));
  });

  testWidgets('渲染：標題、近 7 天統計卡的數字和 domain 一致', (tester) async {
    await tester.pumpWidget(_wrap(mockHistoryScreen(now: now)));
    await tester.pumpAndSettle();

    expect(find.text('紀錄'), findsOneWidget);
    final card = find.byType(AppCard).first;
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));
    expect(inCard('近 7 天'), findsOneWidget);
    expect(inCard('${summary.recentSessions} 場'), findsOneWidget);
    expect(inCard('遊玩'), findsOneWidget);
    expect(inCard('${summary.recentPlays} 首'), findsOneWidget);
    expect(inCard('總場次'), findsOneWidget);
    expect(inCard('${summary.totalSessions}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('近 7 天統計用 now 算：往後推 30 天就變 0', (tester) async {
    await tester.pumpWidget(
      _wrap(mockHistoryScreen(now: now.add(const Duration(days: 30)))),
    );
    await tester.pumpAndSettle();
    final card = find.byType(AppCard).first;
    expect(
      find.descendant(of: card, matching: find.text('0 場')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('0 首')),
      findsOneWidget,
    );
  });

  testWidgets('場次清單：數量和順序和 splitSessions 一致（新的在前）', (tester) async {
    await _setSize(tester, const Size(400, 800));
    await tester.pumpWidget(_wrap(mockHistoryScreen(now: now)));
    await tester.pumpAndSettle();
    final ids = await _scrollToEnd(tester);
    expect(ids, [for (final s in sessions) s.id]);
  });

  testWidgets('場次卡：日期、時間、首數、新紀錄、前 3 個新紀錄', (tester) async {
    await tester.pumpWidget(_wrap(mockHistoryScreen(now: now)));
    await tester.pumpAndSettle();
    final first = sessions.first;
    final card = find.byType(SessionCard).first;
    expect(tester.widget<SessionCard>(card).session.id, first.id);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));

    expect(inCard(sessionDateLabel(first.start)), findsOneWidget);
    expect(
      inCard(
        '${hhmm(first.start)} – ${hhmm(first.end)} · ${first.durationMinutes} 分',
      ),
      findsOneWidget,
    );
    expect(inCard('${first.plays.length} 首'), findsOneWidget);
    final best = newBestPlays(first);
    expect(
      inCard('新紀錄 ${best.length}'),
      best.isEmpty ? findsNothing : findsOneWidget,
    );
    for (final p in best.take(3)) {
      expect(
        find.descendant(
          of: card,
          matching: find.text('${p.achievement.toStringAsFixed(4)}%'),
        ),
        findsWidgets,
      );
    }
  });

  testWidgets('新紀錄超過 3 個時只列 3 個；沒有新紀錄就不顯示新紀錄', (tester) async {
    final t = DateTime(2026, 12, 20, 20);
    final chart = mock.charts.first;
    Play play(int i, bool best) => Play(
      playedAt: t.add(Duration(minutes: i * 5)),
      chart: chart,
      achievement: 97 + i / 10,
      isNewBest: best,
    );
    final many = splitSessions([for (var i = 0; i < 5; i++) play(i, true)]);
    final none = splitSessions([play(0, false), play(1, false)]);
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Column(
            children: [
              SessionCard(session: many.single),
              SessionCard(session: none.single),
            ],
          ),
        ),
      ),
    );
    final manyCard = find.byType(SessionCard).first;
    expect(
      find.descendant(of: manyCard, matching: find.text(chart.title)),
      findsNWidgets(3),
    );
    expect(
      find.descendant(of: manyCard, matching: find.text('新紀錄 5')),
      findsOneWidget,
    );
    final noneCard = find.byType(SessionCard).last;
    expect(
      find.descendant(of: noneCard, matching: find.textContaining('新紀錄')),
      findsNothing,
    );
    expect(
      find.descendant(of: noneCard, matching: find.text(chart.title)),
      findsNothing,
    );
  });

  testWidgets('宴遊玩紀錄顯示等級和合計達成率，不溢出', (tester) async {
    await _setSize(tester, const Size(360, 640));
    const chart = Chart(
      id: '宴',
      title: '[協]ラグトレイン',
      type: ChartType.utage,
      difficulty: Difficulty.utage,
      level: '13+?',
      constant: null,
      isNew: false,
      isBuddy: true,
    );
    final session = splitSessions([
      Play(playedAt: now, chart: chart, achievement: 197.5, isNewBest: true),
    ]).single;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: SessionCard(
              session: session,
              region: null,
              startHour: 4,
              expanded: true,
            ),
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
    testWidgets('360x640、字級 $scale 倍不溢出（捲到底）', (tester) async {
      await _setSize(tester, const Size(360, 640));
      await tester.pumpWidget(
        _wrap(mockHistoryScreen(now: now), textScale: scale),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // 展開一場，每一首都列出來
      final toggle = find.textContaining('顯示全部').first;
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final ids = await _scrollToEnd(tester);
      expect(ids, hasLength(sessions.length));
    });
  }
}
