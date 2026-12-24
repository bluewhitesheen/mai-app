import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_client.dart';
import '../../data/net/net_player_parser.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../data/net/net_record_parser.dart';
import '../../data/net/net_records_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/net_session.dart';
import '../../data/sync/sync_writer.dart';
import '../../domain/dates.dart';
import '../../domain/rating.dart';
import '../../domain/rating_trend.dart';
import '../../providers/net_dump_provider.dart';
import '../../providers/net_job_provider.dart';
import '../../providers/net_play_stats_provider.dart';
import '../../providers/net_player_provider.dart';
import '../../providers/net_records_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../providers/net_sync_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'play_stats_status.dart';

/// 同步頁（`/sync`，在分頁 shell 外面，全螢幕推上來）。
///
/// 顯示正在看的那一區（[netRegionProvider]，最上面可以切換），登入、同步、清除都只
/// 影響這一區。未登入時按「登入 maimai DX NET」開這一區的 WebView
/// （`/sync/login?region=…`），登入完成後回到這裡，顯示「已登入」和讀到的 cookie
/// 名稱（不顯示值）。兩區可以同時登入。
///
/// 已登入時按「同步」（[netSyncProvider]）依序抓玩家資料、一般和宴的成績和最近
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
    final session = ref.watch(netSessionProvider(region));
    void openLogin() => context.push(AppRoutes.syncLoginFor(region));
    return Scaffold(
      appBar: AppBar(title: const Text('同步 maimai DX NET')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Segmented<NetRegion>(
              value: region,
              onChanged: ref.read(netRegionProvider.notifier).select,
              options: [
                for (final r in NetRegion.values) SegmentOption(r, r.label),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _OtherJobNotice(region: region),
            if (session == null)
              _LoggedOutCard(region: region, onLogin: openLogin)
            else
              _LoggedInCard(
                session: session,
                onRelogin: openLogin,
                onClear: ref.read(netSessionProvider(region).notifier).clear,
              ),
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
          'app 會讀取登入資訊。',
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
    final names = session.cookieNames;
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
        Text(
          '伺服器 ${session.region.label}（${session.region.host}）',
          style: detail,
        ),
        Text('登入時間 ${hhmm(session.loggedInAt)}', style: detail),
        Text(
          'Cookie ${session.cookies.length} 個（名稱 ${names.length} 種）',
          style: detail.merge(AppText.number),
        ),
        // 只列名稱；值是登入憑證，不顯示。
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [for (final name in names) Pill(label: name)],
        ),
        _SyncSection(region: session.region),
        if (ref.watch(netDumpEnabledProvider))
          _DumpSection(region: session.region),
        Text(
          '會依序抓玩家資料、成績和最近遊玩紀錄，抓完前不要關掉 app。'
          '最後再補遊玩次數，最多 3 分鐘，可以隨時停止。'
          '遊玩紀錄官方只提供最近 $netPlaylogLimit 筆，要定期同步才會完整。'
          '登入資訊只放在記憶體，關掉 app 就會清掉；抓到的資料會留著。',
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
    if (state.pages.isNotEmpty) _RecordsResult(state: state),
    if (state.plays case final plays? when !plays.running)
      _PlaysResult(state: plays),
  ];
}

/// 同步的進度條和「第幾頁／共 [netSyncPageCount] 頁」。
class _SyncProgress extends StatelessWidget {
  const _SyncProgress({required this.player, required this.records});

  final AsyncValue<NetPlayer>? player;
  final NetRecordsState? records;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final records = this.records;
    // done：已經抓完幾頁；label：正在抓（或等著要抓）的頁面，null 是正在存。
    final (int done, String? label) = switch (records) {
      null when player?.isLoading ?? true => (0, '玩家資料'),
      null => (1, netRecordPages.first.label),
      NetRecordsState(plays: _?) => (netSyncPageCount - 1, '最近遊玩紀錄'),
      NetRecordsState(saving: true) => (netSyncPageCount - 1, null),
      NetRecordsState(:final currentIndex, :final currentLabel) => (
        (currentIndex ?? 0) + 1,
        currentLabel ?? netRecordPages.first.label,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        LinearProgressIndicator(value: done / netSyncPageCount),
        Text(
          key: const Key('sync-progress'),
          label == null
              ? '成績抓完了，正在存進 app…'
              : '第 ${done + 1}／$netSyncPageCount 頁（$label），每頁間隔 '
                    '${netRecordPageInterval.inSeconds} 秒',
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
          if (saved.total == 0)
            Text('官方頁面上沒有遊玩紀錄', style: detail)
          else ...[
            Text('最近遊玩紀錄 ${saved.total} 筆', style: detail),
            if (saved.unmatchedCount > 0)
              Text('對不到歌曲資料 ${saved.unmatchedCount} 筆，照樣存著。', style: detail),

            Text(
              saved.inserted == 0
                  ? '已存進 app：沒有新的遊玩紀錄'
                  : '已存進 app：新增 ${saved.inserted} 筆遊玩紀錄',
              style: detail.copyWith(color: colors.positive),
            ),
          ],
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

class _RecordsResult extends StatelessWidget {
  const _RecordsResult({required this.state});

  final NetRecordsState state;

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
          for (final page in state.pages)
            Text(
              '${page.spec.label}：${page.records.length} 首，'
              '有成績 ${page.playedCount} 筆',
              style: row,
            ),
          if (state.saved != null &&
              state.pages.every(
                (p) => p.spec.difficulty != netUtagePage.difficulty,
              ))
            Text(utagePageWarning, style: row),
          Text(
            '共 ${state.recordCount} 首，有成績 ${state.playedCount} 筆',
            style: AppText.body
                .merge(AppText.number)
                .copyWith(color: colors.text),
          ),
          if (state.saved case final saved?) ...[
            _UnmatchedList(
              unmatched: saved.unmatched,
              savedCount: saved.unmatchedSavedCount,
            ),
            Text(
              key: const Key('sync-records-saved'),
              '已存進 app：${saved.savedCount} 筆成績',
              style: row.copyWith(color: colors.positive),
            ),
          ],
        ],
      ),
    );
  }
}

/// 對不到歌曲資料的譜面：筆數、曲名和頁面上的原始類別（最多列 [_maxShown] 首，
/// 曲名和類別都一樣的只列一次）。
class _UnmatchedList extends StatelessWidget {
  const _UnmatchedList({required this.unmatched, required this.savedCount});

  final List<NetRecord> unmatched;

  /// [unmatched] 裡有成績、照樣存起來的筆數。
  final int savedCount;

  static const _maxShown = 10;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.small.copyWith(color: colors.textSecondary);
    if (unmatched.isEmpty) {
      return Text('全部都對得到歌曲資料', style: style);
    }
    final songs = {for (final r in unmatched) (r.title, r.category)}.toList();
    return Column(
      key: const Key('sync-records-unmatched'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Text(
          '對不到歌曲資料 ${unmatched.length} 筆（${songs.length} 首）：',
          style: style.merge(AppText.number),
        ),
        for (final (title, category) in songs.take(_maxShown))
          Text(
            category == null ? '・$title' : '・$title（類別：$category）',
            style: style,
          ),
        if (songs.length > _maxShown)
          Text('…還有 ${songs.length - _maxShown} 首', style: style),
        if (savedCount > 0)
          Text(
            '其中 $savedCount 筆有成績，會先存著，但不算進 Rating。',
            style: style.merge(AppText.number),
          ),
      ],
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
