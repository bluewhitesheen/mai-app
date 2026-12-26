import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 分頁標題列右側的文字按鈕，例如「成績圖」「組成圖」。
class TitleButton extends StatelessWidget {
  const TitleButton({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.accent,
          side: BorderSide(color: colors.accent),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        ),
        child: Text(
          label,
          style: AppText.small.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
