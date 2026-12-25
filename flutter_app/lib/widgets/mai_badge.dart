import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 實心小徽章（原型 `ui.tsx` 的 `Badge`），例如 DX/STD、「MAS 13.9」。
///
/// 底色由呼叫端從 [MaiColors] 拿（`chartType()`、`difficulty()`），字固定用
/// `onBadge`。取名 MaiBadge 是為了不和 Material 的 `Badge` 撞名。
class MaiBadge extends StatelessWidget {
  const MaiBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 1,
        ),
        child: Text(
          label,
          maxLines: 1,
          style: AppText.number.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: colors.onBadge,
          ),
        ),
      ),
    );
  }
}
