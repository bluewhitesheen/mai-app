import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_playlog_fetcher.dart';
import '../data/net/net_playlog_parser.dart';
import '../data/net/net_records_fetcher.dart';
import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';
import '../data/sync/sync_writer.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'import_provider.dart';
import 'net_job_provider.dart';
import 'net_player_provider.dart';
import 'net_session_provider.dart';
import 'user_data_provider.dart';

/// 抓成績用的實作（widget 測試換成假的）。
final netRecordsFetcherProvider = Provider<NetRecordsFetcher>(
  (ref) => HttpNetRecordsFetcher(),
);

/// 抓最近遊玩紀錄用的實作（widget 測試換成假的）。
final netPlaylogFetcherProvider = Provider<NetPlaylogFetcher>(
  (ref) => HttpNetPlaylogFetcher(),
);

/// 最近遊玩紀錄的狀態，成績存好之後才有。失敗不影響已經存好的成績。
@immutable
class NetPlaysState {
  const NetPlaysState({
    this.saved,
    this.error,
    this.saveError,
    this.listed = const [],
  });

  /// 存進資料庫的結果；還沒存、或沒存成功是 null。
  final SyncPlaysResult? saved;

  /// 頁面上的每一筆，存好之後接著抓明細用。
  final List<NetPlay> listed;

  /// 沒抓到的原因。
  final NetFetchException? error;

  /// 抓到了但沒存進去的原因。
  final SyncWriteException? saveError;

  /// 還在存。
  bool get running => saved == null && error == null && saveError == null;
}

/// 同步第二段（成績）的狀態。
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
    this.plays,
    this.unchanged = false,
  });

  /// 成績清單的總頁數（不含最近遊玩紀錄頁）。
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

  /// 最近遊玩紀錄；成績還沒存好（或沒存成功）是 null，就不會存。
  final NetPlaysState? plays;

  /// 上次完整同步後沒有再玩，所以這次沒抓成績（[saved] 是 null）。
  final bool unchanged;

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

/// 某一區同步第二段（成績），由 `netSyncProvider` 觸發：null 是還沒抓。
///
/// 先抓最近遊玩紀錄，跟上次完整同步時存下來的（[playlogFingerprint]）一樣就不抓成績
/// （[NetRecordsState.unchanged]）。不一樣、或遊玩紀錄抓不到，才抓全部成績：五個一般
/// 難度都抓完才寫進資料庫（[writeSyncedRecords]），中途出錯或取消就不寫。成績存好之後
/// 再寫遊玩紀錄（[NetRecordsState.plays]），分開回報；兩個都存好才記下這次的遊玩紀錄，
/// 不然下次會誤以為成績已經是新的。這一區換 session（清除、重新登入）
/// 就回到 null，正在抓的也不再送下一個請求。
final netRecordsProvider =
    NotifierProvider.family<NetRecordsNotifier, NetRecordsState?, NetRegion>(
      NetRecordsNotifier.new,
    );

class NetRecordsNotifier extends Notifier<NetRecordsState?> {
  NetRecordsNotifier(this.region);

  final NetRegion region;

  @override
  NetRecordsState? build() {
    ref.watch(netSessionProvider(region));
    return null;
  }

