import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/db/user_dao.dart';
import 'package:mai_app/domain/dates.dart';
import 'package:mai_app/domain/heatmap.dart';
import 'package:mai_app/domain/play_settings.dart';
import 'package:mai_app/domain/sessions.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/history/session_card.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/home/latest_session_card.dart';
import 'package:mai_app/providers/play_settings_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';

Play _play(DateTime time) =>
    Play(playedAt: time, chart: null, title: '測試曲', achievement: 99);

void main() {
  test('四點換日，跨月、跨年與午夜都按日曆歸日', () {
    final before = DateTime(2026, 1, 1, 3, 59);
    final after = DateTime(2026, 1, 1, 4);
    final prev = DateTime(2025, 12, 31);
    final times = [
      DateTime(2025, 12, 31, 23, 59),
      DateTime(2026),
      before,
      after,
    ];
    expect(playDay(DateTime(2024, 3, 1), 4), DateTime(2024, 2, 29));
    for (final time in times) {
      expect(playDay(time, 0), dateOnly(time));
    }
    final plays = times.map(_play).toList();
    expect(dailyPlayCounts(plays, startHour: 4), {prev: 3, DateTime(2026): 1});
    final map = buildHeatmap(plays, today: before, startHour: 4);
    expect(map.todayCount, 3);
    expect(map.levels.last[prev.weekday], 1);
    expect(map.levels.last[after.weekday], -1);
    expect(buildHeatmap(plays, today: after, startHour: 4).todayCount, 1);
  });

  test('剛好達到分場間隔仍同場，多一秒另開一場', () {
    for (final gap in PlaySettings.gaps) {
      final start = DateTime(2026, 1, 1, 3, 59);
      final end = start.add(Duration(minutes: gap));
      final sessions = splitSessions([
        _play(start),
        _play(end),
        _play(end.add(Duration(minutes: gap, seconds: 1))),
      ], gapMinutes: gap);
      expect(sessions.map((s) => s.plays.length), [1, 2]);
    }
  });

  test('重建容器會等設定讀完，壞值各自回到預設', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    ProviderContainer open() =>
        ProviderContainer.test(overrides: testAppOverrides(db: db));
    final c = open();
    final defaults = await c.read(playSettingsProvider.future);
    expect((defaults.startHour, defaults.gapMinutes), (0, 30));
    final notifier = c.read(playSettingsProvider.notifier);
    await notifier.select(startHour: 4);
    await notifier.select(gapMinutes: 90);
    final restored = open();
    expect(restored.read(playSettingsProvider).value, isNull);
    final saved = await restored.read(playSettingsProvider.future);
    expect((saved.startHour, saved.gapMinutes), (4, 90));
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: SettingKey.startHour, value: '7'),
        );
    final partial = await db.userDao.savedPlaySettings();
    expect((partial.startHour, partial.gapMinutes), (0, 90));
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: SettingKey.gapMinutes, value: '壞值'),
        );
    expect((await db.userDao.savedPlaySettings()).gapMinutes, 30);
  });

  testWidgets('已開啟的首頁與紀錄頁一起更新，跨換日仍以開始時間歸場', (tester) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 1, 1, 5);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(),
          regionUserDataProvider.overrideWith(
            (ref, region) => UserData(
              region: region,
              hasRecords: true,
              player: null,
              charts: const [],
              bestRecords: const [],
              plays: [
                _play(DateTime(2026, 1, 1, 3, 40)),
                _play(DateTime(2026, 1, 1, 4)),
              ],
              ratingSnapshots: const [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildMaiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Column(
            children: [
              Expanded(child: HomeScreen(now: now)),
              Expanded(child: HistoryScreen(now: now)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('今日 2 首', findRichText: true), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
    expect(find.byType(SessionCard), findsOneWidget);
    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).read(playSettingsProvider.notifier);
    await notifier.select(startHour: 4);
    await tester.pumpAndSettle();
    expect(find.textContaining('今日 1 首', findRichText: true), findsOneWidget);
    expect(find.text('昨天'), findsOneWidget);
    expect(find.text('12/31（三）'), findsOneWidget);
    expect(find.text('03:40 – 04:00 · 20 分'), findsOneWidget);
    await notifier.select(gapMinutes: 15);
    await tester.pumpAndSettle();
    expect(find.byType(SessionCard), findsNWidgets(2));
    expect(find.text('今天'), findsOneWidget);
    expect(
      tester
          .widget<LatestSessionCard>(find.byType(LatestSessionCard))
          .session
          .plays,
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });
}
