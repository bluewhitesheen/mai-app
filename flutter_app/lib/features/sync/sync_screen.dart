import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_client.dart';
import '../../data/net/net_player_parser.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../data/net/net_records_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/net_session.dart';
import '../../data/sync/sync_writer.dart';
import '../../domain/dates.dart';
import '../../domain/rating.dart';
import '../../domain/rating_snapshot.dart';
import '../../providers/net_dump_provider.dart';
import '../../providers/net_job_provider.dart';
import '../../providers/net_play_details_provider.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../providers/net_player_provider.dart';
import '../../providers/net_records_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../providers/net_sync_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import '../settings/mobile_covers_switch.dart';
import 'play_stats_status.dart';

/// 同步頁（`/sync`，在分頁 shell 外面，全螢幕推上來）。
///
/// 顯示正在看的那一區（[netRegionProvider]，點最上面或左右滑卡片切換，見 [RegionPager]），登入、同步、清除都只
/// 影響這一區。未登入時按「登入 maimai DX NET」開這一區的 WebView
/// （`/sync/login?region=…`），登入完成後回到這裡自動開始同步。兩區可以同時登入。
///
/// 畫面只顯示進度和結果；cookie、各頁筆數、對不到的歌曲這類除錯資訊只寫進 log。
///
/// 已登入時也可以按「同步」（[netSyncProvider]）依序抓玩家資料、一般和宴的成績和最近
/// 遊玩紀錄，抓完存進資料庫，最後補遊玩次數（最多 3 分鐘，可以停）。同步途中可以切到另一區，原本那一區會繼續跑完；兩區不同時
/// 同步，這時另一區顯示 [_OtherJobNotice]，同步鈕不能按。
/// 這一區同步過成績之後，下面多一張 [_RatingCompareCard]。
/// 診斷版（[netDumpEnabledProvider]）多一個 [_DumpSection]。
///
/// 最下面是「在 Chrome 匯出」（[_ChromeExportCard]），給不能在 app 裡登入的玩家用。
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final region = ref.watch(netRegionProvider);
    Future<void> openLogin(NetRegion region) async {
      // 登入完成才是 true，按取消是 null。
      final loggedIn = await context.push<bool>(AppRoutes.syncLoginFor(region));
      if (!(loggedIn ?? false) || !context.mounted) return;
      // 登入會讓 netSyncProvider 重建，要在登入之後才讀，不然「同步中」會被重設掉。
      await ref.read(netSyncProvider(region).notifier).sync();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('同步 maimai DX NET')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            RegionPager(
              region: region,
              onChanged: ref.read(netRegionProvider.notifier).select,
              cardBuilder: (context, region) =>
                  _RegionCard(region: region, onLogin: () => openLogin(region)),
            ),
            const _CoversCard(),
            const _RatingCompareCard(),
            // 分享進來的檔案只有 Android 收得到。
            if (defaultTargetPlatform == TargetPlatform.android)
              const _ChromeExportCard(),
          ],
        ),
      ),
    );
  }
}

/// 一區的登入卡，上面是在等別的工作時的說明。
class _RegionCard extends ConsumerWidget {
  const _RegionCard({required this.region, required this.onLogin});

  final NetRegion region;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(netSessionProvider(region));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OtherJobNotice(region: region),
        Expanded(
          child: session == null
              ? _LoggedOutCard(region: region, onLogin: onLogin)
              : _LoggedInCard(
                  session: session,
                  onRelogin: onLogin,
                  onClear: ref.read(netSessionProvider(region).notifier).clear,
                ),
        ),
      ],
    );
  }
}

