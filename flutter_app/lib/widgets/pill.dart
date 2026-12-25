import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

enum PillTone {
  /// surfaceAlt 底、次要文字色
  normal,

  /// 綠底綠字（例如「新紀錄 3」）
  positive,
}

/// 小標籤（原型 `ui.tsx` 的 `Pill`），例如稱號、段位、「12 首」。
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.tone = PillTone.normal});

  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final positive = tone == PillTone.positive;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: positive ? colors.positiveBg : colors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.small
              .merge(AppText.number)
              .copyWith(
                color: positive ? colors.positive : colors.textSecondary,
              ),
        ),
      ),
    );
  }
}
