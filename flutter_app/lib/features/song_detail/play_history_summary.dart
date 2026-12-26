import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/rating.dart';
import '../../domain/song_detail.dart';
import '../../providers/import_provider.dart';
import '../../providers/net_job_provider.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../providers/play_stats_provider.dart';
import '../../widgets/widgets.dart';

/// 成績卡下半：Rating、DX Score、遊玩次數、最後遊玩排成 2x2，下面是查詢狀態，
/// 右下角是更新遊玩次數的按鈕。
class PlayHistorySummary extends ConsumerWidget {
  const PlayHistorySummary({
    super.key,
    required this.region,
    required this.songId,
    required this.detail,
  });

  final NetRegion region;

  /// `songs.id`
  final String songId;
  final ChartDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chart = detail.chart;
    final type = chart.type.name;
    // 別首歌更新時不用重建。
    final (stats, fetchedAt, loaded) = ref.watch(
      playStatsProvider(region).select((s) {
        final all = s.value;
        return (
          all?.charts[chart.id],
          all?.fetchedAtOf(songId, type),
          !s.isLoading,
        );
      }),
    );
    final lastSynced = detail.plays.firstOrNull?.playedAt;
    final official = stats?.lastPlayedAt.toLocal();
    // 官方在整道結束時才記，比遊玩紀錄晚幾分鐘；查詢之後又玩過就是遊玩紀錄比較晚。
    final playedAfterFetch =
        fetchedAt != null &&
        lastSynced != null &&
        (official == null || lastSynced.difference(official).inMinutes > 0);
    final lastPlayed = playedAfterFetch ? lastSynced : official ?? lastSynced;
    final record = detail.record;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Column(
          spacing: AppSpacing.sm,
          children: [
            _StatRow(
              SongStat(
                label: chart.isConstantEstimated
                    ? 'Rating（$estimatedConstantMark）'
                    : 'Rating',
                value: record == null || chart.isUtage
                    ? '—'
                    : '${record.rating}',
              ),
              SongStat(
                label: 'DX Score',
                value: _dxScoreLabel(record),
                badge: _dxStarsLabel(record),
              ),
            ),
            _StatRow(
              SongStat(
                label: 'Count',
                value: switch (stats) {
                  final s? => '${s.playCount}',
                  null when !loaded => '…',
                  null when fetchedAt == null => '還沒查詢',
                  // 有成績或紀錄，官方頁面卻沒列：那次查詢之後才玩的。
                  null when playedAfterFetch || record != null => '待更新',
                  null => '沒玩過',
                },
              ),
              SongStat(
                label: 'Last Played',
                value: lastPlayed == null ? '—' : dateLabel(lastPlayed),
              ),
            ),
          ],
        ),
        _RefreshSection(
          region: region,
          songId: songId,
          type: type,
          notes: [
            if (fetchedAt != null)
              '遊玩次數查詢於 ${dateTimeLabel(fetchedAt.toLocal())}'
                  '${playedAfterFetch ? '，之後又玩過' : ''}',
            '同步到的紀錄 ${detail.plays.length} 筆，官方只提供最近 $netPlaylogLimit 筆。',
          ],
        ),
      ],
    );
  }

  static String _dxScoreLabel(RatedRecord? record) {
    final score = record?.dxScore;
    if (score == null) return record == null ? '—' : '沒有資料';
    final max = record?.dxScoreMax;
    return dxScoreStars(score, max) == null ? '$score' : '$score/$max';
  }

  static String? _dxStarsLabel(RatedRecord? record) {
    final score = record?.dxScore;
    if (score == null) return null;
    final stars = dxScoreStars(score, record?.dxScoreMax);
    return stars == null ? null : '$stars★';
  }
}

/// 兩格等高的一列，左右寬度 2:3：左邊的 Rating（最多 338）和 Count 都很短，
/// 右邊的 DX Score 和日期比較長。
class _StatRow extends StatelessWidget {
  const _StatRow(this.left, this.right);

  final SongStat left;
  final SongStat right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Expanded(flex: 2, child: left),
        Expanded(flex: 3, child: right),
      ],
    ),
  );
}

/// 一格數字：底色方塊，左上是小字名稱，右上是 [badge]（DX Score 的星數），
/// 右下是值，太長時縮小，不截斷。
class SongStat extends StatelessWidget {
  const SongStat({
    super.key,
    required this.label,
    required this.value,
    this.badge,
  });

  final String label;
  final String value;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: AppSpacing.md,
          children: [
            Row(
              spacing: AppSpacing.xs,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.small.copyWith(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                if (badge case final badge?)
                  Text(
                    badge,
                    maxLines: 1,
                    // 跟名稱同高，★ 的系統字體才不會把這一格撐高。
                    strutStyle: const StrutStyle(
                      fontSize: 11,
                      forceStrutHeight: true,
                    ),
                    style: AppText.stat.copyWith(
                      fontSize: 13,
                      color: colors.textSecondary,
                    ),
                  ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomRight,
              child: Text(
                value,
                maxLines: 1,
                // 中文用系統字體，行高不同；固定行高，左右兩格的數字才會對齊。
                strutStyle: StrutStyle.fromTextStyle(
                  AppText.stat,
                  height: 1.3,
                  forceStrutHeight: true,
                ),
                style: AppText.stat.copyWith(color: colors.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 查詢時間等說明，右下角一個循環箭頭：更新遊玩次數。更新中換成轉圈；沒登入或
/// 登入失效時，按了去登入。
class _RefreshSection extends ConsumerWidget {
  const _RefreshSection({
    required this.region,
    required this.songId,
    required this.type,
    required this.notes,
  });

  final NetRegion region;
  final String songId;
  final String type;
  final List<String> notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final loggedIn = ref.watch(netSessionProvider(region)) != null;
    final mine = ref.watch(
      playStatsRefreshProvider(region).select(
        (state) => state != null && state.isFor(songId, type) ? state : null,
      ),
    );
    final running = loggedIn && (mine?.running ?? false);
    final expired = loggedIn && (mine?.sessionExpired ?? false);
    final busy =
        ref.watch(netJobProvider.select((job) => job != null)) ||
        ref.watch(importWritingProvider);
    final needsLogin = !loggedIn || expired;
    final tooltip = expired
        ? '重新登入'
        : !loggedIn
        ? '登入後更新遊玩次數'
        : mine?.step?.label ?? '更新遊玩次數';
    Future<void> onPressed() async {
      if (needsLogin) {
        // 登入完成才是 true，按取消是 null。登入好就接著更新，不用再按一次。
        final done = await context.push<bool>(AppRoutes.syncLoginFor(region));
        if (!(done ?? false) || !context.mounted) return;
      }
      await ref
          .read(playStatsRefreshProvider(region).notifier)
          .refreshSong(songId, type);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (!needsLogin && busy && !running)
          const StatusLine.warning(message: '正在同步或抓別的資料，完成後才能更新。'),
        if (loggedIn)
          if (mine?.error case final message?)
            StatusLine.error(message: message),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  for (final note in notes)
                    Text(
                      note,
                      style: AppText.small.copyWith(color: colors.textMuted),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: busy && !needsLogin ? null : onPressed,
              tooltip: tooltip,
              color: colors.accent,
              // 按得到的範圍有 44，圖示貼齊卡片右下角。
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              alignment: Alignment.bottomRight,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: running
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
      ],
    );
  }
}
