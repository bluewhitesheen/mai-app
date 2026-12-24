import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_page_dump.dart';
import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';
import 'net_job_provider.dart';
import 'net_session_provider.dart';

/// 診斷版才是 true（`--dart-define=MAI_DUMP=true`）；測試可以換。
final netDumpEnabledProvider = Provider<bool>((ref) => netDumpBuildFlag);

/// 存頁面用的實作（widget 測試換成假的）。
final netPageDumperProvider = Provider<NetPageDumper>(
  (ref) => HttpNetPageDumper(),
);

/// 同步頁「存下遊玩紀錄頁」的狀態。
@immutable
class NetDumpState {
  const NetDumpState({this.index, this.total, this.label, this.result});

  /// 正在抓第幾頁（0 起算）、共幾頁、頁面名稱；還沒開始是 null。
  final int? index;
  final int? total;
  final String? label;

  /// 結束後的結果；還在抓是 null。
  final NetDumpResult? result;

  bool get running => result == null;
}

/// 某一區的「存下遊玩紀錄頁」：null 是還沒按。這一區換 session 就回到 null，正在抓的
/// 也停。
final netDumpProvider =
    NotifierProvider.family<NetDumpNotifier, NetDumpState?, NetRegion>(
      NetDumpNotifier.new,
    );

class NetDumpNotifier extends Notifier<NetDumpState?> {
  NetDumpNotifier(this.region);

  final NetRegion region;

  @override
  NetDumpState? build() {
    ref.watch(netSessionProvider(region));
    return null;
  }

  /// 不是診斷版、沒登入、或哪一區正在抓（不並行送請求）就什麼都不做。
  Future<void> dump() async {
    if (!ref.read(netDumpEnabledProvider)) return;
    final session = ref.read(netSessionProvider(region));
    if (session == null) return;
    final jobs = ref.read(netJobProvider.notifier);
    final job = jobs.begin(region, NetJobKind.dump);
    if (job == null) return;
    try {
      await _dump(session);
    } finally {
      jobs.end(job);
    }
  }

  Future<void> _dump(NetSession session) async {
    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);

    state = const NetDumpState();
    NetDumpResult result;
    try {
      result = await ref
          .read(netPageDumperProvider)
          .dump(
            session,
            isCancelled: stale,
            onPageStart: (index, total, label) {
              if (stale()) return;
              state = NetDumpState(index: index, total: total, label: label);
            },
          );
    } catch (e) {
      // dumper 照理不丟例外；log 只印型別。
      debugPrint('[dump] failed: ${e.runtimeType}');
      result = NetDumpResult(
        failures: [
          NetDumpFailure(
            '存頁面',
            const NetFetchException(NetFetchErrorKind.unexpected).message,
          ),
        ],
        stopped: true,
      );
    }
    if (stale()) return;
    state = NetDumpState(result: result);
  }
}
