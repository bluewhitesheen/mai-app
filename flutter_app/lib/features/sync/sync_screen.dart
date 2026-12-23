import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_client.dart';
import '../../data/net/net_player_parser.dart';
import '../../data/net/net_record_parser.dart';
import '../../data/net/net_records_fetcher.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/net_session.dart';
import '../../domain/dates.dart';
import '../../providers/net_player_provider.dart';
import '../../providers/net_records_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../widgets/widgets.dart';

/// 同步頁（`/sync`，在分頁 shell 外面，全螢幕推上來）。
///
/// 目前（T12）只做到登入：未登入時先選伺服器（國際版／日版，T12b），
/// 按「登入 maimai DX NET」用選到的區域開 WebView（`/sync/login?region=…`），
/// 登入完成後回到這裡，顯示「已登入」、session 的區域和讀到的 cookie 名稱
/// （不顯示值）。已登入時不能切換區域，要換先「清除」；不做同時登入兩區。
/// 已登入時可以「抓取玩家資料」（T13，[netPlayerProvider]），顯示玩家名稱和
/// Rating；也可以「抓取成績」（T14，[netRecordsProvider]），顯示進度和每個難度
/// 抓到幾筆（還不寫資料庫，T17）。兩個按鈕不會同時送請求。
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
          ],
        ),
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
          '抓取成績還在開發中，目前 app 裡的資料都是假資料。',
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

class _LoggedInCard extends StatelessWidget {
  const _LoggedInCard({
    required this.session,
    required this.onRelogin,
    required this.onClear,
  });

  final NetSession session;
  final VoidCallback onRelogin;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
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
        Text(
          '抓取成績還在開發中，登入資訊只放在記憶體，關掉 app 就會清掉。',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: loading || recordsRunning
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
          AsyncError(:final error) => _ErrorLine(
            key: const Key('sync-player-error'),
            message: error is NetFetchException
                ? error.message
                : const NetFetchException(NetFetchErrorKind.unexpected).message,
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
          Text(
            'Rating ${player.rating}',
            style: AppText.heading
                .merge(AppText.number)
                .copyWith(color: colors.accent),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Icon(Icons.error_outline, size: 20, color: colors.negative),
        Expanded(
          child: Text(
            message,
            style: AppText.small.copyWith(color: colors.negative),
          ),
        ),
      ],
    );
  }
}

/// 「抓取成績」按鈕、進度（第幾頁／共幾頁）、錯誤和每個難度抓到幾筆。
class _RecordsSection extends ConsumerWidget {
  const _RecordsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final state = ref.watch(netRecordsProvider);
    final running = state?.running ?? false;
    final playerLoading = ref.watch(netPlayerProvider)?.isLoading ?? false;
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: running || playerLoading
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
            state.currentIndex == null
                ? '準備中…'
                : '第 ${state.currentIndex! + 1}／${state.total} 頁'
                      '（${state.currentLabel}），每頁間隔 '
                      '${netRecordPageInterval.inSeconds} 秒',
            style: detail.merge(AppText.number),
          ),
        ],
        if (state?.error case final error?)
          _ErrorLine(
            key: const Key('sync-records-error'),
            message:
                '${error.message}'
                '${state!.pages.isEmpty ? '' : '（已抓到 ${state.pages.length}／${state.total} 頁）'}',
          ),
        if (state != null && state.pages.isNotEmpty)
          _RecordsResult(state: state),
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
          if (state.unmatched case final unmatched?)
            _UnmatchedList(unmatched: unmatched),
          Text(
            '成績還不會存進 app（之後的版本才會）。',
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// 對不到歌曲資料的譜面：筆數和曲名（最多列 [_maxShown] 首，曲名不重複）。
class _UnmatchedList extends StatelessWidget {
  const _UnmatchedList({required this.unmatched});

  final List<NetRecord> unmatched;

  static const _maxShown = 10;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final style = AppText.small.copyWith(color: colors.textSecondary);
    if (unmatched.isEmpty) {
      return Text('全部都對得到歌曲資料', style: style);
    }
    final titles = {for (final r in unmatched) r.title}.toList();
    return Column(
      key: const Key('sync-records-unmatched'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Text(
          '對不到歌曲資料 ${unmatched.length} 筆（${titles.length} 首）：',
          style: style.merge(AppText.number),
        ),
        for (final t in titles.take(_maxShown)) Text('・$t', style: style),
        if (titles.length > _maxShown)
          Text('…還有 ${titles.length - _maxShown} 首', style: style),
      ],
    );
  }
}
