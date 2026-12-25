import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/rating.dart';
import '../../domain/song_detail.dart';
import '../../widgets/widgets.dart';
import 'play_history_summary.dart';

/// 同一個譜面的最佳成績與遊玩摘要。
class SongRecordCard extends StatelessWidget {
  const SongRecordCard({
    super.key,
    required this.detail,
    required this.region,
    required this.songId,
  });

  final ChartDetail detail;
  final NetRegion region;
  final String songId;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final chart = detail.chart;
    final record = detail.record;
    final small = AppText.small.merge(AppText.number);
    return AppCard(
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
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
            '${region.label}目前沒有收錄這個譜面。',
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        if (record != null)
          _Achievement(record: record)
        else
          Text(
            // 有遊玩紀錄卻沒有最佳成績：不能說沒玩過。
            detail.plays.isEmpty ? '未遊玩' : '還沒有同步到最佳成績',
            style: AppText.title.copyWith(color: colors.textMuted),
          ),
        _RecordMarks(
          combo: record?.combo ?? ComboMark.none,
          sync: record?.sync ?? SyncMark.none,
        ),
        if (record != null && !record.chart.isUtage)
          ValueRow(
            label: record.chart.isConstantEstimated
                ? '單曲 Rating（$estimatedConstantMark）'
                : '單曲 Rating',
            value: '${record.rating}',
          ),
        ValueRow(label: 'DX Score', value: _dxScoreLabel(record)),
        const Divider(),
        PlayHistorySummary(region: region, songId: songId, detail: detail),
      ],
    );
  }

  String _dxScoreLabel(RatedRecord? record) {
    final score = record?.dxScore;
    if (score == null) return '沒有資料';
    final max = record?.dxScoreMax;
    final stars = dxScoreStars(score, max);
    return stars == null ? '$score' : '$score/$max ($stars ★)';
  }
}

class _Achievement extends StatelessWidget {
  const _Achievement({required this.record});

  final RatedRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: AppSpacing.md,
      children: [
        Text(
          '${record.achievement.toStringAsFixed(4)}%',
          style: AppText.title
              .merge(AppText.number)
              .copyWith(fontWeight: FontWeight.w800, color: colors.text),
        ),
        Text(
          record.rank,
          style: AppText.heading.copyWith(
            fontWeight: FontWeight.w800,
            color: colors.accent,
          ),
        ),
      ],
    );
  }
}

class _RecordMarks extends StatelessWidget {
  const _RecordMarks({required this.combo, required this.sync});

  final ComboMark combo;
  final SyncMark sync;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Row(
      spacing: AppSpacing.sm,
      children: [
        _MarkLamp(
          label: combo == ComboMark.none ? 'FC' : combo.label,
          fill: switch (combo) {
            ComboMark.none => null,
            ComboMark.fc || ComboMark.fcPlus => colors.positive,
            ComboMark.ap || ComboMark.apPlus => colors.advanced,
          },
        ),
        _MarkLamp(
          label: sync == SyncMark.none ? 'SYNC' : sync.label,
          fill: sync == SyncMark.none ? null : colors.std,
        ),
      ],
    );
  }
}

class _MarkLamp extends StatelessWidget {
  const _MarkLamp({required this.label, required this.fill});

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
        width: 56,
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
