import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_page_dump.dart';
import 'net_player_provider.dart';
import 'net_records_provider.dart';
import 'net_session_provider.dart';
import 'net_sync_provider.dart';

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

/// 「存下遊玩紀錄頁」：null 是還沒按。換 session 就回到 null，正在抓的也停。
final netDumpProvider = NotifierProvider<NetDumpNotifier, NetDumpState?>(
  NetDumpNotifier.new,
);

class NetDumpNotifier extends Notifier<NetDumpState?> {
  @override
  NetDumpState? build() {
    ref.watch(netSessionProvider);
    return null;
  }

  /// 不是診斷版、沒登入、或正在抓別的（不並行送請求）就什麼都不做。
  Future<void> dump() async {
    if (!ref.read(netDumpEnabledProvider)) return;
    final session = ref.read(netSessionProvider);
    if (session == null || (state?.running ?? false)) return;
    if (ref.read(netSyncProvider)) return;
    if (ref.read(netPlayerProvider)?.isLoading ?? false) return;
    if (ref.read(netRecordsProvider)?.running ?? false) return;

    bool stale() =>
        !ref.mounted || !identical(ref.read(netSessionProvider), session);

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
