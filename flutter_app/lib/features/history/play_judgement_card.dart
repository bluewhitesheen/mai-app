import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/play.dart';
import '../../domain/play_detail.dart';
import '../../domain/play_score.dart';
import '../../domain/rating.dart';
import '../../widgets/widgets.dart';

class PlayJudgementCard extends StatefulWidget {
  const PlayJudgementCard({
    super.key,
    required this.play,
    required this.detail,
  });

  final Play play;
  final AsyncValue<PlayDetail?> detail;

  @override
  State<PlayJudgementCard> createState() => _PlayJudgementCardState();
}

class _PlayJudgementCardState extends State<PlayJudgementCard> {
  var _detailed = false;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final detail = widget.detail.value;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '判定',
                style: AppText.heading.copyWith(color: colors.text),
              ),
            ),
            if (detail != null)
              _ViewSwitch(
                detailed: _detailed,
                onChanged: (value) => setState(() => _detailed = value),
              ),
          ],
        ),
        if (detail == null)
          if (widget.detail.isLoading)
            const LoadingHint(loading: true, text: '載入判定資料…')
          else ...[
            Text(
              '沒有這次的判定資料',
              style: AppText.small.copyWith(color: colors.textSecondary),
            ),
            if (widget.play.chart?.notes case final notes?)
              _NotesTable(notes: notes),
          ]
        else ...[
          if (_detailed)
            _DetailedTable(detail: detail, play: widget.play)
          else
            _OriginalTable(detail: detail),
          ValueRow(
            label: 'MAX COMBO',
            value: _fraction(detail.maxCombo, detail.maxComboTotal),
          ),
          if (!_detailed) ...[
            ValueRow(
              label: 'MAX SYNC',
              value: _fraction(detail.maxSync, detail.maxSyncTotal),
            ),
            if ((detail.fast, detail.late) case (final fast?, final late?))
              ValueRow(label: 'FAST／LATE', value: '$fast／$late'),
          ],
        ],
      ],
    );
  }

  String _fraction(int? value, int? total) =>
      value == null || total == null ? '—' : '$value/$total';
}

/// 小開關，右邊的小字是目前的模式（原始或詳細）；整塊都可以點。
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.detailed, required this.onChanged});

  final bool detailed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!detailed),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: FittedBox(
                child: Switch(value: detailed, onChanged: onChanged),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              detailed ? '詳細' : '原始',
              style: AppText.small.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// 沒有判定資料時，至少列出譜面的物量和一顆失誤扣多少。
class _NotesTable extends StatelessWidget {
  const _NotesTable({required this.notes});

  final List<int> notes;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return _JudgementTable(
      headers: const ['物量', 'GREAT', 'GOOD', 'MISS'],
      colors: [colors.text, colors.accent, colors.positive, colors.textMuted],
      rows: [
        for (final row in lossPerNote(notes))
          (
            label: row.kind.label,
            cells: [
              (value: '${row.count}', loss: null),
              for (final loss in row.losses)
                (value: '−${loss.toStringAsFixed(4)}%', loss: null),
            ],
          ),
      ],
    );
  }
}

class _OriginalTable extends StatelessWidget {
  const _OriginalTable({required this.detail});

  final PlayDetail detail;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return _JudgementTable(
      headers: const ['CRITICAL\nPERFECT', 'PERFECT', 'GREAT', 'GOOD', 'MISS'],
      colors: [
        colors.advanced,
        colors.dx,
        colors.accent,
        colors.positive,
        colors.textMuted,
      ],
      rows: [
        for (final kind in NoteKind.values)
          (
            label: kind.label,
            cells: switch (kind.judgementsOf(detail)) {
              final n? => _cells([
                n.criticalPerfect,
                n.perfect,
                n.great,
                n.good,
                n.miss,
              ]),
              null => _cells(List.filled(5, '')),
            },
          ),
      ],
    );
  }

  List<_Cell> _cells(List<Object> values) => [
    for (final value in values) (value: '$value', loss: null),
  ];
}

class _DetailedTable extends StatelessWidget {
  const _DetailedTable({required this.detail, required this.play});

