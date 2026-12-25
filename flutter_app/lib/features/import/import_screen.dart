import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/import/import_writer.dart';
import '../../data/net/net_records_fetcher.dart';
import '../../domain/dates.dart';
import '../../domain/tab_preferences.dart';
import '../../providers/import_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/tab_preferences_provider.dart';
import '../../widgets/widgets.dart';

/// 匯入頁（`/import`，在分頁 shell 外面，全螢幕推上來）：收到分享進來的成績檔時由
/// `MaiApp` 打開，先顯示檔案內容，按「匯入」才寫進資料庫（[importProvider]）。
///
/// 開著時又收到新檔，內容直接換成新的。寫入中不能返回。
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  /// 最後一個不是 null 的狀態：關掉頁面時狀態馬上變成 null，退場動畫還要畫。
  ImportState? _shown;

  /// 先拿好，[dispose] 裡不能用 `ref`。
  late final ImportNotifier _import;

  /// 已經從 [_leave] 離開，檔案忘掉了。
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _import = ref.read(importProvider.notifier);
  }

  @override
  void dispose() {
    // 不是從 [_leave] 離開的（別的程式把這一頁關掉）也要忘掉檔案。不然狀態一直不是
    // null，`MaiApp` 之後收到分享就不會再打開這一頁。dispose 裡不能改 provider，
    // 所以晚一點。
    if (!_left) scheduleMicrotask(_import.dismiss);
    super.dispose();
  }

  /// 離開這一頁，一律走這裡：先忘掉檔案再換頁（[go]）。反過來的話，換頁途中收到的
  /// 新檔會被一起忘掉。
  void _leave(VoidCallback go) {
    _left = true;
    _import.dismiss();
    go();
  }

  void _close() {
    if (context.canPop()) {
      _leave(() => context.pop());
    } else {
      _returnToTabs();
    }
  }

  Future<void> _returnToTabs() async {
    final entries = await ref.read(tabPreferencesProvider.future);
    if (!mounted || _left) return;
    final visible = entries
        .where((entry) => entry.visible)
        .map((entry) => entry.tab);
    final target = visible.contains(AppTab.home) ? AppTab.home : visible.first;
    _leave(() => context.go(AppRoutes.locationForTab(target)));
  }

  /// 看教學。玩家常常就是從教學頁去 Chrome 的，下面已經有教學頁就直接回去，不要再
  /// 疊一頁；沒有就把這一頁換成教學頁。
  void _openGuide() {
    final below = GoRouter.of(context)
        .routerDelegate
        .currentConfiguration
        .matches
        .any((m) => m.matchedLocation == AppRoutes.syncChrome);
    _leave(
      () =>
          below ? context.pop() : context.pushReplacement(AppRoutes.syncChrome),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _shown = ref.watch(importProvider) ?? _shown;
    final homeVisible = ref
        .watch(tabPreferencesProvider)
        .value
        ?.any((entry) => entry.tab == AppTab.home && entry.visible);
    final writing = state is ImportPreview && state.writing;
    return PopScope(
      // 系統返回和左上角的關閉都先攔下來，由 [_close] 離開。
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !writing) _close();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('匯入成績')),
        body: SafeArea(
          child: ListView(
            // 換到另一種畫面就從最上面開始看。
            key: ValueKey(state.runtimeType),
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              if (state?.previous case final previous?)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: Text(
                    key: const Key('import-previous'),
                    '$previous現在顯示的是剛收到的新檔案。',
                    style: AppText.small.copyWith(
                      color: MaiColors.of(context).textSecondary,
                    ),
                  ),
                ),
              switch (state) {
                null => const LoadingHint(loading: false, text: '沒有要匯入的檔案'),
                ImportReading() => const LoadingHint(
                  loading: true,
                  text: '正在讀取檔案…',
                ),
                ImportFailed(:final message) => _FailedCard(
                  message: message,
                  onGuide: _openGuide,
                ),
                ImportPreview() => _PreviewCard(
                  state: state,
                  onCancel: _close,
                  onImport: _import.confirm,
                ),
                ImportDone() => _DoneCard(
                  state: state,
                  onHome: homeVisible == null ? null : _returnToTabs,
                  homeLabel: homeVisible == false ? '返回分頁' : '看首頁',
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _FailedCard extends StatelessWidget {
  const _FailedCard({required this.message, required this.onGuide});

  final String message;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      key: const Key('import-failed'),
      children: [
        Text('這個檔案不能匯入', style: AppText.heading.copyWith(color: colors.text)),
        StatusLine.error(message: message),
        Text(
          'app 裡的資料沒有變。',
          style: AppText.small.copyWith(color: colors.textSecondary),
        ),
        OutlinedButton(onPressed: onGuide, child: const Text('看匯出教學')),
      ],
    );
  }
}

class _PreviewCard extends ConsumerWidget {
  const _PreviewCard({
    required this.state,
    required this.onCancel,
    required this.onImport,
  });

  final ImportPreview state;
  final VoidCallback onCancel;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final note = AppText.small.copyWith(color: colors.textSecondary);
    final file = state.file;
    final region = file.region;
    final busy = ref.watch(syncBusyProvider);
    final switches = ref.watch(netRegionProvider) != region;
    return AppCard(
      key: const Key('import-preview'),
      children: [
        Text(
          file.player.name,
          style: AppText.title.copyWith(color: colors.text),
        ),
        Column(
          spacing: AppSpacing.sm,
          children: [
            ValueRow(
              label: '官方 Rating',
              value: '${file.player.rating}',
              color: colors.accent,
            ),
            ValueRow(label: '伺服器', value: region.label),
            ValueRow(label: '抓取時間', value: dateTimeLabel(state.takenAt)),
            ValueRow(label: '有成績的譜面', value: '${file.playedCount} 筆'),
            ValueRow(label: '最近遊玩紀錄', value: '${file.plays.length} 筆'),
          ],
        ),
        if (file.utageFailed)
          const StatusLine.warning(message: utagePageWarning),
        for (final w in _warnings(state)) StatusLine.warning(message: w),
        if (switches && !state.writing)
          Text('匯入後會切換到${region.label}。', style: note),
        if (state.error case final error?) ...[
          StatusLine.error(
            key: const Key('import-error'),
            message: error.message,
          ),
          Text('沒有匯入，app 裡的資料沒有變。', style: note),
        ],
        if (busy) Text('app 正在同步，等它完成才能匯入。', style: note),
        Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: state.writing ? null : onCancel,
                child: const Text('取消'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: state.writing || busy ? null : onImport,
                child: Text(state.writing ? '匯入中…' : '匯入'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static List<String> _warnings(ImportPreview state) {
    final file = state.file;
    final plan = state.plan;
    final savedName = plan.savedPlayerName;
    return [
      if (savedName != null && savedName != file.player.name)
        '這個檔案的玩家跟 app 裡${file.region.label}的「$savedName」不同。'
            '如果是不同帳號，匯入後兩個帳號的資料會混在一起；只是改了名字就沒關係。',
      switch (plan.records) {
        FileAge.newer =>
          plan.writesPlayer ? null : 'app 裡的玩家資料比較新，玩家名稱和官方 Rating 不會變。',
        FileAge.same => '這個檔案已經匯入過，再匯入一次成績不會變。',
        FileAge.older =>
          '這個檔案比 app 裡的成績舊（上次同步 ${dateTimeLabel(plan.lastSync!)}）。'
              '成績不會變，只會補上沒存過的遊玩紀錄'
              '${plan.writesPlayer ? '，並更新玩家名稱和官方 Rating' : ''}。',
      },
      // 有存過成績才會被蓋掉；判斷成不寫成績的，上面已經說明了。
      if (state.clockAhead && plan.writesRecords && plan.lastSync != null)
        '這個檔案的時間比現在晚，可能是手機的時鐘不準，沒辦法判斷它和 app 裡的成績哪個比較新。'
            '匯入可能會蓋掉較新的成績；不確定的話，請回 Chrome 重新匯出。',
      if (state.stale) '這個檔案超過 ${importStaleAfter.inDays} 天了，後來玩的不在裡面。',
    ].nonNulls.toList();
  }
}

class _DoneCard extends StatelessWidget {
  const _DoneCard({
    required this.state,
    required this.onHome,
    required this.homeLabel,
  });

  final ImportDone state;
  final VoidCallback? onHome;
  final String homeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final note = AppText.small.copyWith(color: colors.textSecondary);
    final result = state.result;
    final region = result.region.label;
    final records = result.records;
    final plays = result.plays;
    return AppCard(
      key: const Key('import-done'),
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            Icon(Icons.check_circle, color: colors.positive),
            Expanded(
              child: Text(
                '匯入完成',
                style: AppText.heading.copyWith(color: colors.text),
              ),
            ),
            Pill(label: region, tone: PillTone.positive),
          ],
        ),
        Column(
          spacing: AppSpacing.sm,
          children: [
            if (records != null) ...[
              ValueRow(label: '新增成績', value: '${result.addedRecords} 筆'),
              ValueRow(label: '更新成績', value: '${result.updatedRecords} 筆'),
            ],
            ValueRow(label: '新增遊玩紀錄', value: '${plays.inserted} 筆'),
            if (records != null) ...[
              ValueRow(label: '算出的 Rating', value: '${records.b50.total}'),
              ValueRow(label: '官方 Rating', value: '${result.officialRating}'),
            ],
          ],
        ),
        if (records == null)
          Text(
            result.plan.records == FileAge.same
                ? '這個檔案已經匯入過，成績沒有變。'
                : '這個檔案比 app 裡的成績舊，成績沒有變。',
            style: note,
          ),
        if (records != null && records.unmatchedSavedCount > 0)
          Text(
            '有 ${records.unmatchedSavedCount} 筆成績對不到歌曲資料，'
            '會先存著，但不算進 Rating。',
            style: note,
          ),
        if (plays.unmatchedCount > 0)
          Text('有 ${plays.unmatchedCount} 筆遊玩紀錄對不到歌曲資料，照樣存著。', style: note),
        Text('現在顯示$region的資料。', style: note),
        FilledButton(onPressed: onHome, child: Text(homeLabel)),
      ],
    );
  }
}
