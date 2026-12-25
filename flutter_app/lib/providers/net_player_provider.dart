import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_player_fetcher.dart';
import '../data/net/net_player_parser.dart';
import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';
import '../data/sync/sync_writer.dart';
import 'database_provider.dart';
import 'import_provider.dart';
import 'net_job_provider.dart';
import 'net_session_provider.dart';
import 'player_images_provider.dart';
import 'user_data_provider.dart';

/// 抓玩家資料用的實作（widget 測試換成假的）。
final netPlayerFetcherProvider = Provider<NetPlayerFetcher>(
  (ref) => HttpNetPlayerFetcher(),
);

/// 某一區同步第一段（玩家資料）的結果，由 `netSyncProvider` 觸發：null 是還沒抓；loading／error／data。
/// 錯誤是 [NetFetchException]（沒抓到）或 [SyncWriteException]（抓到但沒存進去）。
/// 這一區換 session（清除、重新登入）就回到 null。抓到就存進資料庫，玩家卡從
/// [regionUserDataProvider] 讀。
final netPlayerProvider =
    NotifierProvider.family<
      NetPlayerNotifier,
      AsyncValue<NetPlayer>?,
      NetRegion
    >(NetPlayerNotifier.new);

class NetPlayerNotifier extends Notifier<AsyncValue<NetPlayer>?> {
  NetPlayerNotifier(this.region);

  final NetRegion region;

  @override
  AsyncValue<NetPlayer>? build() {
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
    if (!ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session)) {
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
        container.invalidate(regionUserDataProvider(session.region));
        // 等它抓完才往下，不跟後面的頁面同時送請求。
        await updatePlayerImages(container, session.region, player);
      } on SyncWriteException catch (e, st) {
        debugPrint('[sync] save player failed: $e');
        result = AsyncError<NetPlayer>(e, st);
      }
      if (!ref.mounted) return;
    }
    state = result;
  }
}