/// 說明封面會另外下載、預設只用 Wi-Fi，流量夠用的人可以直接在這裡打開行動數據。
class _CoversCard extends StatelessWidget {
  const _CoversCard();

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        key: const Key('sync-covers'),
        children: [
          Text('歌曲封面', style: AppText.heading.copyWith(color: colors.text)),
          Text(
            '同步後，app 會在背景慢慢下載你打過的歌的封面，每張約 0.1 MB。'
            '預設只用 Wi-Fi，還沒下載的先顯示色塊。',
            style: AppText.small.copyWith(color: colors.textSecondary),
          ),
          Text(
            '行動數據流量夠用的話，可以打開下面的選項，之後在「設定」也能改。',
            style: AppText.small.copyWith(color: colors.textSecondary),
          ),
          const MobileCoversSwitch(),
        ],
      ),
    );
  }
}

/// 開教學頁（`/sync/chrome`）的入口。app 裡的 WebView 不能用 LINE、X、passkey
/// 登入，這些玩家改從 Chrome 匯出。
class _ChromeExportCard extends StatelessWidget {
  const _ChromeExportCard();

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        key: const Key('sync-chrome-export'),
        children: [
          Text(
            '用 LINE、X 或 passkey 登入？',
            style: AppText.heading.copyWith(color: colors.text),
          ),
          Text(
            '這些方式不能在 app 裡登入。請改用手機的 Chrome 登入官網，'
            '匯出成績後傳給 mai-app。',
            style: AppText.small.copyWith(color: colors.textSecondary),
          ),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.syncChrome),
            icon: const Icon(Icons.ios_share),
            label: const Text('在 Chrome 匯出'),
          ),
        ],
      ),
    );
  }
}

/// 正在抓的不是 [region] 畫面上看得到的那個工作時，說明在等什麼：另一區正在同步，或這一區
/// 清除登入前送出的請求還沒回來。不顯示另一區的進度和結果。
class _OtherJobNotice extends ConsumerWidget {
  const _OtherJobNotice({required this.region});

  final NetRegion region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(netJobProvider);
    if (job == null) return const SizedBox.shrink();
    final running = switch (job.kind) {
      NetJobKind.sync => ref.watch(netSyncProvider(job.region)),
      NetJobKind.playStats =>
        (ref.watch(netPlayStatsProvider(job.region))?.running ?? false) ||
            (ref.watch(playStatsRefreshProvider(job.region))?.running ?? false),
      NetJobKind.dump =>
        ref.watch(netDumpProvider(job.region))?.running ?? false,
    };
    // 這一區自己的進度，卡片裡就有。遊玩次數的進度在別的畫面，還是要說明。
    if (running && job.region == region && job.kind != NetJobKind.playStats) {
      return const SizedBox.shrink();
    }
    final name = job.region.label;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: StatusLine.warning(
        key: const Key('sync-other-job'),
        message: switch (job.kind) {
          _ when !running => '$name上一次的工作正在停止，停下來才能再同步。',
          NetJobKind.sync => '正在同步$name，完成後才能同步${region.label}。',
          NetJobKind.playStats => '正在抓$name的遊玩次數，完成或停止後才能同步。',
          NetJobKind.dump => '正在存下$name的頁面，完成後才能同步${region.label}。',
        },
      ),
    );
  }
}

class _LoggedOutCard extends StatelessWidget {
  const _LoggedOutCard({required this.region, required this.onLogin});

  final NetRegion region;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      children: [
        Icon(Icons.login, size: 40, color: colors.textMuted),
        Text(
          '尚未登入',
          textAlign: TextAlign.center,
          style: AppText.heading.copyWith(color: colors.text),
        ),
        Text(
          '在官方網站登入 maimai DX NET（${region.label}）後，'
          '會自動開始同步。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textSecondary),
        ),
        Text(
          '兩個伺服器可以同時登入，成績分開存；切換伺服器就會換成那一邊的資料。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
        FilledButton.icon(
          onPressed: onLogin,
          icon: const Icon(Icons.open_in_browser),
          label: const Text('登入 maimai DX NET'),
        ),
      ],
    );
  }
}

