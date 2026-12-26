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
    return AppCard(
      children: [
        if (chart.isBuddy)
          Align(
            alignment: Alignment.centerLeft,
            child: MaiBadge(label: 'Buddy', color: colors.utage),
          ),
        if (!detail.song.isListed)
          Text(
            '${region.label}目前沒有收錄這個譜面。',
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        _Achievement(record: record, hasPlays: detail.plays.isNotEmpty),
        PlayHistorySummary(region: region, songId: songId, detail: detail),
      ],
    );
  }
}

/// 達成率在左；評價、FC、SYNC 在右。放不下（字放大）時右邊整組換到下一行。
class _Achievement extends StatelessWidget {
  const _Achievement({required this.record, required this.hasPlays});

  final RatedRecord? record;
  final bool hasPlays;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final record = this.record;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        if (record != null)
          Text(
            '${record.achievement.toStringAsFixed(4)}%',
            style: AppText.title
                .merge(AppText.number)
                .copyWith(fontWeight: FontWeight.w800, color: colors.text),
          )
        else
          Text(
            // 有遊玩紀錄卻沒有最佳成績：不能說沒玩過。
            hasPlays ? '還沒有同步到最佳成績' : '未遊玩',
            style: AppText.title.copyWith(color: colors.textMuted),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            if (record != null)
              Text(
                record.rank,
                style: AppText.title.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.accent,
                ),
              ),
            RecordMarks(
              combo: record?.combo ?? ComboMark.none,
              sync: record?.sync ?? SyncMark.none,
              lampWidth: 44,
            ),
          ],
        ),
      ],
    );
  }
}
