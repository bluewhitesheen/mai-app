import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_records_fetcher.dart';
import '../data/sync/sync_writer.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_player_provider.dart';
import 'net_session_provider.dart';
import 'user_data_provider.dart';

/// 抓成績用的實作（widget 測試換成假的）。
final netRecordsFetcherProvider = Provider<NetRecordsFetcher>(
  (ref) => HttpNetRecordsFetcher(),
);

/// 同步頁「抓取成績」的狀態。
@immutable
class NetRecordsState {
  const NetRecordsState({
    required this.total,
    this.running = false,
    this.currentIndex,
    this.currentLabel,
    this.pages = const [],
    this.error,
    this.saving = false,
    this.saved,
    this.saveError,
  });

  /// 總頁數。
  final int total;
  final bool running;

  /// 正在抓第幾頁（0 起算）；沒在抓是 null。
  final int? currentIndex;

  /// 正在抓的難度名稱。
  final String? currentLabel;

  /// 已經抓完的頁面。
  final List<NetRecordPageResult> pages;

  /// 停下來的原因；成功是 null。
  final NetFetchException? error;

  /// 抓完了，正在寫進資料庫（[running] 也是 true）。
  final bool saving;

  /// 寫進資料庫的結果；還沒寫、或沒寫成功是 null。
  final SyncWriteResult? saved;

  /// 抓完了但沒寫進去的原因。
  final SyncWriteException? saveError;

  int get recordCount => pages.fold(0, (n, p) => n + p.records.length);
  int get playedCount => pages.fold(0, (n, p) => n + p.playedCount);

  NetRecordsState copyWith({
    int? currentIndex,
    String? currentLabel,
    List<NetRecordPageResult>? pages,
  }) => NetRecordsState(
    total: total,
    running: running,
    currentIndex: currentIndex ?? this.currentIndex,
    currentLabel: currentLabel ?? this.currentLabel,
    pages: pages ?? this.pages,
    error: error,
  );
}

/// 同步頁「抓取成績」：null 是還沒抓。五個難度都抓完才寫進資料庫
/// （[writeSyncedRecords]），中途出錯或取消就不寫。換 session（清除、重新登入）就回到
/// null，正在抓的也不再送下一個請求。
final netRecordsProvider =
    NotifierProvider<NetRecordsNotifier, NetRecordsState?>(
      NetRecordsNotifier.new,
    );

class NetRecordsNotifier extends Notifier<NetRecordsState?> {
  @override
  NetRecordsState? build() {
    ref.watch(netSessionProvider);
    return null;
  }

  /// 抓一次並存起來。沒登入、正在抓、或正在抓玩家資料（不並行送請求）就什麼都不做。
  Future<void> fetch() async {
    final session = ref.read(netSessionProvider);
    if (session == null || (state?.running ?? false)) return;
    if (ref.read(netPlayerProvider)?.isLoading ?? false) return;

    // 抓的期間清除或重新登入了：之後的結果屬於舊的 session，丟掉。
    bool stale() =>
        !ref.mounted || !identical(ref.read(netSessionProvider), session);

    // 寫入期間換 session 的話 ref 就不能用了，但已經寫進去的還是要讓畫面更新。
    final container = ref.container;
    final fetcher = ref.read(netRecordsFetcherProvider);
    final total = netRecordPages.length;
    state = NetRecordsState(total: total, running: true);

    NetRecordsResult result;
    try {
      result = await fetcher.fetchRecords(
        session,
        isCancelled: stale,
        onPageStart: (i, spec) {
          if (stale()) return;
          state = state?.copyWith(currentIndex: i, currentLabel: spec.label);
        },
        onPageDone: (page) {
          if (stale()) return;
          final s = state;
          if (s != null) state = s.copyWith(pages: [...s.pages, page]);
        },
      );
    } catch (e) {
      // fetcher 照理不丟例外；保險起見不讓 app 當掉，log 只印型別。
      debugPrint('[sync] fetch records failed: ${e.runtimeType}');
      result = NetRecordsResult(
        pages: state?.pages ?? const [],
        error: const NetFetchException(NetFetchErrorKind.unexpected),
      );
    }
    // 抓的時候 running 的狀態裡有進度；結束時整個換掉。
    if (stale()) return;

    if (result.error case final error?) {
      state = NetRecordsState(total: total, pages: result.pages, error: error);
      return;
    }

    // 五個難度都抓完才寫；寫入失敗會整個復原，資料庫維持原狀。
    state = NetRecordsState(
      total: total,
      running: true,
      saving: true,
      pages: result.pages,
    );
    SyncWriteResult? saved;
    SyncWriteException? saveError;
    try {
      await ref.read(catalogImportProvider.future);
      if (stale()) return;
      saved = await writeSyncedRecords(
        ref.read(appDatabaseProvider),
        region: session.region,
        pages: result.pages,
        syncedAt: DateTime.now(),
        // 只用這次登入抓到的，不拿資料庫裡以前的。
        officialRating: ref.read(netPlayerProvider)?.value?.rating,
        isCancelled: stale,
      );
      debugPrint(
        '[sync] records: saved ${saved.savedCount}, '
        '${saved.unmatched.length} unmatched',
      );
      container.invalidate(userDataProvider);
    } on SyncWriteException catch (e) {
      debugPrint('[sync] records: not saved: $e');
      saveError = e;
    }
    if (stale()) return;
    state = NetRecordsState(
      total: total,
      pages: result.pages,
      saved: saved,
      saveError: saveError,
    );
  }
}
