import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 清單位置的說明：資料載入中（[loading] 為 true 時上面轉圈）、讀不到資料。
class LoadingHint extends StatelessWidget {
  const LoadingHint({super.key, required this.loading, required this.text});

  final bool loading;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        spacing: AppSpacing.md,
        children: [
          if (loading)
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.textMuted,
              ),
            ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
