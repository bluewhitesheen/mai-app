import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_player_fetcher.dart';
import '../data/net/net_player_parser.dart';
import '../data/sync/sync_writer.dart';
import 'database_provider.dart';
import 'import_provider.dart';
import 'net_dump_provider.dart';
import 'net_records_provider.dart';
import 'net_session_provider.dart';
import 'user_data_provider.dart';

/// 抓玩家資料用的實作（widget 測試換成假的）。
final netPlayerFetcherProvider = Provider<NetPlayerFetcher>(
  (ref) => HttpNetPlayerFetcher(),
);

/// 同步第一段（玩家資料）的結果，由 `netSyncProvider` 觸發：null 是還沒抓；loading／error／data。
/// 錯誤是 [NetFetchException]（沒抓到）或 [SyncWriteException]（抓到但沒存進去）。
/// 換 session（清除、重新登入）就回到 null。抓到就存進資料庫，玩家卡從
/// [userDataProvider] 讀。
final netPlayerProvider =
    NotifierProvider<NetPlayerNotifier, AsyncValue<NetPlayer>?>(
      NetPlayerNotifier.new,
    );

class NetPlayerNotifier extends Notifier<AsyncValue<NetPlayer>?> {
  @override
  AsyncValue<NetPlayer>? build() {
    ref.watch(netSessionProvider);
    return null;
  }

  /// 抓一次並存起來。沒登入、正在抓、或正在抓成績就什麼都不做（不重複、不並行送請求）。
  Future<void> fetch() async {
    final session = ref.read(netSessionProvider);
    if (session == null || (state?.isLoading ?? false)) return;
    if (ref.read(netRecordsProvider)?.running ?? false) return;
    if (ref.read(netDumpProvider)?.running ?? false) return;
    if (ref.read(importWritingProvider)) return;
    // 寫入期間換 session 的話 ref 就不能用了，但已經寫進去的還是要讓畫面更新。
    final container = ref.container;
    state = const AsyncLoading();
    AsyncValue<NetPlayer> result;
    try {
      final player = await ref
          .read(netPlayerFetcherProvider)
          .fetchPlayer(session);
      result = AsyncData(player);
    } on NetFetchException catch (e, st) {
      result = AsyncError<NetPlayer>(e, st);
    } catch (e, st) {
      // 不讓沒料到的錯誤把 app 弄當；log 只印型別。
      debugPrint('[sync] fetch player failed: ${e.runtimeType}');
      result = AsyncError(
        const NetFetchException(NetFetchErrorKind.unexpected),
        st,
      );
    }
    // 抓的期間清除或重新登入了：結果屬於舊的 session，丟掉。
    if (!ref.mounted || !identical(ref.read(netSessionProvider), session)) {
      return;
    }
    if (result case AsyncData(value: final player)) {
      try {
        await writeSyncedPlayer(
          ref.read(appDatabaseProvider),
          region: session.region,
          player: player,
          fetchedAt: DateTime.now(),
        );
        container.invalidate(userDataProvider);
      } on SyncWriteException catch (e, st) {
        debugPrint('[sync] save player failed: $e');
        result = AsyncError<NetPlayer>(e, st);
      }
      if (!ref.mounted) return;
    }
    state = result;
  }
}
