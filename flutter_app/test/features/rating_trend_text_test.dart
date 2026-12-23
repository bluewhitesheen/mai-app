import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/mock.dart' as mock;
import 'package:mai_app/features/rating/rating_total_card.dart';

import '../support/real_fonts.dart';
import '../support/app_overrides.dart';
import '../support/mock_screens.dart';

/// 總分卡的「最近 +N · 月/日」、「近 90 天 +N」、月份會不會被截斷。
/// 用真的 Roboto 排版，寬度才接近手機上的樣子（中文字寬度不準）。

Widget _wrap(Widget child, {double scale = 1.0}) => withTestProviders(
  MaterialApp(
    theme: buildMaiTheme(),
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: c!,
    ),
    home: child,
  ),
);

void main() {
  setUpAll(loadRoboto);

  final now = DateTime(2026, 12, 22, 15);
  final snapshots = mock.buildMockRatingSnapshots(now);

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍：走勢的文字都完整、在卡片裡', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          mockRatingScreen(snapshots: snapshots, now: now),
          scale: scale,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final card = find.byType(RatingTotalCard);
      final cardRect = tester.getRect(card);
      for (final text in [
        '最近 +2 · 12/22',
        '近 90 天 +68',
        'Rating 走勢',
        '10月',
        '11月',
        '12月',
      ]) {
        final f = find.descendant(of: card, matching: find.text(text));
        expect(f, findsOneWidget, reason: text);
        expect(
          tester.renderObject<RenderParagraph>(f).didExceedMaxLines,
          isFalse,
          reason: text,
        );
        final rect = tester.getRect(f);
        expect(rect.left, greaterThanOrEqualTo(cardRect.left), reason: text);
        expect(rect.right, lessThanOrEqualTo(cardRect.right), reason: text);
        expect(rect.bottom, lessThanOrEqualTo(cardRect.bottom), reason: text);
      }
    });
  }
}
