import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../domain/song_detail.dart';
import '../../widgets/widgets.dart';

/// 單曲頁的最佳成績卡：等級、定數、達成率、評價、單曲 Rating、B50 名次、DX Score、
/// FC／AP 和 SYNC／FS 達到哪一個。沒有成績時只有等級、定數和「未遊玩」。
class BestRecordCard extends StatelessWidget {
  const BestRecordCard({
    super.key,
    required this.detail,
    required this.regionLabel,
  });

  final ChartDetail detail;

  /// `國際版`／`日版`
  final String regionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final chart = detail.chart;
    final record = detail.record;
    final small = AppText.small.merge(AppText.number);
    return AppCard(
      children: [
        Wrap(
          spacing: 6,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!chart.isUtage)
              MaiBadge(
                label: chart.type.label,
                color: colors.chartType(chart.type),
              ),
            MaiBadge(
              label: chart.difficulty.label,
              color: colors.difficulty(chart.difficulty),
            ),
            if (chart.isBuddy) MaiBadge(label: 'Buddy', color: colors.utage),
            Text(
              'Lv.${chart.level}',
              style: small.copyWith(color: colors.textSecondary),
            ),
            if (!chart.isUtage)
              Text(
                chart.isConstantEstimated
                    ? '定數 $estimatedConstantMark '
                          '${chart.ratingConstant.toStringAsFixed(1)}'
                    : '定數 ${chart.constantLabel}',
                style: small.copyWith(color: colors.textSecondary),
              ),
          ],
        ),
        if (!detail.song.isListed)
          Text(
            '$regionLabel目前沒有收錄這個譜面。',
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        if (record != null)
          ..._record(colors, record)
        else
          Text(
            // 有遊玩紀錄卻沒有最佳成績：不能說沒玩過。
            detail.plays.isEmpty ? '未遊玩' : '還沒有同步到最佳成績',
            style: AppText.title.copyWith(color: colors.textMuted),
          ),
      ],
    );
  }

  List<Widget> _record(MaiColors colors, RatedRecord record) {
    final place = detail.b50Place;
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: AppSpacing.md,
        children: [
          Text(
            '${record.achievement.toStringAsFixed(4)}%',
            style: AppText.number.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: colors.text,
            ),
          ),
          Text(
            record.rank,
            style: AppText.title.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.accent,
            ),
          ),
        ],
      ),
      Column(
        spacing: AppSpacing.xs,
        children: [
          if (!record.chart.isUtage)
            ValueRow(
              label: record.chart.isConstantEstimated
                  ? '單曲 Rating（$estimatedConstantMark）'
                  : '單曲 Rating',
              value: '${record.rating}',
            ),
          if (!record.chart.isUtage)
            ValueRow(
              label: 'B50',
              value: place == null
                  ? '不在 B50'
                  : '${place.isNew ? '新曲' : '舊曲'}第 ${place.number} 名',
            ),
          ValueRow(
            label: 'DX Score',
            value: switch ((record.dxScore, record.dxScoreMax)) {
              (null, _) => '沒有資料',
              (final score?, null) => '$score',
              (final score?, final max?) => '$score / $max',
            },
          ),
        ],
      ),
      _MarkRow(
        name: 'FC／AP',
        marks: [for (final m in ComboMark.values.skip(1)) m.label],
        reached: record.combo.index,
      ),
      _MarkRow(
        name: 'SYNC／FS',
        marks: [for (final m in SyncMark.values.skip(1)) m.label],
        reached: record.sync.index,
      ),
    ];
  }
}

/// 一組標記（由低到高）達到哪一個：達到的是綠色，最高的那個整塊填滿，沒達到的只有外框。
class _MarkRow extends StatelessWidget {
  const _MarkRow({
    required this.name,
    required this.marks,
    required this.reached,
  });

  final String name;
  final List<String> marks;

  /// 達到前幾個；0 是都沒有。
  final int reached;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final best = reached == 0 ? '未達成' : marks[reached - 1];
    return Semantics(
      container: true,
      label: '$name $best',
      excludeSemantics: true,
      child: Column(
        spacing: 6,
        children: [
          ValueRow(
            label: name,
            value: best,
            color: reached == 0 ? colors.textMuted : colors.positive,
          ),
          Row(
            spacing: 6,
            children: [
              for (final (i, mark) in marks.indexed)
                Expanded(
                  child: _MarkChip(
                    label: mark,
                    reached: i < reached,
                    best: i == reached - 1,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MarkChip extends StatelessWidget {
  const _MarkChip({
    required this.label,
    required this.reached,
    required this.best,
  });

  final String label;
  final bool reached;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: best
            ? colors.positive
            : reached
            ? colors.positiveBg
            : null,
        border: Border.all(color: reached ? colors.positive : colors.border),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: best
                    ? colors.onBadge
                    : reached
                    ? colors.positive
                    : colors.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
