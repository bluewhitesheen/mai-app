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
import '../../providers/net_player_provider.dart';
import '../../providers/net_records_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';

/// 同步頁（`/sync`，在分頁 shell 外面，全螢幕推上來）。
///
/// 未登入時先選伺服器（國際版／日版，會存起來），按「登入 maimai DX NET」用
/// 選到的區域開 WebView（`/sync/login?region=…`），登入完成後回到這裡，顯示
/// 「已登入」、session 的區域和讀到的 cookie 名稱（不顯示值）。已登入時不能切換
/// 區域，要換先「清除」；不做同時登入兩區。
///
/// 已登入時可以「抓取玩家資料」（[netPlayerProvider]）和「抓取成績」
/// （[netRecordsProvider]，成績存好後接著抓最近遊玩紀錄），抓完存進資料庫。兩個按鈕不會同時送請求。
/// 這一區同步過成績之後，下面多一張 [_RatingCompareCard]。
/// 診斷版（[netDumpEnabledProvider]）多一個 [_DumpSection]。
///
/// 最下面是「在 Chrome 匯出」（[_ChromeExportCard]），給不能在 app 裡登入的玩家用。
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(netSessionProvider);
    final region = ref.watch(activeNetRegionProvider);
    void openLogin() => context.push(AppRoutes.syncLoginFor(region));
    return Scaffold(
      appBar: AppBar(title: const Text('同步 maimai DX NET')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            if (session == null)
              _LoggedOutCard(
                region: region,
                onRegionChanged: ref.read(netRegionProvider.notifier).select,
                onLogin: openLogin,
              )
            else
              _LoggedInCard(
                session: session,
                onRelogin: openLogin,
                onClear: () => ref.read(netSessionProvider.notifier).clear(),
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

class _LoggedOutCard extends StatelessWidget {
  const _LoggedOutCard({
    required this.region,
    required this.onRegionChanged,
    required this.onLogin,
  });

  final NetRegion region;
  final ValueChanged<NetRegion> onRegionChanged;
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
        Text('伺服器', style: AppText.small.copyWith(color: colors.textSecondary)),
        Segmented<NetRegion>(
          value: region,
          onChanged: onRegionChanged,
          options: [
            for (final r in NetRegion.values) SegmentOption(r, r.label),
          ],
        ),
        Text(
          '在官方網站登入 maimai DX NET（${region.label}）後，'
          'app 會讀取登入資訊。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textSecondary),
        ),
        Text(
          '兩個伺服器的成績分開存，切換伺服器就會換成那一邊的資料。',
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
        // 登入中的區域固定是 session 的區域；要換區域先清除再選。
        Text(
          '伺服器 ${session.region.label}（${session.region.host}），'
          '要換伺服器請先清除。',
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
        const _PlayerSection(),
        const _RecordsSection(),
        if (ref.watch(netDumpEnabledProvider)) const _DumpSection(),
        Text(
          '先抓玩家資料再抓成績，官方 Rating 才會一起記進走勢。'
          '抓成績時會一起抓最近遊玩紀錄，官方只提供最近 $netPlaylogLimit 筆，'
          '要定期同步才會完整。'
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

/// 「抓取玩家資料」按鈕和結果（loading／錯誤／玩家名稱與 Rating）。
class _PlayerSection extends ConsumerWidget {
  const _PlayerSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(netPlayerProvider);
    final loading = result?.isLoading ?? false;
    final recordsRunning = ref.watch(netRecordsProvider)?.running ?? false;
    final dumping = ref.watch(netDumpProvider)?.running ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: loading || recordsRunning || dumping
              ? null
              : () => ref.read(netPlayerProvider.notifier).fetch(),
          icon: loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download),
          label: Text(loading ? '抓取中…' : '抓取玩家資料'),
        ),
        switch (result) {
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

/// 「抓取成績」按鈕、進度（第幾頁／共幾頁）、錯誤和每個難度抓到幾筆；
/// 接著抓的最近遊玩紀錄另外顯示（[_PlaysResult]）。
class _RecordsSection extends ConsumerWidget {
  const _RecordsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final state = ref.watch(netRecordsProvider);
    final running = state?.running ?? false;
    final playerLoading = ref.watch(netPlayerProvider)?.isLoading ?? false;
    final dumping = ref.watch(netDumpProvider)?.running ?? false;
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: running || playerLoading || dumping
              ? null
              : () => ref.read(netRecordsProvider.notifier).fetch(),
          icon: running
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.library_music),
          label: Text(running ? '抓取成績中…' : '抓取成績'),
        ),
        if (state != null && running) ...[
          LinearProgressIndicator(
            value: state.total == 0 ? null : state.pages.length / state.total,
          ),
          Text(
            key: const Key('sync-records-progress'),
            state.saving
                ? '抓完了，正在存進 app…'
                : state.plays != null
                ? '成績存好了，正在抓最近遊玩紀錄…'
                : state.currentIndex == null
                ? '準備中…'
                : '第 ${state.currentIndex! + 1}／${state.total} 頁'
                      '（${state.currentLabel}），每頁間隔 '
                      '${netRecordPageInterval.inSeconds} 秒',
            style: detail.merge(AppText.number),
          ),
        ],
        if (state?.error case final error?)
          StatusLine.error(
            key: const Key('sync-records-error'),
            message:
                '${error.message}'
                '${state!.pages.isEmpty ? '' : '（已抓到 ${state.pages.length}／${state.total} 頁）'}',
          ),
        if (state?.saveError case final error?)
          StatusLine.error(
            key: const Key('sync-records-save-error'),
            message: error.message,
          ),
        if (state?.error != null || state?.saveError != null)
          Text('這次的成績沒有存進 app，原本的資料沒有變。', style: detail),
        if (state != null && state.pages.isNotEmpty)
          _RecordsResult(state: state),
        if (state?.plays case final plays? when !plays.running)
          _PlaysResult(state: plays),
      ],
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
            if (saved.utageCount > 0)
              Text('宴 ${saved.utageCount} 筆，不算進 Rating。', style: detail),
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

/// 診斷版才有：「存下遊玩紀錄頁」按鈕、進度和結果。
class _DumpSection extends ConsumerWidget {
  const _DumpSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final state = ref.watch(netDumpProvider);
    final running = state?.running ?? false;
    final otherRunning =
        (ref.watch(netPlayerProvider)?.isLoading ?? false) ||
        (ref.watch(netRecordsProvider)?.running ?? false);
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    final index = state?.index;
    final total = state?.total;
    final result = state?.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: running || otherRunning
              ? null
              : () => ref.read(netDumpProvider.notifier).dump(),
          icon: running
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_alt),
          label: Text(running ? '存下頁面中…' : '存下遊玩紀錄頁'),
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
    // 換伺服器時 value 會先留著上一區的資料，不要顯示。
    if (data == null ||
        !data.hasRecords ||
        data.region != ref.watch(activeNetRegionProvider)) {
      return const SizedBox.shrink();
    }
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
            player == null ? '抓取玩家資料後就能比對。' : '兩次抓取之間有遊玩的話，數字會對不上，請兩個都重抓。',
            style: note,
          ),
        ],
      ),
    );
  }
}
