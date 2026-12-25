import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_collection.dart';
import '../data/net/net_player_parser.dart';
import '../data/net/net_records_fetcher.dart';
import '../data/net/net_regions.dart';
import '../data/net/net_session.dart';
import 'import_provider.dart';
import 'net_job_provider.dart';
import 'net_play_details_provider.dart';
import 'net_play_stats_provider.dart';
import 'net_player_provider.dart';
import 'net_records_provider.dart';
import 'net_session_provider.dart';
import 'player_images_provider.dart';
import 'screen_provider.dart';

export 'net_job_provider.dart' show netSyncWaitProvider;

/// 一次同步抓幾頁：玩家資料、每個難度的成績、最近遊玩紀錄。最後補的單次明細、
/// 名牌和 Frame、遊玩次數不算。
final int netSyncPageCount = netAllRecordPages.length + 2;

/// 某一區的「同步」：整個流程還在跑就是 true。
///
/// 先抓玩家資料（[netPlayerProvider]），隔 [netRecordPageInterval] 再抓成績
/// （[netRecordsProvider]，存好後接著抓最近遊玩紀錄）。先抓玩家資料，Rating 快照
/// 才帶得到這次的官方 Rating。都存好之後，先抓新遊玩的明細（[netPlayDetailsProvider]，
/// 官方只留最近 50 筆，所以排在前面），再更新名牌和 Frame 的圖（失敗就用舊的），
/// 最後補遊玩次數（[netPlayStatsProvider]，最多
/// 3 分鐘，可以停），它失敗不影響前面的結果。各段的進度和結果看各自的 provider。這一區換 session
/// （清除、重新登入）就回到 false，後面的也不再抓；切換卡片、登入另一區不受影響。
final netSyncProvider =
    NotifierProvider.family<NetSyncNotifier, bool, NetRegion>(
      NetSyncNotifier.new,
    );

class NetSyncNotifier extends Notifier<bool> {
  NetSyncNotifier(this.region);

  final NetRegion region;

  @override
  bool build() {
    ref.watch(netSessionProvider(region));
    return false;
  }

  /// 同步一次。沒登入、正在匯入、或哪一區正在抓（[netJobProvider]，不並行送請求）
  /// 就什麼都不做。
  Future<void> sync() async {
    final session = ref.read(netSessionProvider(region));
    if (session == null || ref.read(importWritingProvider)) return;
    final jobs = ref.read(netJobProvider.notifier);
    final job = jobs.begin(region, NetJobKind.sync);
    if (job == null) return;

    bool stale() =>
        !ref.mounted ||
        !identical(ref.read(netSessionProvider(region)), session);

    state = true;
    final keepScreenOn = ref.read(keepScreenOnProvider);
    keepScreenOn(true);
    try {
      // 上一次的結果先清掉，不要跟這次的混在一起。
      ref.invalidate(netRecordsProvider(region));
      ref.invalidate(netPlayDetailsProvider(region));
      ref.invalidate(netPlayStatsProvider(region));
      await ref.read(netPlayerProvider(region).notifier).fetch(job: job);
      if (stale() || !_canContinue(ref.read(netPlayerProvider(region)))) return;
      await ref.read(netSyncWaitProvider)(netRecordPageInterval);
      if (stale()) return;
      await ref.read(netRecordsProvider(region).notifier).fetch(job: job);
      if (stale()) return;
      final records = ref.read(netRecordsProvider(region));
      if (records == null || !_canFetchPlayStats(records.plays)) return;
      final detailError = await ref
          .read(netPlayDetailsProvider(region).notifier)
          .fetchAfterSync(job, records.plays!.listed);
      // 明細頁讀不懂不影響遊玩次數；其他錯誤後面也會失敗。
      if (stale() ||
          (detailError != null &&
              detailError.kind != NetFetchErrorKind.parse)) {
        return;
      }
      await _updateCollection(session, stale);
      if (stale()) return;
      await ref
          .read(netPlayStatsProvider(region).notifier)
          .fetchAfterSync(
            job,
            listed: records.pages.expand((page) => page.records),
          );
    } finally {
      keepScreenOn(false);
      jobs.end(job);
      if (!stale()) state = false;
    }
  }

  /// 更新使用中的名牌和 Frame。只是裝飾，抓不到就留著舊的，不影響同步結果。
  Future<void> _updateCollection(
    NetSession session,
    bool Function() stale,
  ) async {
    final container = ref.container;
    for (final kind in NetCollectionKind.values) {
      await ref.read(netSyncWaitProvider)(netRecordPageInterval);
      if (stale()) return;
      try {
        final src = await ref
            .read(netPlayerFetcherProvider)
            .fetchCollectionImage(session, kind);
        if (stale()) return;
        await updateCollectionImage(container, region, kind, src);
      } catch (e) {
        debugPrint('[sync] ${kind.name} not updated: ${e.runtimeType}');
      }
      if (stale()) return;
    }
  }

  /// 玩家資料頁讀不懂時照樣抓成績（只是這次沒有官方 Rating）。登入失效、連不上、
  /// 存不進去這類錯誤，後面也會失敗，就停下來。
  static bool _canContinue(AsyncValue<NetPlayer>? player) => switch (player) {
    AsyncData() => true,
    AsyncError(error: NetFetchException(kind: NetFetchErrorKind.parse)) => true,
    _ => false,
  };

  /// 成績和遊玩紀錄都存好了才補遊玩次數。遊玩紀錄頁讀不懂時照樣補；其他錯誤（登入
  /// 失效、連不上）後面也會失敗。
  static bool _canFetchPlayStats(NetPlaysState? plays) =>
      plays != null &&
      (plays.saved != null || plays.error?.kind == NetFetchErrorKind.parse);
}
