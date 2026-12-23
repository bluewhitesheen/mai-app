import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_player_fetcher.dart';
import '../data/net/net_player_parser.dart';
import 'net_records_provider.dart';
import 'net_session_provider.dart';

/// 抓玩家資料用的實作（widget 測試換成假的）。
final netPlayerFetcherProvider = Provider<NetPlayerFetcher>(
  (ref) => HttpNetPlayerFetcher(),
);

/// 同步頁「抓取玩家資料」的結果：null 是還沒抓；loading／error／data。
/// 錯誤一律是 [NetFetchException]。換 session（清除、重新登入）就回到 null。
/// 只放記憶體。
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

  /// 抓一次。沒登入、正在抓、或正在抓成績就什麼都不做（不重複、不並行送請求）。
  Future<void> fetch() async {
    final session = ref.read(netSessionProvider);
    if (session == null || (state?.isLoading ?? false)) return;
    if (ref.read(netRecordsProvider)?.running ?? false) return;
    state = const AsyncLoading();
    AsyncValue<NetPlayer> result;
    try {
      final player = await ref
          .read(netPlayerFetcherProvider)
          .fetchPlayer(session);
      result = AsyncData(player);
    } on NetFetchException catch (e, st) {
      result = AsyncError(e, st);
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
    state = result;
  }
}
