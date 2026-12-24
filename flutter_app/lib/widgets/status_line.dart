import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// 圖示加一段說明，太長會換行。[StatusLine.error] 是錯誤（紅字），
/// [StatusLine.warning] 是提醒，不擋使用者。
class StatusLine extends StatelessWidget {
  const StatusLine.error({super.key, required this.message}) : _error = true;

  const StatusLine.warning({super.key, required this.message}) : _error = false;

  final String message;
  final bool _error;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Icon(
          _error ? Icons.error_outline : Icons.warning_amber,
          size: 20,
          color: _error ? colors.negative : colors.accent,
        ),
        Expanded(
          child: Text(
            message,
            style: AppText.small.copyWith(
              color: _error ? colors.negative : colors.text,
            ),
          ),
        ),
      ],
    );
  }
}
