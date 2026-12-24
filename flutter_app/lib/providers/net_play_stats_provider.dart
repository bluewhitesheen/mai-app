import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_music_detail_source.dart';
import '../data/net/net_record_parser.dart';
import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';
import '../data/sync/play_stats_sync.dart';
import '../domain/play_stats.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'import_provider.dart';
import 'net_job_provider.dart';
import 'net_session_provider.dart';
import 'play_stats_provider.dart';
import 'screen_provider.dart';

/// 抓單曲頁用的實作（測試換成假的）。
final netMusicDetailOpenerProvider = Provider<NetMusicDetailOpener>(
  (ref) => HttpNetMusicDetailSource.open,
);

/// 抓遊玩次數時的「現在」（測試可以固定）。
final playStatsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 某一區還要抓哪些歌的遊玩次數（設定頁的「補抓遊玩次數」顯示首數用）。
/// 開始抓、抓完都會重新算。
final playStatsPlanProvider = FutureProvider.autoDispose
    .family<PlayStatsPlan, NetRegion>((ref, region) async {
      ref.watch(netPlayStatsProvider(region).select((s) => s?.running));
      final db = ref.watch(appDatabaseProvider);
      final now = ref.watch(playStatsClockProvider);
      await ref.watch(catalogImportProvider.future);
      return loadPlayStatsPlan(db, region, now: now());
    }, retry: (_, _) => null);

/// 一次抓取的狀態。
@immutable
class NetPlayStatsState {
  const NetPlayStatsState({
    required this.duringSync,
    this.progress,
    this.stopping = false,
    this.result,
  });

  /// 同步最後補的；false 是設定頁的「補抓遊玩次數」。
  final bool duringSync;

  /// 還沒算好要抓哪些是 null。
  final PlayStatsProgress? progress;

  /// 按了停止，等正在抓的那一頁回來。
  final bool stopping;

  /// 結束後的結果；還在跑是 null。
  final PlayStatsRunResult? result;

  bool get running => result == null;
}

/// 某一區正在抓（或剛抓完）的遊玩次數；null 是沒有。同步的最後一段和「補抓遊玩次數」共用。
/// 每抓完一頁就存。這一區換 session（清除、重新登入）就回到 null，正在抓的也停。
final netPlayStatsProvider =
    NotifierProvider.family<
      NetPlayStatsNotifier,
      NetPlayStatsState?,
      NetRegion
    >(NetPlayStatsNotifier.new);

class NetPlayStatsNotifier extends Notifier<NetPlayStatsState?> {
  NetPlayStatsNotifier(this.region);

  final NetRegion region;

  @override
  NetPlayStatsState? build() {
    ref.watch(netSessionProvider(region));
    return null;
  }

  /// 停下來。已經送出的那一頁還是會存。
  void stop() {
    final s = state;
    if (s == null || !s.running || s.stopping) return;
    state = NetPlayStatsState(
      duringSync: s.duringSync,
      progress: s.progress,
      stopping: true,
    );
  }

  /// 一次抓完（設定頁）。沒登入、正在匯入、或哪一區正在抓（不並行送請求）就什麼都不做。
  Future<void> fetchAll() async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || ref.read(importWritingProvider)) return;
    final jobs = ref.read(netJobProvider.notifier);
    final job = jobs.begin(region, NetJobKind.playStats);
    if (job == null) return;
    final keepScreenOn = ref.read(keepScreenOnProvider);
    keepScreenOn(true);
    try {
      await _fetch(session, duringSync: false);
    } finally {
      keepScreenOn(false);
      jobs.end(job);
    }
  }

  /// 同步的最後一段，由 `netSyncProvider` 觸發，算在它的工作 [job] 裡。[listed] 是這次
  /// 同步剛抓到的成績清單，直接用它的 `idx`。最多 [playStatsSyncLimit]。
  Future<void> fetchAfterSync(
    NetJob job, {
    required Iterable<NetRecord> listed,
  }) async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || !identical(ref.read(netJobProvider), job)) return;
    await _fetch(
      session,
      duringSync: true,
      listed: listed,
      timeLimit: playStatsSyncLimit,
    );
  }

  Future<void> _fetch(
    NetSession session, {
    required bool duringSync,
    Iterable<NetRecord>? listed,
    Duration? timeLimit,
  }) async {
    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);

    final container = ref.container;
    final open = ref.read(netMusicDetailOpenerProvider);
    state = NetPlayStatsState(duringSync: duringSync);
    // 不會變成 error，見 catalogImportProvider。
    await ref.read(catalogImportProvider.future);
    if (stale()) return;
    final result = await fetchPlayStats(
      ref.read(appDatabaseProvider),
      region: region,
      open: () => open(session),
      now: ref.read(playStatsClockProvider),
      wait: ref.read(netSyncWaitProvider),
      listed: listed,
      timeLimit: timeLimit,
      isCancelled: stale,
      stopRequested: () => !stale() && (state?.stopping ?? false),
      onProgress: (progress) {
        if (stale()) return;
        state = NetPlayStatsState(
          duringSync: duringSync,
          progress: progress,
          stopping: state?.stopping ?? false,
        );
      },
      onSaved: _onSaved(container, region),
    );
    if (stale()) return;
    state = NetPlayStatsState(
      duringSync: duringSync,
      progress: result.progress,
      result: result,
    );
  }
}

