import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/play.dart';
import '../../domain/rating.dart';
import '../../providers/play_detail_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';
import 'play_judgement_card.dart';

class PlayDetailScreen extends ConsumerWidget {
  const PlayDetailScreen({
    super.key,
    required this.region,
    required this.playId,
  });

  final NetRegion region;
  final int? playId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = playId;
    final data = id == null ? null : ref.watch(regionUserDataProvider(region));
    final play = data?.value?.plays.where((play) => play.id == id).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('單次遊玩')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (play == null)
              LoadingHint(
                loading: data?.isLoading ?? false,
                text: data?.isLoading == true
                    ? '載入紀錄…'
                    : data?.hasError == true
                    ? '讀取紀錄失敗'
                    : '找不到這次的遊玩紀錄',
              )
            else ...[
              _PlayHeader(play: play, region: region),
              const SizedBox(height: AppSpacing.md),
              PlayJudgementCard(
                play: play,
                detail: ref.watch(playDetailProvider(id!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlayHeader extends StatelessWidget {
  const _PlayHeader({required this.play, required this.region});

  final Play play;
  final NetRegion region;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final chart = play.chart;
    final openSong = openSongCallback(context, region: region, chart: chart);
    final score = play.dxScore;
    final max = play.dxScoreMax;
    final stars = score == null ? null : dxScoreStars(score, max);
    return AppCard(
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            Jacket(title: play.title, imageName: play.imageName, size: 64),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Text(
                    play.title,
                    style: AppText.heading.copyWith(color: colors.text),
                  ),
                  if (chart != null)
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        MaiBadge(
                          label: chart.type.label,
                          color: colors.chartType(chart.type),
                        ),
                        if (!chart.isUtage)
                          MaiBadge(
                            label: chart.difficulty.label,
                            color: colors.difficulty(chart.difficulty),
                          ),
                        if (chart.isBuddy)
                          MaiBadge(label: 'Buddy', color: colors.utage),
                        Text(
                          'Lv.${chart.level}',
                          style: AppText.small.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(dateTimeLabel(play.playedAt)),
            if (play.track > 0) Text('TRACK ${play.track}'),
          ],
        ),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${play.achievement.toStringAsFixed(4)}%',
              style: AppText.title
                  .merge(AppText.number)
                  .copyWith(color: colors.text),
            ),
            Text(
              rankOf(play.achievement, chart: chart),
              style: AppText.heading.copyWith(color: colors.accent),
            ),
            if (play.isNewBest)
              const Pill(label: 'NEW RECORD', tone: PillTone.positive),
          ],
        ),
        RecordMarks(combo: play.fc, sync: play.fs),
        ValueRow(
          label: 'DX Score',
          value: score == null
              ? '—'
              : (stars == null ? '$score' : '$score/$max ($stars ★)'),
        ),
        if (openSong != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: openSong, child: const Text('查看單曲')),
          ),
      ],
    );
  }
}