class _LoggedInCard extends ConsumerWidget {
  const _LoggedInCard({
    required this.session,
    required this.onRelogin,
    required this.onClear,
  });

  final NetSession session;
  final VoidCallback onRelogin;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    return AppCard(
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            Icon(Icons.check_circle, color: colors.positive),
            Expanded(
              child: Text(
                '已登入',
                style: AppText.heading.copyWith(color: colors.text),
              ),
            ),
            Pill(label: session.region.label, tone: PillTone.positive),
          ],
        ),
        Text('登入時間 ${hhmm(session.loggedInAt)}', style: detail),
        _SyncSection(region: session.region),
        if (ref.watch(netDumpEnabledProvider))
          _DumpSection(region: session.region),
        Text(
          '同步完成前不要關掉 app。'
          '遊玩紀錄官方只提供最近 $netPlaylogLimit 筆，要定期同步才會完整。',
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onClear,
                child: const Text('清除'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: onRelogin,
                child: const Text('重新登入'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 「同步」按鈕、進度（第幾頁／共幾頁）和各段的結果：玩家資料、每個難度的成績、
/// 最近遊玩紀錄。流程在 [netSyncProvider]。
class _SyncSection extends ConsumerWidget {
  const _SyncSection({required this.region});

  final NetRegion region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final running = ref.watch(netSyncProvider(region));
    final player = ref.watch(netPlayerProvider(region));
    final records = ref.watch(netRecordsProvider(region));
    // 「補抓遊玩次數」的進度在它自己的畫面，這裡只顯示同步補的。
    final playStats = switch (ref.watch(netPlayStatsProvider(region))) {
      final s? when s.duringSync => s,
      _ => null,
    };
    final details = ref.watch(netPlayDetailsProvider(region));
    // 不管哪一區，有工作在跑就不能再開始（不並行送請求）。
    final busy = ref.watch(netJobProvider) != null;
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: busy
              ? null
              : ref.read(netSyncProvider(region).notifier).sync,
          icon: running
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
          label: Text(running ? '同步中…' : '同步'),
        ),
        if (running)
          if (playStats != null && playStats.running) ...[
            Text(
              key: const Key('sync-scores-done'),
              '成績已經存好了，正在補遊玩次數。',
              style: detail.copyWith(color: colors.positive),
            ),
            PlayStatsProgressView(region: region, state: playStats),
          ] else if (details != null && details.running) ...[
            LinearProgressIndicator(
              value: details.run.finished / details.run.total,
            ),
            Text(
              key: const Key('sync-details-progress'),
              '判定資料：已抓 ${details.run.finished}／${details.run.total} 筆',
              style: detail.merge(AppText.number),
            ),
          ] else
            _SyncProgress(player: player, records: records),
        switch (player) {
          null || AsyncLoading() => const SizedBox.shrink(),
          AsyncData(:final value) => _PlayerResult(player: value),
          AsyncError(:final error) => StatusLine.error(
            key: const Key('sync-player-error'),
            message: switch (error) {
              NetFetchException(:final message) => message,
              SyncWriteException(:final message) => message,
              _ => const NetFetchException(
                NetFetchErrorKind.unexpected,
              ).message,
            },
          ),
        },
        if (!running && player is AsyncError && records == null)
          Text('成績還沒抓，app 裡原本的成績沒有變。', style: detail),
        if (records != null) ..._recordsResults(records, detail),
        if (details?.run.error case final error?)
          StatusLine.error(
            key: const Key('sync-details-error'),
            message: '判定資料：${error.message}',
          ),
        if (playStats?.result case final result?)
          PlayStatsResultView(result: result, duringSync: true),
      ],
    );
  }

  List<Widget> _recordsResults(NetRecordsState state, TextStyle detail) => [
    if (state.error case final error?)
      StatusLine.error(
        key: const Key('sync-records-error'),
        message:
            '${error.message}'
            '${state.pages.isEmpty ? '' : '（成績抓到 ${state.pages.length}／${state.total} 頁）'}',
      ),
    if (state.saveError case final error?)
      StatusLine.error(
        key: const Key('sync-records-save-error'),
        message: error.message,
      ),
    if (state.error != null || state.saveError != null)
      Text('這次的成績沒有存進 app，原本的資料沒有變。', style: detail),
    if (state.saved case final saved?)
      _RecordsResult(state: state, saved: saved),
    if (state.plays case final plays? when !plays.running)
      _PlaysResult(state: plays),
  ];
}