  /// 抓一次並存起來。沒登入、正在匯入、或哪一區正在抓（不並行送請求）就什麼都不做。
  /// [job] 是這次抓取所屬的工作（由 `netSyncProvider` 帶進來）；沒給就自己開一件。
  Future<void> fetch({NetJob? job}) async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || ref.read(importWritingProvider)) return;
    final jobs = ref.read(netJobProvider.notifier);
    final own = job == null ? jobs.begin(region, NetJobKind.sync) : null;
    if (job == null && own == null) return;
    try {
      await _fetch(session);
    } finally {
      if (own != null) jobs.end(own);
    }
  }

  Future<void> _fetch(NetSession session) async {
    // 抓的期間清除或重新登入了：之後的結果屬於舊的 session，丟掉。
    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);

    // 寫入期間換 session 的話 ref 就不能用了，但已經寫進去的還是要讓畫面更新。
    final container = ref.container;
    final fetcher = ref.read(netRecordsFetcherProvider);
    final total = netAllRecordPages.length;
    state = NetRecordsState(total: total, running: true);

    final (plays, playsError) = await _fetchPlays(session, stale);
    if (stale()) return;
    if (plays != null && await _alreadySynced(plays)) {
      if (stale()) return;
      debugPrint('[sync] playlog unchanged, records skipped');
      state = NetRecordsState(
        total: total,
        unchanged: true,
        plays: NetPlaysState(
          saved: SyncPlaysResult(
            total: plays.length,
            inserted: 0,
            unmatchedCount: 0,
          ),
          listed: plays,
        ),
      );
      return;
    }
    if (stale()) return;
    await ref.read(netSyncWaitProvider)(netRecordPageInterval);
    if (stale()) return;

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

    // 五個一般難度都抓完才寫；寫入失敗會整個復原，資料庫維持原狀。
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
        officialRating: ref.read(netPlayerProvider(region))?.value?.rating,
        isCancelled: stale,
      );
      debugPrint(
        '[sync] records: saved ${saved.savedCount}, '
        '${saved.unmatched.length} unmatched',
      );
      // 對不到的只印類別的原始寫法（查類別對照用），不印曲名和成績。
      final categories = <String?, int>{};
      for (final r in saved.unmatched) {
        categories[r.category] = (categories[r.category] ?? 0) + 1;
      }
      for (final MapEntry(key: category, value: count) in categories.entries) {
        debugPrint('[sync] unmatched category: "$category" x$count');
      }
      container.invalidate(regionUserDataProvider(session.region));
    } on SyncWriteException catch (e) {
      debugPrint('[sync] records: not saved: $e');
      saveError = e;
    }
    if (stale()) return;
    // 成績的結果先顯示；running 還是 true，其他按鈕要等遊玩紀錄也存完。
    NetRecordsState withPlays(NetPlaysState? state) => NetRecordsState(
      total: total,
      running: state?.running ?? false,
      pages: result.pages,
      saved: saved,
      saveError: saveError,
      plays: state,
    );
    if (saved == null) {
      state = withPlays(null);
      return;
    }
    if (plays == null) {
      state = withPlays(NetPlaysState(error: playsError));
      return;
    }
    state = withPlays(const NetPlaysState());
    final savedPlays = await _savePlays(
      session,
      plays,
      stale,
      // 宴的頁面讀不懂會少一頁，下次要再抓。
      complete: result.pages.length == total,
    );
    if (stale()) return;
    state = withPlays(savedPlays);
  }

  /// 抓最近遊玩紀錄。不丟例外；[stale] 之後的回傳值沒有意義。
  Future<(List<NetPlay>?, NetFetchException?)> _fetchPlays(
    NetSession session,
    bool Function() stale,
  ) async {
    try {
      final plays = await ref
          .read(netPlaylogFetcherProvider)
          .fetchPlaylog(session, isCancelled: stale);
      return (plays, null);
    } on NetFetchException catch (e) {
      debugPrint('[sync] playlog failed: $e');
      return (null, e);
    } catch (e) {
      // 不讓沒料到的錯誤把 app 弄當；log 只印型別。
      debugPrint('[sync] playlog failed: ${e.runtimeType}');
      return (null, const NetFetchException(NetFetchErrorKind.unexpected));
    }
  }

  /// 上次完整同步之後沒有再玩。讀不到就當成有玩，照樣抓成績。
  Future<bool> _alreadySynced(List<NetPlay> plays) async {
    final current = playlogFingerprint(plays);
    if (current == null) return false;
    try {
      final db = ref.read(appDatabaseProvider);
      return await db.userDao.savedSyncedPlaylog(region) == current;
    } catch (e) {
      debugPrint('[sync] synced playlog not read: ${e.runtimeType}');
      return false;
    }
  }

  /// 把 [plays] 存起來；[complete]（成績每一頁都有）的話，記下這次的遊玩紀錄給下次
  /// 比對。不丟例外；[stale] 之後的回傳值沒有意義。
  Future<NetPlaysState> _savePlays(
    NetSession session,
    List<NetPlay> plays,
    bool Function() stale, {
    required bool complete,
  }) async {
    final container = ref.container;
    final db = ref.read(appDatabaseProvider);
    try {
      final saved = await writeSyncedPlays(
        db,
        region: session.region,
        plays: plays,
        syncedAt: DateTime.now(),
        isCancelled: stale,
      );
      debugPrint(
        '[sync] playlog: ${saved.inserted} new of ${saved.total}, '
        '${saved.unmatchedCount} unmatched',
      );
      container.invalidate(regionUserDataProvider(session.region));
      await db.userDao.saveSyncedPlaylog(
        session.region,
        complete ? playlogFingerprint(plays) : null,
      );
      return NetPlaysState(saved: saved, listed: plays);
    } on SyncWriteException catch (e) {
      debugPrint('[sync] playlog: not saved: $e');
      return NetPlaysState(saveError: e);
    } catch (e) {
      // 資料庫的例外帶著 SQL 參數，log 只印型別。
      debugPrint('[sync] playlog failed: ${e.runtimeType}');
      return const NetPlaysState(
        saveError: SyncWriteException(SyncWriteErrorKind.database),
      );
    }
  }
}
