import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_record_parser.dart';
import '../data/net/net_records_fetcher.dart';
import '../data/songs/song_matcher.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_player_provider.dart';
import 'net_session_provider.dart';

/// 抓成績用的實作（widget 測試換成假的）。
final netRecordsFetcherProvider = Provider<NetRecordsFetcher>(
  (ref) => HttpNetRecordsFetcher(),
);

/// 對曲名用的 [SongMatcher]：等啟動匯入歌曲資料做完，從資料庫建立
/// （widget 測試換成假的）。
final netSongMatcherProvider = FutureProvider<SongMatcher>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  await ref.watch(catalogImportProvider.future);
  return db.recordsDao.buildSongMatcher();
});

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
    this.unmatched,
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

  /// 抓完後對不到歌曲資料的譜面；還沒對、或歌曲資料讀不到是 null。
  final List<NetRecord>? unmatched;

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

/// 同步頁「抓取成績」：null 是還沒抓。換 session（清除、重新登入）就回到
/// null，正在抓的也不再送下一個請求。只放記憶體，不寫資料庫（T17）。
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

  /// 抓一次。沒登入、正在抓、或正在抓玩家資料（不並行送請求）就什麼都不做。
  Future<void> fetch() async {
    final session = ref.read(netSessionProvider);
    if (session == null || (state?.running ?? false)) return;
    if (ref.read(netPlayerProvider)?.isLoading ?? false) return;

    // 抓的期間清除或重新登入了：之後的結果屬於舊的 session，丟掉。
    bool stale() =>
        !ref.mounted || !identical(ref.read(netSessionProvider), session);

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

    // 曲名對應歌曲資料。對不到的只列出來，不算失敗；歌曲資料讀不到就略過。
    List<NetRecord>? unmatched;
    if (result.pages.isNotEmpty) {
      try {
        final matcher = await ref.read(netSongMatcherProvider.future);
        if (stale()) return;
        unmatched = unmatchedNetRecords(result.pages, matcher);
        debugPrint('[sync] records: ${unmatched.length} unmatched');
      } catch (e) {
        debugPrint('[sync] records: match failed ${e.runtimeType}');
      }
      if (stale()) return;
    }
    state = NetRecordsState(
      total: total,
      pages: result.pages,
      error: result.error,
      unmatched: unmatched,
    );
  }
}