/// 同步的進度條和「第幾頁／共 [netSyncPageCount] 頁」（不寫是哪一頁）。
class _SyncProgress extends StatelessWidget {
  const _SyncProgress({required this.player, required this.records});

  final AsyncValue<NetPlayer>? player;
  final NetRecordsState? records;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final records = this.records;
    // 已經抓完幾頁；null 是抓完了、正在存。
    final done = switch (records) {
      null when player?.isLoading ?? true => 0,
      null => 1,
      NetRecordsState(plays: _?) => netSyncPageCount - 1,
      NetRecordsState(saving: true) => null,
      NetRecordsState(:final currentIndex) => (currentIndex ?? 0) + 1,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        LinearProgressIndicator(
          value: (done ?? netSyncPageCount - 1) / netSyncPageCount,
        ),
        Text(
          key: const Key('sync-progress'),
          done == null ? '正在存進 app…' : '第 ${done + 1}／$netSyncPageCount 頁',
          style: AppText.small
              .merge(AppText.number)
              .copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _PlayerResult extends StatelessWidget {
  const _PlayerResult({required this.player});

  final NetPlayer player;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Container(
      key: const Key('sync-player-result'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Text(
                  player.name,
                  style: AppText.heading.copyWith(color: colors.text),
                ),
                if (player.title case final title?)
                  Text(
                    title,
                    style: AppText.small.copyWith(color: colors.textSecondary),
                  ),
              ],
            ),
          ),
          Flexible(
            child: Text(
              'Rating ${player.rating}',
              textAlign: TextAlign.end,
              style: AppText.heading
                  .merge(AppText.number)
                  .copyWith(color: colors.accent),
            ),
          ),
        ],
      ),
    );
  }
}

/// 最近遊玩紀錄的結果，跟成績分開：這裡失敗，成績還是存好了。
class _PlaysResult extends StatelessWidget {
  const _PlaysResult({required this.state});

  final NetPlaysState state;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final detail = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textSecondary);
    final saved = state.saved;
    if (saved == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          StatusLine.error(
            key: const Key('sync-plays-error'),
            message:
                '遊玩紀錄：'
                '${state.error?.message ?? state.saveError?.message ?? ''}',
          ),
          Text('成績已經存好了，只有這次的遊玩紀錄沒有存。', style: detail),
        ],
      );
    }
    return Container(
      key: const Key('sync-plays-result'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Text(
            saved.inserted == 0 ? '沒有新的遊玩紀錄' : '新增 ${saved.inserted} 筆遊玩紀錄',
            style: detail.copyWith(color: colors.positive),
          ),
        ],
      ),
    );
  }
}

/// 診斷版才有：「存下單曲頁」按鈕、進度和結果。
class _DumpSection extends ConsumerWidget {
  const _DumpSection({required this.region});

