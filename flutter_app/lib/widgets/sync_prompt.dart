import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_card.dart';

/// 沒同步過成績時的空狀態卡：說明現在看的是哪一區、按「去同步」開同步頁。
class SyncPrompt extends StatelessWidget {
  const SyncPrompt({
    super.key,
    required this.regionLabel,
    required this.message,
    required this.onSync,
  });

  /// `國際版`／`日版`
  final String regionLabel;

  /// 同步後這一頁會顯示什麼。
  final String message;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      children: [
        Text(
          '還沒有$regionLabel的成績',
          style: AppText.heading.copyWith(color: colors.text),
        ),
        Text(
          message,
          style: AppText.small.copyWith(color: colors.textSecondary),
        ),
        FilledButton.icon(
          onPressed: onSync,
          icon: const Icon(Icons.sync),
          label: const Text('去同步'),
        ),
      ],
    );
  }
}
