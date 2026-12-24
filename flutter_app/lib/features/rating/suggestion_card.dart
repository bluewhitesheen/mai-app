import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/rating_view.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';

/// 推薦提升卡：B50 裡打到 SSS+ 能多拿最多分的幾首。
///
/// [suggestions] 由 `suggestImprovements` 算好傳進來。
class SuggestionCard extends StatelessWidget {
  const SuggestionCard({super.key, required this.suggestions, this.region});

  final List<RatingSuggestion> suggestions;

  /// 點了開哪一區的單曲頁；null 表示不能點。
  final NetRegion? region;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: AppSpacing.sm,
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  '推薦提升',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.heading.copyWith(color: colors.accent),
                ),
              ),
            ),
            Flexible(
              child: Text(
                '打到 SSS+ 可加分',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ),
        if (suggestions.isEmpty)
          Text(
            'B50 都已經 SSS+ 了',
            style: AppText.small.copyWith(color: colors.textMuted),
          )
        else
          Column(
            spacing: AppSpacing.xs,
            children: [
              for (final s in suggestions)
                _SuggestionRow(suggestion: s, region: region),
            ],
          ),
      ],
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.suggestion, required this.region});

  final RatingSuggestion suggestion;
  final NetRegion? region;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final r = suggestion.record;
    final chart = r.chart;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Jacket(title: chart.title, imageName: chart.imageName, size: 40),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  chart.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
                Text(
                  '${difficultyShortLabel(chart.difficulty)} '
                  '${chart.constantLabel}${chart.isConstantEstimated ? ' 暫定' : ''} · '
                  '${formatAchievementFloor(r.achievement)}% → '
                  '${suggestion.targetRank}',
                  // 大字級時換行，不要把目標評價截掉。
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.small
                      .merge(AppText.number)
                      .copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            '+${suggestion.gain}',
            maxLines: 1,
            style: AppText.number.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.positive,
            ),
          ),
        ],
      ),
    );
    return MergeSemantics(
      child: TappableRow(
        onTap: openSongCallback(context, region: region, chart: chart),
        child: row,
      ),
    );
  }
}
