import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_playlog_parser.dart';
import '../data/net/net_regions.dart';
import '../data/sync/play_detail_sync.dart';
import 'database_provider.dart';
import 'net_job_provider.dart';
import 'net_session_provider.dart';
import 'play_detail_provider.dart';

/// 抓明細頁用的實作（測試換成假的）。
final netPlayDetailOpenerProvider = Provider<NetPlayDetailOpener>(
  (ref) => HttpNetPlayDetailSource.open,
);

@immutable
class NetPlayDetailsState {
  const NetPlayDetailsState({required this.run, this.running = false});

  final PlayDetailRun run;
  final bool running;
}

/// 某一區同步時抓的單次遊玩明細；null 是還沒抓、或沒有要抓的。由 `netSyncProvider`
/// 觸發。這一區換 session 就回到 null，正在抓的也停。
final netPlayDetailsProvider =
    NotifierProvider.family<
      NetPlayDetailsNotifier,
      NetPlayDetailsState?,
      NetRegion
    >(NetPlayDetailsNotifier.new);

class NetPlayDetailsNotifier extends Notifier<NetPlayDetailsState?> {
  NetPlayDetailsNotifier(this.region);

  final NetRegion region;

  @override
  NetPlayDetailsState? build() {
    ref.watch(netSessionProvider(region));
    return null;
  }

  /// 抓 [plays] 裡還沒有明細的，算在同步的工作 [job] 裡。回傳停下來的原因，沒有是 null。
  Future<NetFetchException?> fetchAfterSync(
    NetJob job,
    List<NetPlay> plays,
  ) async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || !identical(ref.read(netJobProvider), job)) {
      return null;
    }
    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);

    final container = ref.container;
    final open = ref.read(netPlayDetailOpenerProvider);
    PlayDetailRun run;
    try {
      run = await fetchPlayDetails(
        ref.read(appDatabaseProvider),
        region: region,
        plays: plays,
        open: () => open(session),
        wait: ref.read(netSyncWaitProvider),
        now: DateTime.now,
        isCancelled: stale,
        onProgress: (run) {
          if (!stale()) state = NetPlayDetailsState(run: run, running: true);
        },
      );
    } catch (e) {
      // 資料庫的例外帶著 SQL 參數，log 只印型別。
      debugPrint('[sync] play details failed: ${e.runtimeType}');
      run = PlayDetailRun(
        total: state?.run.total ?? 0,
        saved: state?.run.saved ?? 0,
        error: const NetFetchException(NetFetchErrorKind.unexpected),
      );
    }
    container.invalidate(playDetailProvider);
    if (stale()) return null;
    state = run.total == 0 && run.error == null
        ? null
        : NetPlayDetailsState(run: run);
    return run.error;
  }
}
