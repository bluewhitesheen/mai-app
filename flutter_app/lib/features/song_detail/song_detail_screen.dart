import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../domain/dates.dart';
import '../../domain/rating.dart';
import '../../domain/sessions.dart';
import '../../domain/song_detail.dart';
import '../../providers/song_detail_provider.dart';
import '../../widgets/widgets.dart';
import 'best_record_card.dart';
import 'difficulty_tabs.dart';

/// 單曲頁（`/song`，在分頁 shell 外面）：歌曲資料、DX／STD 與難度切換、最佳成績、
/// 存下來的遊玩紀錄。資料從 [songDetailProvider] 讀，同步完會自己更新。
///
/// [region] 是打開那一刻的區域，之後切換卡片也不會變。一開始停在 [type]、
/// [difficulty] 的譜面。
class SongDetailScreen extends ConsumerStatefulWidget {
  const SongDetailScreen({
    super.key,
    required this.region,
    required this.songId,
    this.type,
    this.difficulty,
  });

  final NetRegion region;

  /// 歌曲 id（`songs.id`）。
  final String songId;

  /// null 用這首歌有的類型。
  final ChartType? type;

  /// null 用 MASTER。
  final Difficulty? difficulty;

  @override
  ConsumerState<SongDetailScreen> createState() => _SongDetailScreenState();
}

class _SongDetailScreenState extends ConsumerState<SongDetailScreen> {
  /// 使用者要看的譜面。這首歌沒有這個譜面時，畫面上是 [SongDetail.chartAt] 挑的那個。
  late ChartType? _type = widget.type;
  late Difficulty _difficulty = widget.difficulty ?? Difficulty.master;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(
      songDetailProvider((region: widget.region, songId: widget.songId)),
    );
    final detail = async.value;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          spacing: AppSpacing.sm,
          children: [
            const Flexible(child: Text('單曲')),
            Pill(label: widget.region.label),
          ],
        ),
      ),
      body: SafeArea(
        child: detail == null
            ? _Message(
                loading: async.isLoading,
                text: async.isLoading
                    ? '載入歌曲資料…'
                    : async.hasError
                    ? '讀取歌曲資料失敗，請重新開啟 app 再試一次'
                    : '找不到這首歌的資料',
              )
            : _content(detail),
      ),
    );
  }

  Widget _content(SongDetail detail) {
    final selected = detail.chartAt(_type, _difficulty);
    final types = detail.types;
    final plays = selected?.plays ?? const <Play>[];
    final region = widget.region.label;
    final top = [
      _SongCard(info: detail.info, versionName: selected?.song.versionName),
      if (selected == null)
        _Message(loading: false, text: '$region沒有收錄這首歌')
      else ...[
        if (types.length > 1)
          Segmented<ChartType>(
            value: selected.chart.type,
            onChanged: (t) => setState(() => _type = t),
            options: [for (final t in types) SegmentOption(t, t.label)],
          ),
        DifficultyTabs(
          charts: [
            for (final c in detail.chartsOf(selected.chart.type)) c.chart,
          ],
          selected: selected.chart.difficulty,
          onChanged: (d) => setState(() => _difficulty = d),
        ),
        if (!detail.hasRecords)
          SyncPrompt(
            regionLabel: region,
            message: '登入 maimai DX NET 抓取成績後，這裡會顯示這首歌的成績。',
            onSync: () => context.push(AppRoutes.sync),
          ),
        BestRecordCard(detail: selected, regionLabel: region),
        _PlaysCard(plays: plays),
      ],
    ];
    const side = AppSpacing.xl;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(side, side, side, 0),
          sliver: SliverList.separated(
            itemCount: top.length,
            separatorBuilder: (context, i) =>
                const SizedBox(height: AppSpacing.lg),
            itemBuilder: (context, i) => top[i],
          ),
        ),
        // 常玩的譜面會累積很多筆，只建看得到的。
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            side,
            AppSpacing.sm,
            side,
            AppSpacing.xxl,
          ),
          sliver: SliverList.builder(
            itemCount: plays.length,
            itemBuilder: (context, i) => _PlayRow(play: plays[i]),
          ),
        ),
      ],
    );
  }
}

/// 載入中、讀不到、沒有資料的說明。
class _Message extends StatelessWidget {
  const _Message({required this.loading, required this.text});

  final bool loading;
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: LoadingHint(loading: loading, text: text),
    ),
  );
}

/// 封面、曲名、藝術家、類別、BPM、版本。曲名和藝術家可以換行，不截斷。
class _SongCard extends StatelessWidget {
  const _SongCard({required this.info, required this.versionName});

  final SongInfo info;

  /// 目前看的 DX 或 STD 是哪個版本收錄的。
  final String? versionName;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.lg,
          children: [
            Jacket(title: info.title, imageName: info.imageName, size: 96),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      info.title,
                      style: AppText.heading.copyWith(
                        fontSize: 19,
                        color: colors.text,
                      ),
                    ),
                  ),
                  Text(
                    info.artist,
                    style: AppText.small.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: info.category),
            if (info.bpm case final bpm?) Pill(label: 'BPM $bpm'),
            if (versionName case final name?) Pill(label: '版本 $name'),
          ],
        ),
      ],
    );
  }
}

/// 遊玩紀錄的標題卡：最後遊玩時間，並說明只有 app 同步到的部分。
/// 一筆一筆的紀錄接在卡片下面（[_PlayRow]）。
class _PlaysCard extends StatelessWidget {
  const _PlaysCard({required this.plays});

  /// 新的在前
  final List<Play> plays;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      spacing: AppSpacing.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            '遊玩紀錄',
            style: AppText.heading.copyWith(color: colors.accent),
          ),
        ),
        if (plays.isEmpty)
          Text(
            '還沒有同步到這個譜面的遊玩紀錄。',
            style: AppText.small.copyWith(color: colors.textSecondary),
          )
        else ...[
          ValueRow(
            label: '最後遊玩（同步到的）',
            value: dateTimeLabel(plays.first.playedAt),
          ),
          ValueRow(label: '同步到的紀錄', value: '${plays.length} 筆'),
        ],
        Text(
          '官方只提供最近 $netPlaylogLimit 筆，這裡只有 app 同步到的，不是全部。',
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}

/// 一次遊玩：時間、是否刷新最佳、達成率和評價。
class _PlayRow extends StatelessWidget {
  const _PlayRow({required this.play});

  final Play play;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final small = AppText.small.merge(AppText.number);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.border, width: 0)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      dateTimeLabel(play.playedAt),
                      style: small.copyWith(color: colors.textSecondary),
                    ),
                    if (play.isNewBest)
                      const Pill(label: '新紀錄', tone: PillTone.positive),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${play.achievement.toStringAsFixed(4)}%',
                    style: AppText.body
                        .merge(AppText.number)
                        .copyWith(
                          fontWeight: FontWeight.w700,
                          color: colors.text,
                        ),
                  ),
                  Text(
                    rankOf(play.achievement),
                    style: small.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
