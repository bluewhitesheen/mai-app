import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// 設定卡裡的一列（原型 `ui.tsx` 的 `Row`）：左邊名稱、右邊目前的值。
///
/// - 有作用的列：值用強調色、右邊有「›」，點了呼叫 [onTap]。
/// - 沒有 [onTap] 的列：只顯示值，不能點。
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.label, this.value, this.onTap});

  final String label;

  /// 右邊的值（例如「國際版」「30 分鐘」），null 就不顯示。
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              spacing: AppSpacing.sm,
              children: [
                // 名稱拿剩下的寬度，太長就換行。
                Expanded(
                  child: Text(
                    label,
                    style: AppText.body.copyWith(color: colors.text),
                  ),
                ),
                // 值靠右、照自己的寬度，最多 40%，再長就「…」。
                if (value case final value?)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.4,
                    ),
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: AppText.small
                          .merge(AppText.number)
                          .copyWith(
                            color: onTap == null
                                ? colors.textSecondary
                                : colors.accent,
                          ),
                    ),
                  ),
                if (onTap != null)
                  Icon(Icons.chevron_right, size: 20, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
