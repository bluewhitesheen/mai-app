import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/most_played.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/play_stats_provider.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';

class MostPlayedScreen extends ConsumerStatefulWidget {
  const MostPlayedScreen({super.key});

  @override
  ConsumerState<MostPlayedScreen> createState() => _MostPlayedScreenState();
}

class _MostPlayedScreenState extends ConsumerState<MostPlayedScreen> {
  bool _bySong = false;

  @override
  Widget build(BuildContext context) {
    final region = ref.watch(viewedRegionProvider);
    final catalog = region == null
        ? null
        : ref.watch(regionChartsProvider(region));
    final stats = region == null ? null : ref.watch(playStatsProvider(region));
    final failed = catalog?.hasError == true || stats?.hasError == true;
    final charts = catalog?.value;
    final data = stats?.value;
    if (failed || charts == null || data == null) {
      return AppScreen(
        title: '最常玩',
        trailing: const BackButton(),
        children: [
          LoadingHint(
            loading: !failed,
            text: failed ? '讀取遊玩次數失敗，請重新開啟 app 再試一次' : '載入遊玩次數…',
          ),
        ],
      );
    }

    final result = mostPlayed(charts, data.charts);
    final entries = _bySong ? result.songs : result.charts;
    final colors = MaiColors.of(context);
    return AppScreen(
      title: '最常玩',
      tag: Pill(label: region!.label),
      trailing: const BackButton(),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        return ChartRow(
          chart: entry.chart,
          index: i + 1,
          detail: dateLabel(entry.lastPlayedAt),
          value: '${entry.count} 次',
          onTap: openSongCallback(context, region: region, chart: entry.chart),
        );
      },
      children: [
        AppCard(
          children: [
            Text(
              result.chartCount == 0
                  ? '還沒有遊玩次數資料'
                  : '共 ${result.total} 次 · ${result.chartCount} 張譜面已有資料',
              style: AppText.heading.copyWith(color: colors.text),
            ),
            Text(
              '只統計已抓到的遊玩次數，資料可能還不完整。',
              style: AppText.small.copyWith(color: colors.textMuted),
            ),
            OutlinedButton(
              onPressed: () => context.push(AppRoutes.playStats),
              child: const Text('補抓遊玩次數'),
            ),
          ],
        ),
        if (entries.isNotEmpty) ...[
          Segmented<bool>(
            options: const [
              SegmentOption(false, '譜面'),
              SegmentOption(true, '歌曲'),
            ],
            value: _bySong,
            onChanged: (v) => setState(() => _bySong = v),
          ),
          if (_bySong)
            Text(
              '次數與最後遊玩日期合併所有譜面，顯示並開啟最常玩的譜面。',
              style: AppText.small.copyWith(color: colors.textMuted),
            ),
        ] else if (result.chartCount > 0)
          const LoadingHint(loading: false, text: '目前沒有遊玩次數大於 0 的譜面'),
      ],
    );
  }
}
