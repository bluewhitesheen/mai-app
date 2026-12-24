import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../domain/rating_trend.dart';
import '../../widgets/widgets.dart';
import 'rating_trend_chart.dart';

/// Rating 頁最上面的總分卡：DX RATING（右邊「最近 +N · 月/日」）、總分、
/// 舊曲 B35／新曲 B15 小計、Rating 走勢（[RatingTrendSection]）。
///
/// 設計稿的「和官方是否一致」、新曲枠版本名還沒做（T17 有官方 rating 後）。
class RatingTotalCard extends StatelessWidget {
  const RatingTotalCard({
    super.key,
    required this.b50,
    this.trend,
    required this.period,
    required this.onPeriodChanged,
    this.recentChange,
    this.snapshotCount = 0,
  });

  final B50 b50;
  final TrendPeriod period;
  final ValueChanged<TrendPeriod> onPeriodChanged;

  /// 走勢；null 顯示空狀態。
  final RatingTrend? trend;

  /// 「最近 +N」；null 不顯示。
  final RatingChange? recentChange;

  /// 全部快照的數量（空狀態文字用）。
  final int snapshotCount;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      spacing: AppSpacing.sm,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: AppSpacing.sm,
          children: [
            Flexible(
              child: Text(
                'DX RATING',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: colors.accent,
                ),
              ),
            ),
            if (recentChange case final change?)
              Flexible(
                child: Pill(
                  label:
                      '最近 ${formatSignedDelta(change.delta)} · '
                      '${formatMonthDay(change.at)}',
                  tone: change.delta > 0 ? PillTone.positive : PillTone.normal,
                ),
              ),
          ],
        ),
        Text(
          '${b50.total}',
          maxLines: 1,
          style: AppText.number.copyWith(
            fontSize: 48,
            fontWeight: FontWeight.w800,
            height: 54 / 48,
            color: colors.text,
          ),
        ),
        Text(
          '舊曲 B35 ${b50.oldTotal}　·　新曲 B15 ${b50.newTotal}',
          style: AppText.small
              .merge(AppText.number)
              .copyWith(color: colors.textSecondary),
        ),
        RatingTrendSection(
          trend: trend,
          period: period,
          onPeriodChanged: onPeriodChanged,
          snapshotCount: snapshotCount,
        ),
      ],
    );
  }
}
