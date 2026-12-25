import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/records_dao.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/play.dart';
import 'package:mai_app/domain/play_detail.dart';
import 'package:mai_app/features/history/play_detail_screen.dart';
import 'package:mai_app/features/history/play_judgement_card.dart';
import 'package:mai_app/features/song_detail/song_detail_screen.dart';
import 'package:mai_app/providers/play_detail_provider.dart';

import '../support/app_overrides.dart';
import '../support/play_detail_fixture.dart';

void main() {
  for (final songId in [null, 'TRUST']) {
    testWidgets('紀錄頁以資料庫 id 開啟單次遊玩（歌曲對應 ${songId != null}）', (tester) async {
      final db = openTestDatabase();
      addTearDown(db.close);
      await fixtureImporter()(db);
      await db.recordsDao.insertPlays([
        PlayInput(
          playedAt: DateTime(2026, 12, 25, 12),
          track: 2,
          songId: songId,
          type: 'std',
          difficulty: 'master',
          rawLevel: '13',
          achievement: 974095,
          rawTitle: '未收錄測試曲',
          dxScore: 490,
          dxScoreMax: 500,
          fc: 'fc',
          fs: 'fsp',
          isNewBest: true,
        ),
      ], region: NetRegion.intl);
      final id = (await db.recordsDao.recentPlays(NetRegion.intl)).single.id;
      final router = createAppRouter(initialLocation: AppRoutes.history);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        withTestProviders(
          MaterialApp.router(routerConfig: router, theme: buildMaiTheme()),
          db: db,
        ),
      );
      await tester.pumpAndSettle();
      final track = find.text('97.4095%');
      await tester.ensureVisible(track);
      await tester.tap(track);
      await tester.pumpAndSettle();

      expect(
        tester.widget<PlayDetailScreen>(find.byType(PlayDetailScreen)).playId,
        id,
      );
      expect(find.text('TRACK 2'), findsOneWidget);
      expect(find.text('NEW RECORD'), findsOneWidget);
      expect(find.text('490/500 (5 ★)'), findsOneWidget);
      expect(find.text('FC'), findsOneWidget);
      expect(find.text('FS+'), findsOneWidget);
      expect(find.text('沒有這次的判定資料'), findsOneWidget);
      expect(find.text('原始'), findsNothing);
      expect(find.text('詳細'), findsNothing);

      final songLink = find.text('查看單曲');
      if (songId == null) {
        expect(songLink, findsNothing);
      } else {
        await tester.tap(songLink);
        await tester.pumpAndSettle();
        expect(find.byType(SongDetailScreen), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
      }
      router.pop();
      await tester.pumpAndSettle();
      expect(track, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('360 px、字級 1.3 時可切換官方與扣分表並完整顯示分數', (tester) async {
    await _pumpCard(tester, examplePlayDetail, 97.4095);
    expect(find.text('CRITICAL\nPERFECT'), findsOneWidget);
    expect(find.text('TOUCH'), findsOneWidget);
    expect(find.text('544/1064'), findsOneWidget);
    expect(find.text('FAST／LATE'), findsOneWidget);
    expect(find.text('371/532'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    for (final text in [
      '486',
      '1-0-1',
      '0-0-0',
      '−0.25%',
      '−0.82%',
      '−1.88%',
      '−0.64%',
      '−0.52%',
      '−0.11%',
      '−0.04%',
      '−0.26%',
      '−1.77%',
      '−3.5905%',
      '−0.9452%',
      '−0.0430%',
      '−2.3523%',
      '−0.2500%',
      'S+ 0.5905%',
      '371/532',
    ]) {
      expect(find.text(text), findsWidgets);
    }
    expect(find.text('Touch'), findsNothing);
    expect(find.text('MAX SYNC'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('544/1064'), findsOneWidget);
    expect(find.text('1-0-1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('無 BREAK 時 Total 仍依 101% 比對官方達成率', (tester) async {
    await _pumpCard(
      tester,
      const PlayDetail(
        tap: NoteJudgements(
          criticalPerfect: 1,
          perfect: 0,
          great: 0,
          good: 0,
          miss: 0,
        ),
      ),
      100,
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('−1.0000%'), findsOneWidget);
    expect(find.text('0.0000%'), findsOneWidget);
    expect(find.text('Break'), findsNothing);
  });

  testWidgets('拆不開 BREAK 時保留合併判定及其他種類', (tester) async {
    await _pumpCard(
      tester,
      PlayDetail(
        breaks: const NoteJudgements(
          criticalPerfect: 8,
          perfect: 1,
          great: 0,
          good: 0,
          miss: 0,
        ),
        touch: examplePlayDetail.tap,
      ),
      195,
    );
    expect(find.text('FAST／LATE'), findsNothing);
    expect(find.text('—'), findsNWidgets(2));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Touch'), findsOneWidget);
    expect(find.text('Break'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('1-0-1'), findsNothing);
    expect(find.text('NEXT RANK'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpCard(
  WidgetTester tester,
  PlayDetail detail,
  double achievement,
) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final play = Play(
    playedAt: DateTime(2026, 12, 25),
    chart: null,
    title: '測試曲',
    achievement: achievement,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [playDetailProvider.overrideWith((ref, id) async => detail)],
      child: MaterialApp(
        theme: buildMaiTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, child) => ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                PlayJudgementCard(
                  play: play,
                  detail: ref.watch(playDetailProvider(1)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
