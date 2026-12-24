import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_regions.dart';

enum NetJobKind {
  /// 同步（玩家資料、成績、最近遊玩紀錄）
  sync,

  /// 抓遊玩次數：設定頁的「補抓遊玩次數」、單曲頁的「更新」。同步最後補的那一段算在
  /// [sync] 裡
  playStats,

  /// 診斷版存頁面
  dump,
}

/// 兩個請求之間的等待（測試換成不真的等）。
final netSyncWaitProvider = Provider<Future<void> Function(Duration)>(
  (ref) => Future<void>.delayed,
);

/// 一件正在跟官方網頁要資料的工作。用 identity 區分，同一區前後兩次是不同的工作。
class NetJob {
  NetJob(this.region, this.kind);

  final NetRegion region;
  final NetJobKind kind;
}

/// 正在跟官方網頁要資料的工作，兩區加起來最多一件；null 是沒有。
///
/// 兩區可以同時登入，各自的狀態也分開放，所以「不並行送請求」統一由這裡管：要送請求
/// 的先 [NetJobNotifier.begin]，拿不到就不能開始。工作中途登入被清掉時，已經送出的
/// 請求還在路上，要等它真的回來才 [NetJobNotifier.end]，不能跟著 session 一起放掉。
final netJobProvider = NotifierProvider<NetJobNotifier, NetJob?>(
  NetJobNotifier.new,
);

class NetJobNotifier extends Notifier<NetJob?> {
  @override
  NetJob? build() => null;

  /// 開始一件工作；別的還沒結束就回 null。拿到的要還給 [end]。
  NetJob? begin(NetRegion region, NetJobKind kind) {
    if (state != null) return null;
    return state = NetJob(region, kind);
  }

  void end(NetJob job) {
    if (ref.mounted && identical(state, job)) state = null;
  }
}