  final NetRegion region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final state = ref.watch(netDumpProvider(region));
    final running = state?.running ?? false;
    final busy = ref.watch(netJobProvider) != null;
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    final index = state?.index;
    final total = state?.total;
    final result = state?.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: busy
              ? null
              : ref.read(netDumpProvider(region).notifier).dump,
          icon: running
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_alt),
          label: Text(running ? '存下頁面中…' : '存下單曲頁'),
        ),
        if (running) ...[
          LinearProgressIndicator(
            value: index == null || total == null ? null : index / total,
          ),
          Text(
            key: const Key('sync-dump-progress'),
            index == null
                ? '準備中…'
                : '第 ${index + 1}／$total 頁（${state?.label}），每頁間隔 '
                      '${netRecordPageInterval.inSeconds} 秒',
            style: detail.merge(AppText.number),
          ),
        ],
        if (result != null) ...[
          if (result.savedFiles.isEmpty)
            const StatusLine.error(
              key: Key('sync-dump-empty'),
              message: '一頁都沒有存下來。',
            )
          else
            Text(
              key: const Key('sync-dump-saved'),
              '已存下 ${result.savedFiles.length} 頁'
              '${result.failures.isEmpty ? '，全部完成。' : '，有些頁沒存到：'}',
              style: detail.copyWith(color: colors.positive),
            ),
          for (final f in result.failures)
            StatusLine.error(message: '${f.label}：${f.message}'),
          if (result.stopped) Text('已停止，後面的頁沒有抓。', style: detail),
        ],
      ],
    );
  }
}

/// 成績存好之後的結果。
class _RecordsResult extends StatelessWidget {
  const _RecordsResult({required this.state, required this.saved});

  final NetRecordsState state;
  final SyncWriteResult saved;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final row = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textSecondary);
    return Container(
      key: const Key('sync-records-result'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Text(
            key: const Key('sync-records-saved'),
            '已更新 ${saved.savedCount} 筆成績',
            style: row.copyWith(color: colors.positive),
          ),
          // 會影響 Rating，所以要說；是哪幾首只寫進 log。
          if (saved.unmatchedSavedCount > 0)
            Text(
              key: const Key('sync-records-unmatched'),
              '有 ${saved.unmatchedSavedCount} 筆成績還沒有歌曲資料，暫時不算進 Rating。',
              style: row,
            ),
          if (state.pages.every(
            (p) => p.spec.difficulty != netUtagePage.difficulty,
          ))
            Text(utagePageWarning, style: row),
        ],
      ),
    );
  }
}

/// 「算出的 Rating」和「官方 Rating」並列，加上差值：用來檢查新曲判定、定數和
/// 抓到的成績對不對。從資料庫讀，沒登入也看得到；這一區沒有成績就不顯示。
class _RatingCompareCard extends ConsumerWidget {
  const _RatingCompareCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(userDataProvider).value;
    if (data == null || !data.hasRecords) return const SizedBox.shrink();
    final colors = MaiColors.of(context);
    final note = AppText.small.copyWith(color: colors.textMuted);
    final computed = computeB50(data.bestRecords).total;
    final player = data.player;
    final lastSync = data.lastSync;
    String at(DateTime t) => '${formatMonthDay(t)} ${hhmm(t)}';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppCard(
        key: const Key('sync-rating-compare'),
        spacing: AppSpacing.sm,
        children: [
          Text(
            'Rating 核對（${data.region.label}）',
            style: AppText.heading.copyWith(color: colors.text),
          ),
          ValueRow(label: '算出的 Rating', value: '$computed'),
          ValueRow(
            label: '官方 Rating',
            value: player == null ? '還沒抓' : '${player.officialRating}',
          ),
          if (player != null)
            ValueRow(
              label: '差值（算出 − 官方）',
              value: formatSignedDelta(computed - player.officialRating),
              color: computed == player.officialRating
                  ? colors.positive
                  : colors.negative,
            ),
          Text(
            [
              if (lastSync != null) '成績 ${at(lastSync)} 抓取',
              if (player != null) '玩家資料 ${at(player.fetchedAt)} 抓取',
            ].join('，'),
            style: note.merge(AppText.number),
          ),
          Text(
            player == null ? '同步後就能比對。' : '兩次抓取之間有遊玩的話，數字會對不上，請再同步一次。',
            style: note,
          ),
        ],
      ),
    );
  }
}
