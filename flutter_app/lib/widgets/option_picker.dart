import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// [OptionPicker] 的一個選項。
@immutable
class PickerOption<T> {
  const PickerOption(this.value, this.label, {this.buttonLabel, this.color});

  final T value;

  /// 選單裡的字，例如 `13+`。
  final String label;

  /// 選中時按鈕上的字，例如 `Lv.13+`；null 用 [label]。
  final String? buttonLabel;

  /// 字前面的小色塊（例如難度色）；null 不畫。
  final Color? color;
}

/// 從下方拉出選單（bottom sheet）選一個。選了回 `(value,)`（值可以是 null，例如
/// 「全部」）；點外面關掉回 null。[minOptionWidth] 見 [OptionPicker]。
Future<(T,)?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<PickerOption<T>> options,
  required T value,
  required double minOptionWidth,
  List<List<PickerOption<T>>>? pairedRows,
}) => showModalBottomSheet<(T,)>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: MaiColors.of(context).surface,
  builder: (context) => _OptionSheet<T>(
    title: title,
    options: options,
    value: value,
    minOptionWidth: minOptionWidth,
    pairedRows: pairedRows,
  ),
);

/// 膠囊形的選擇按鈕：顯示目前的選項，點了從下方拉出選單（bottom sheet），
/// 選項排成格子（[minOptionWidth] 決定一列幾格，給 [double.infinity] 就是
/// 一列一個）。選項很多（例如所有等級）時比 [Segmented] 好按。
///
/// ```dart
/// OptionPicker<Difficulty>(
///   title: '難度',
///   value: difficulty,
///   onChanged: (v) => setState(() => difficulty = v),
///   options: [for (final d in Difficulty.values) PickerOption(d, d.label)],
/// )
/// ```
class OptionPicker<T> extends StatelessWidget {
  const OptionPicker({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
    this.minOptionWidth = 56,
    this.pairedRows,
    this.compact = false,
  });

  /// 選單標題，也是按鈕的語意標籤（例如 `等級`）。
  final String title;
  final List<PickerOption<T>> options;
  final T value;

  /// null 表示不能選（例如資料還在載入）。
  final ValueChanged<T>? onChanged;

  /// 選單裡每格的最小寬度（字級 1 倍時；字放大會跟著放大）。
  final double minOptionWidth;

  /// 選單改成兩欄：[options] 先各佔一整列，接著是這些列，每列一或兩個，只有
  /// 一個時靠左、右邊留空。null 就只有 [options]。
  final List<List<PickerOption<T>>>? pairedRows;

  /// 按鈕縮小內距和圖示，給好幾個擠在同一列時用。
  final bool compact;

  PickerOption<T>? get _selected {
    for (final o in [...options, ...?pairedRows?.expand((row) => row)]) {
      if (o.value == value) return o;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showOptionSheet<T>(
      context,
      title: title,
      options: options,
      value: value,
      minOptionWidth: minOptionWidth,
      pairedRows: pairedRows,
    );
    if (picked != null && picked.$1 != value) onChanged?.call(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final selected = _selected;
    final text = selected?.buttonLabel ?? selected?.label ?? '';
    final enabled = onChanged != null && options.isNotEmpty;
    final onTap = enabled ? () => _open(context) : null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: title,
      value: text,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: StadiumBorder(side: BorderSide(color: colors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.only(
                left: compact ? 8 : AppSpacing.md,
                right: compact ? 4 : AppSpacing.xs,
              ),
              child: Row(
                spacing: compact ? 3 : 6,
                children: [
                  if (selected?.color case final color?)
                    _Dot(color: color, size: compact ? 8 : 10),
                  // 放不下時縮小一點，不截斷。
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        text,
                        maxLines: 1,
                        softWrap: false,
                        style: AppText.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: enabled ? colors.text : colors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.expand_more,
                    size: compact ? 16 : 20,
                    color: enabled ? colors.textSecondary : colors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
    child: SizedBox.square(dimension: size),
  );
}

/// 選單內容：標題 + 選項格子。選了就 pop `(value,)`。
class _OptionSheet<T> extends StatelessWidget {
  const _OptionSheet({
    required this.title,
    required this.options,
    required this.value,
    required this.minOptionWidth,
    required this.pairedRows,
  });

  final String title;
  final List<PickerOption<T>> options;
  final T value;
  final double minOptionWidth;
  final List<List<PickerOption<T>>>? pairedRows;

  static const double _gap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Text(title, style: AppText.heading.copyWith(color: colors.text)),
          Flexible(
            child: SingleChildScrollView(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  // TextScaler.scale 不收 infinity，先判斷。
                  final columns = pairedRows == null && minOptionWidth.isFinite
                      ? math.max(
                          1,
                          ((width + _gap) /
                                  (scaler.scale(minOptionWidth) + _gap))
                              .floor(),
                        )
                      : 1;
                  final itemWidth = ((width - _gap * (columns - 1)) / columns)
                      .floorToDouble();
                  return Wrap(
                    spacing: _gap,
                    runSpacing: _gap,
                    children: [
                      for (final o in options)
                        SizedBox(
                          width: itemWidth,
                          child: _OptionTile<T>(
                            option: o,
                            selected: o.value == value,
                            alignStart: columns == 1 && pairedRows == null,
                          ),
                        ),
                      for (final row in pairedRows ?? const [])
                        Row(
                          spacing: _gap,
                          children: [
                            for (final o in row)
                              Expanded(
                                child: _OptionTile<T>(
                                  option: o,
                                  selected: o.value == value,
                                  alignStart: false,
                                ),
                              ),
                            if (row.length == 1) const Spacer(),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile<T> extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.selected,
    required this.alignStart,
  });

  final PickerOption<T> option;
  final bool selected;

  /// 一列一個時靠左（像清單），格子時置中。
  final bool alignStart;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? colors.segmentSelected : colors.surfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: selected ? colors.accent : colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).pop((option.value,)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisAlignment: alignStart
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  if (option.color case final color?) _Dot(color: color),
                  // 格子窄、字放大時縮小一點，不截斷。
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        option.label,
                        maxLines: 1,
                        softWrap: false,
                        style: AppText.body
                            .merge(AppText.number)
                            .copyWith(
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? colors.text
                                  : colors.textSecondary,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
