import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../widgets/widgets.dart';

/// Rating 頁最上面的總分卡：DX RATING、總分、舊曲 B35／新曲 B15 小計。
///
/// 設計稿的「最近 +N」、和官方是否一致、走勢圖都要 rating snapshot，
/// 等 T17／T19；先跟原型一樣留一行說明。
class RatingTotalCard extends StatelessWidget {
  const RatingTotalCard({super.key, required this.b50});

  final B50 b50;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      spacing: AppSpacing.sm,
      children: [
        Text(
          'DX RATING',
          style: AppText.small.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: colors.accent,
          ),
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
        Text(
          'Rating 走勢圖之後加入（需要同步紀錄）',
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}
