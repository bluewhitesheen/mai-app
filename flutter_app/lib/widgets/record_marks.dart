import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../domain/rating.dart';

/// 成績共用的 FC 與 SYNC 燈號。
class RecordMarks extends StatelessWidget {
  const RecordMarks({
    super.key,
    required this.combo,
    required this.sync,
    this.lampWidth = 56,
  });

  final ComboMark combo;
  final SyncMark sync;
  final double lampWidth;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        _MarkLamp(
          width: lampWidth,
          label: combo == ComboMark.none ? 'FC' : combo.label,
          fill: switch (combo) {
            ComboMark.none => null,
            ComboMark.fc || ComboMark.fcPlus => colors.positive,
            ComboMark.ap || ComboMark.apPlus => colors.advanced,
          },
        ),
        _MarkLamp(
          width: lampWidth,
          label: sync == SyncMark.none ? 'SYNC' : sync.label,
          fill: sync == SyncMark.none ? null : colors.std,
        ),
      ],
    );
  }
}

class _MarkLamp extends StatelessWidget {
  const _MarkLamp({
    required this.width,
    required this.label,
    required this.fill,
  });

  final double width;
  final String label;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Semantics(
      container: true,
      label: '$label ${fill == null ? '未達成' : '達成'}',
      excludeSemantics: true,
      child: Container(
        width: width,
        height: 28,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: fill ?? colors.textMuted),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: AppText.small.copyWith(
              fontWeight: FontWeight.w700,
              color: fill == null ? colors.textMuted : colors.onBadge,
            ),
          ),
        ),
      ),
    );
  }
}