  final PlayDetail detail;
  final Play play;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final achievement = (play.achievement * 10000).round();
    final split = solveBreakSplit(detail, achievement);
    final score = PlayScoreLoss(detail, split);
    final next = nextRankOf(achievement, chart: play.chart);
    final totals = [0, 0, 0, 0];
    final totalLosses = <int?>[0, 0, 0, 0];
    final rows = <_JudgementRow>[];
    for (final kind in NoteKind.values) {
      final notes = kind.judgementsOf(detail);
      if (notes == null) continue;
      final counts = [
        notes.criticalPerfect + notes.perfect,
        notes.great,
        notes.good,
        notes.miss,
      ];
      final labels = counts.map((count) => '$count').toList();
      final losses = score.lossesFor(kind);
      if (kind == NoteKind.breaks && split != null) {
        labels[0] =
            '${notes.criticalPerfect}-${split.perfect75}-${split.perfect50}';
        labels[1] = '${split.great80}-${split.great60}-${split.great50}';
      }
      for (var i = 0; i < counts.length; i++) {
        totals[i] += counts[i];
        final loss = losses[i];
        final total = totalLosses[i];
        totalLosses[i] = loss == null || total == null ? null : total + loss;
      }
      final showLoss = kind != NoteKind.breaks || split != null;
      rows.add((
        label: kind == NoteKind.breaks
            ? 'Break'
            : '${kind.label[0]}${kind.label.substring(1).toLowerCase()}',
        cells: [
          for (var i = 0; i < labels.length; i++)
            (
              value: labels[i],
              loss: showLoss ? _cellLoss(losses[i], score.denominator) : null,
            ),
          (
            value: showLoss
                ? _lossLabel(
                    losses.fold<int>(0, (sum, loss) => sum + loss!),
                    score.denominator,
                    4,
                  )
                : '—',
            loss: null,
          ),
        ],
      ));
    }
    return Column(
      spacing: AppSpacing.md,
      children: [
        _JudgementTable(
          headers: const ['Perfect', 'Great', 'Good', 'Miss', 'Score'],
          colors: [
            colors.dx,
            colors.accent,
            colors.positive,
            colors.textMuted,
            colors.text,
          ],
          rows: [
            (
              label: 'Total',
              cells: [
                for (var i = 0; i < totals.length; i++)
                  (
                    value: '${totals[i]}',
                    loss: _cellLoss(totalLosses[i], score.denominator),
                  ),
                (
                  value: _lossLabel(1010000 - achievement, 10000, 4),
                  loss: null,
                ),
              ],
            ),
            ...rows,
          ],
        ),
        if (detail.breaks != null && split != null)
          Text(
            'BREAK  Perfect CP-75%-50% · Great 80%-60%-50%',
            style: AppText.caption.copyWith(color: colors.textSecondary),
          ),
        if (next != null)
          ValueRow(
            label: 'NEXT RANK',
            value: '${next.rank} ${_percent(next.remaining, 4)}',
          ),
      ],
    );
  }

  String? _cellLoss(int? numerator, int denominator) =>
      numerator == null || numerator == 0
      ? null
      : _lossLabel(numerator, denominator, 2);
}

String _lossLabel(int numerator, int denominator, int digits) {
  final scale = digits == 2 ? 100 : 10000;
  final rounded =
      (numerator.abs() * scale * 2 + denominator) ~/ (denominator * 2);
  final sign = numerator > 0
      ? '−'
      : numerator < 0
      ? '+'
      : '';
  return '$sign${_percent(rounded, digits)}';
}

String _percent(int units, int digits) {
  final scale = digits == 2 ? 100 : 10000;
  return '${units ~/ scale}.${(units % scale).toString().padLeft(digits, '0')}%';
}

typedef _Cell = ({String value, String? loss});
typedef _JudgementRow = ({String label, List<_Cell> cells});

class _JudgementTable extends StatelessWidget {
  const _JudgementTable({
    required this.headers,
    required this.colors,
    required this.rows,
  });

  final List<String> headers;
  final List<Color> colors;
  final List<_JudgementRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = MaiColors.of(context);
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FlexColumnWidth(1.05),
        1: FlexColumnWidth(1.3),
        5: FlexColumnWidth(1.2),
      },
      border: TableBorder(horizontalInside: BorderSide(color: theme.border)),
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            for (var i = 0; i < headers.length; i++)
              _cell(headers[i], colors[i]),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              _cell(row.label, theme.text, bold: true),
              for (var i = 0; i < row.cells.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(
                    children: [
                      _cell(row.cells[i].value, theme.text, bold: true),
                      if (row.cells[i].loss case final loss?)
                        _cell(loss, colors[i]),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(String text, Color color, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 1),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.caption
            .merge(AppText.number)
            .copyWith(
              letterSpacing: 0,
              color: color,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
      ),
    ),
  );
}
