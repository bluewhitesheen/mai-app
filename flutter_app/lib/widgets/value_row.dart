import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 左邊名稱、右邊數字或短字的一列（同步頁的 Rating 核對、匯入頁）。
/// 一行放不下時，[value] 換到下一行。
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;

  /// [value] 的顏色；沒給是一般文字色。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [
          Text(
            label,
            style: AppText.small.copyWith(color: colors.textSecondary),
          ),
          Text(
            value,
            style: AppText.heading
                .merge(AppText.number)
                .copyWith(color: color ?? colors.text),
          ),
        ],
      ),
    );
  }
}
