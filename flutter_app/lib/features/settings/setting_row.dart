import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../widgets/widgets.dart';

/// 設定卡裡的一列（原型 `ui.tsx` 的 `Row`）：左邊名稱、右邊目前的值。
///
/// - 有作用的列：值用強調色、右邊有「›」，點了呼叫 [onTap]。
/// - 沒有 [onTap] 的列：只顯示值，不能點。
/// - [comingSoon] 的列：值用淡色、右邊標「之後」，點了只跳提示，不會做任何事。
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.label, this.value, this.onTap})
    : comingSoon = false;

  /// 還沒做的功能：畫面上看得到，點了顯示「之後加入」。
  const SettingRow.comingSoon({super.key, required this.label, this.value})
    : onTap = null,
      comingSoon = true;

  final String label;

  /// 右邊的值（例如「國際版」「30 分鐘」），null 就不顯示。
  final String? value;
  final VoidCallback? onTap;
  final bool comingSoon;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final tap = comingSoon ? () => _showComingSoon(context) : onTap;
    return Semantics(
      button: tap != null,
      child: InkWell(
        onTap: tap,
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
                            color: comingSoon
                                ? colors.textMuted
                                : onTap == null
                                ? colors.textSecondary
                                : colors.accent,
                          ),
                    ),
                  ),
                if (comingSoon)
                  const Pill(label: '之後')
                else if (onTap != null)
                  Icon(Icons.chevron_right, size: 20, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('「$label」之後加入，現在還不能用。'),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}
