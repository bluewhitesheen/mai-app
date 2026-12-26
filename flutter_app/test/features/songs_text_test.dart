import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/song_list.dart';
import 'package:mai_app/features/songs/rank_distribution_card.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/real_fonts.dart';
import '../support/song_filters.dart';

/// 評價分布卡的圖例（`SSS+ 1234`、`未遊玩 380`）和標題列會不會被截斷。
/// 用真的 Roboto 排版，寬度才接近手機上的樣子（中文字 Roboto 沒有、寬度
/// 不準，所以用 4 位數讓英數字部分夠寬）。

Widget _card(RankDistribution d, {required String title, double scale = 1.0}) =>
    MaterialApp(
      theme: buildMaiTheme(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      // 和歌曲頁一樣：左右各 20 的頁面 padding 裡放一張卡。
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [RankDistributionCard(title: title, distribution: d)],
        ),
      ),
    );

/// [within] 裡每段文字都完整：沒有超過行數、沒被裁、沒超出範圍。
void _expectAllTextComplete(
  WidgetTester tester,
  String reason, {
  Finder? within,
}) {
  final card = within ?? find.byType(RankDistributionCard);
  final cardRect = tester.getRect(card);
  final texts = find.descendant(of: card, matching: find.byType(RichText));
  expect(texts, findsWidgets);
  for (final e in texts.evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    final text = p.text.toPlainText();
    expect(p.didExceedMaxLines, isFalse, reason: '$reason：$text');
    // 單行放不下時 TextOverflow.clip／fade 也算截斷：量出來的寬度要放得下。
    final painter = TextPainter(
      text: p.text,
      textDirection: TextDirection.ltr,
      textScaler: p.textScaler,
      maxLines: 1,
    )..layout();
    final fitsOneLine = painter.width <= p.size.width + 0.01;
    painter.dispose();
    final multiLine =
        p.size.height >
        p.getFullHeightForCaret(const TextPosition(offset: 0)) * 1.5;
    expect(fitsOneLine || multiLine, isTrue, reason: '$reason：$text');
    final rect = tester.getRect(find.byWidget(e.widget));
    // 沒被 FittedBox 縮小（縮小是量錯寬度時的保險，正常不該發生）。
    expect(rect.width, closeTo(p.size.width, 0.01), reason: '$reason：$text');
    expect(
      rect.right,
      lessThanOrEqualTo(cardRect.right + 0.01),
      reason: '$reason：$text',
    );
  }
}

void main() {
  setUpAll(loadRoboto);

  final big = RankDistribution([
    1234,
    2345,
    3456,
    4567,
    5678,
    6789,
    7890,
    8888,
  ]);

  for (final scale in [1.0, 1.3]) {
    testWidgets('字級 $scale 倍、寬 300～420：4 位數圖例和標題都完整', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      for (var width = 300.0; width <= 420; width += 3) {
        tester.view.physicalSize = Size(width, 800);
        await tester.pumpWidget(
          _card(big, title: '14+ · Re:MASTER', scale: scale),
        );
        expect(tester.takeException(), isNull, reason: 'width $width');
        _expectAllTextComplete(tester, 'width $width');
      }
    });
  }

  testWidgets('未遊玩 380：數字完整', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    final d = RankDistribution([0, 0, 0, 0, 0, 0, 0, 380]);
    await tester.pumpWidget(_card(d, title: '13+ · MASTER'));
    expect(find.text('未遊玩 380', findRichText: true), findsOneWidget);
    expect(find.text('遊玩 0 / 380'), findsOneWidget);
    _expectAllTextComplete(tester, '380');
  });

  // 歌曲頁整頁：大數字（4 位數）、最長的難度名稱和等級。
  for (final scale in [1.0, 1.3]) {
    testWidgets('歌曲頁 360x640、字級 $scale 倍：Re:MASTER 14+ 4 位數不截斷', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final charts = [
        for (var i = 0; i < 2345; i++)
          Chart(
            id: 'r$i',
            title: 'Song $i',
            type: ChartType.dx,
            difficulty: Difficulty.reMaster,
            constant: 14.7,
            isNew: false,
          ),
      ];
      final records = {
        for (final c in charts.take(1234))
          c.id: BestRecord(chart: c, achievement: 100.6),
      };
      await tester.pumpWidget(
        withTestProviders(
          MaterialApp(
            theme: buildMaiTheme(),
            builder: (context, c) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: c!,
            ),
            home: SongsScreen(charts: charts, records: records),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await selectSongDifficulty(tester, 'Re:MASTER');
      await selectSongLevel(tester, '14+');
      expect(tester.takeException(), isNull);

      expect(find.text('14+ · Re:MASTER'), findsOneWidget);
      expect(find.text('遊玩 1234 / 2345'), findsOneWidget);
      expect(find.text('SSS+ 1234', findRichText: true), findsOneWidget);
      _expectAllTextComplete(tester, 'scale $scale');
      // 四個按鈕擠在同一列：預設字級放得下，字放大時允許縮小。
      for (final key in [
        if (scale == 1.0) ...[songsDifficultyPickerKey, songsLevelPickerKey],
      ]) {
        _expectAllTextComplete(
          tester,
          'scale $scale $key',
          within: find.byKey(key),
        );
      }
      expect(
        find.descendant(
          of: find.byKey(songsDifficultyPickerKey),
          matching: find.text('Re:M'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(songsLevelPickerKey),
          matching: find.text('14+'),
        ),
        findsOneWidget,
      );
      expect(find.text('譜面 1234 個'), findsOneWidget);
      expect(find.byType(MultiOptionPicker<Difficulty>), findsOneWidget);
    });
  }
}
