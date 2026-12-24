import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_client.dart';
import '../data/net/net_player_parser.dart';
import '../data/net/net_records_fetcher.dart';
import '../data/net/net_regions.dart';
import 'import_provider.dart';
import 'net_job_provider.dart';
import 'net_player_provider.dart';
import 'net_records_provider.dart';
import 'net_session_provider.dart';

/// 一次同步抓幾頁：玩家資料、每個難度的成績、最近遊玩紀錄。
final int netSyncPageCount = netRecordPages.length + 2;

/// 玩家資料和成績之間的等待（測試換成不真的等）。
final netSyncWaitProvider = Provider<Future<void> Function(Duration)>(
  (ref) => Future<void>.delayed,
);

/// 某一區的「同步」：整個流程還在跑就是 true。
///
/// 先抓玩家資料（[netPlayerProvider]），隔 [netRecordPageInterval] 再抓成績
/// （[netRecordsProvider]，存好後接著抓最近遊玩紀錄）。先抓玩家資料，Rating 走勢
/// 才帶得到這次的官方 Rating。各段的進度和結果看各自的 provider。這一區換 session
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
    try {
      // 上一次的成績結果先清掉，不要跟這次的混在一起。
      ref.invalidate(netRecordsProvider(region));
      await ref.read(netPlayerProvider(region).notifier).fetch(job: job);
      if (stale() || !_canContinue(ref.read(netPlayerProvider(region)))) return;
      await ref.read(netSyncWaitProvider)(netRecordPageInterval);
      if (stale()) return;
      await ref.read(netRecordsProvider(region).notifier).fetch(job: job);
    } finally {
      jobs.end(job);
      if (!stale()) state = false;
    }
  }

  /// 玩家資料頁讀不懂時照樣抓成績（只是這次沒有官方 Rating）。登入失效、連不上、
  /// 存不進去這類錯誤，後面也會失敗，就停下來。
  static bool _canContinue(AsyncValue<NetPlayer>? player) => switch (player) {
    AsyncData() => true,
    AsyncError(error: NetFetchException(kind: NetFetchErrorKind.parse)) => true,
    _ => false,
  };
}