/// 存好一頁就更新 [playStatsProvider]；還沒人讀過就不用，之後會從資料庫讀到。
PlayStatsSaved _onSaved(ProviderContainer container, NetRegion region) =>
    (songId, type, charts, fetchedAt) {
      final provider = playStatsProvider(region);
      if (!container.read(provider.exists)) return;
      container
          .read(provider.notifier)
          .pageSaved(songId, type, charts, fetchedAt);
    };

/// 單曲頁「更新」的狀態。
@immutable
class PlayStatsRefreshState {
  const PlayStatsRefreshState({
    required this.songId,
    required this.type,
    this.step,
    this.error,
    this.sessionExpired = false,
  });

  final String songId;

  /// `dx`／`std`
  final String type;

  /// 正在做哪一步；結束了是 null。
  final PlayStatsRefreshStep? step;

  /// 沒更新成功的原因，畫面上顯示用；成功是 null。
  final String? error;

  /// [error] 是登入失效，要重新登入。
  final bool sessionExpired;

  bool get running => step != null;

  /// 是不是在更新這首歌的這種譜面。同一時間只會更新一首，所以狀態一區只有一個，畫面要
  /// 先看是不是自己這首。
  bool isFor(String songId, String type) =>
      this.songId == songId && this.type == type;
}

/// 某一區的單首更新；null 是還沒按過。這一區換 session 就回到 null。
/// 更新好的數字從 [playStatsProvider] 讀。
final playStatsRefreshProvider =
    NotifierProvider.family<
      PlayStatsRefreshNotifier,
      PlayStatsRefreshState?,
      NetRegion
    >(PlayStatsRefreshNotifier.new);

class PlayStatsRefreshNotifier extends Notifier<PlayStatsRefreshState?> {
  PlayStatsRefreshNotifier(this.region);

  final NetRegion region;

  @override
  PlayStatsRefreshState? build() {
    ref.watch(netSessionProvider(region));
    return null;
  }

  /// 重抓一首歌的一種譜面（[type] 是 `dx`／`std`，一次更新全部難度），2～3 個請求。
  /// 只在使用者按了才呼叫。沒登入、正在匯入、或哪一區正在抓就什麼都不做。
  Future<void> refreshSong(String songId, String type) async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || ref.read(importWritingProvider)) return;
    final jobs = ref.read(netJobProvider.notifier);
    final job = jobs.begin(region, NetJobKind.playStats);
    if (job == null) return;

    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);
    void show({PlayStatsRefreshStep? step, Object? error}) {
      if (stale()) return;
      state = PlayStatsRefreshState(
        songId: songId,
        type: type,
        step: step,
        error: error == null ? null : playStatsErrorMessage(error),
        sessionExpired: isPlayStatsSessionExpired(error),
      );
    }

    final container = ref.container;
    final open = ref.read(netMusicDetailOpenerProvider);
    show(step: PlayStatsRefreshStep.list);
    try {
      await ref.read(catalogImportProvider.future);
      if (stale()) return;
      await refreshPlayStats(
        ref.read(appDatabaseProvider),
        region: region,
        songId: songId,
        type: type,
        open: () => open(session),
        now: ref.read(playStatsClockProvider),
        wait: ref.read(netSyncWaitProvider),
        isCancelled: stale,
        onStep: (step) => show(step: step),
        onSaved: _onSaved(container, region),
      );
      show();
    } catch (e) {
      // 例外都不含曲名和 idx，但沒料到的只印型別。
      debugPrint('[stats] refresh failed: ${e.runtimeType}');
      show(error: e);
    } finally {
      jobs.end(job);
    }
  }
}
