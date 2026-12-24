import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../domain/sessions.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';

/// 紀錄頁的一場：日期、時間與長度、首數和新紀錄數，下面列出曲目。
///
/// 平常只列前 [maxNewBests] 個新紀錄；[expanded] 時照遊玩順序列出這一場的每一首。
/// 有給 [region] 的話，點一首會開它的單曲頁（對不到歌曲資料的不能點）。
class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    this.startHour = 0,
    this.region,
    this.maxNewBests = 3,
    this.expanded = false,
    this.onToggle,
  });

  final Session session;
  final int startHour;
  final NetRegion? region;
  final int maxNewBests;
  final bool expanded;

  /// 按「顯示全部」／「收起」時呼叫；null 就沒有這個按鈕。
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final best = newBestPlays(session);
    final small = AppText.small.merge(AppText.number);
    final shown = expanded ? session.plays : best.take(maxNewBests).toList();
    final canToggle =
        onToggle != null && (expanded || shown.length < session.plays.length);
    return AppCard(
      children: [
        // 日期靠左、時間靠右；字放大放不下時，時間整段換到下一行。
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              sessionDateLabel(playDay(session.start, startHour)),
              style: AppText.heading
                  .merge(AppText.number)
                  .copyWith(color: colors.text),
            ),
            Text(
              '${hhmm(session.start)} – ${hhmm(session.end)}'
              ' · ${session.durationMinutes} 分',
              style: small.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${session.plays.length} 首'),
            if (best.isNotEmpty)
              Pill(label: '新紀錄 ${best.length}', tone: PillTone.positive),
          ],
        ),
        if (shown.isNotEmpty || canToggle)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in shown)
                _PlayRow(play: p, region: region, markNewBest: expanded),
              if (canToggle)
                TextButton.icon(
                  onPressed: onToggle,
                  icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                  label: Text(
                    expanded ? '收起' : '顯示全部 ${session.plays.length} 首',
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// 一首：難度、曲名、達成率。
class _PlayRow extends StatelessWidget {
  const _PlayRow({
    required this.play,
    required this.region,
    required this.markNewBest,
  });

  final Play play;
  final NetRegion? region;

  /// 在新紀錄的達成率前面加箭頭（只列新紀錄時不用標）。
  final bool markNewBest;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final small = AppText.small.merge(AppText.number);
    final chart = play.chart;
    final marked = markNewBest && play.isNewBest;
    return TappableRow(
      onTap: openSongCallback(context, region: region, chart: chart),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            if (chart != null && !chart.isUtage)
              MaiBadge(
                label: difficultyShortLabel(chart.difficulty),
                color: colors.difficulty(chart.difficulty),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    play.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small.copyWith(color: colors.textSecondary),
                  ),
                  if (chart != null && chart.isUtage)
                    MaiBadge(label: '宴 ${chart.level}', color: colors.utage),
                ],
              ),
            ),
            if (marked)
              Icon(
                Icons.arrow_upward,
                size: 14,
                color: colors.positive,
                semanticLabel: '新紀錄',
              ),
            Text(
              '${play.achievement.toStringAsFixed(4)}%',
              maxLines: 1,
              style: small.copyWith(
                color: marked ? colors.positive : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
