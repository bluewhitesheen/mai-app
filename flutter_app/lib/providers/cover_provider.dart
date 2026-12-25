import 'dart:async';
import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/cover_store.dart';
import '../domain/rating.dart';
import 'database_provider.dart';
import 'net_job_provider.dart';
import 'network_provider.dart';
import 'user_data_provider.dart';

/// 歌曲封面的下載與快取（測試換成假的）。
final coverStoreProvider = Provider<CoverStore>((ref) {
  final store = FileCoverStore(
    allowed: ref.watch(coverDownloadAllowedProvider),
  );
  ref.onDispose(store.close);
  return store;
});

/// 現在能不能下載封面：Wi-Fi 可以，行動數據要看 [mobileCoversProvider]。
final coverDownloadAllowedProvider = Provider<Future<bool> Function()>(
  (ref) =>
      () async => switch (await ref.read(networkKindProvider)()) {
        NetworkKind.wifi => true,
        NetworkKind.mobile => await ref.read(mobileCoversProvider.future),
        NetworkKind.none => false,
      },
);

/// 設定「用行動數據下載封面」，預設關。
final mobileCoversProvider = AsyncNotifierProvider<MobileCoversNotifier, bool>(
  MobileCoversNotifier.new,
);

class MobileCoversNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      return await ref.watch(appDatabaseProvider).userDao.savedMobileCovers();
    } catch (e) {
      debugPrint('[settings] 讀取封面設定失敗：${e.runtimeType}');
      return false;
    }
  }

  /// 先更新畫面，寫入失敗時仍保留這次選擇。
  Future<void> select(bool value) async {
    state = AsyncData(value);
    try {
      await ref.read(appDatabaseProvider).userDao.saveMobileCovers(value);
    } catch (e) {
      debugPrint('[settings] 儲存封面設定失敗：${e.runtimeType}');
    }
  }
}

const Duration coverPrefetchDelay = Duration(seconds: 5);
const Duration coverPrefetchInterval = Duration(seconds: 1);
const Duration coverPrefetchIdle = Duration(seconds: 15);

/// 開著 app 時在背景慢慢下載打過的歌的封面，正在看的那一區的 B50 先抓。
///
/// 每張至少隔 [coverPrefetchInterval]；app 不在畫面上、同步或抓遊玩次數時不抓。每張在
/// 這次開 app 期間只試一次。沒事做或不能抓時每 [coverPrefetchIdle] 看一次，網路恢復後
/// 也讓畫面上缺的封面再要一次。
final coverPrefetchProvider = Provider<void>((ref) {
  final prefetcher = _CoverPrefetcher(ref);
  ref.onDispose(prefetcher.dispose);
  ref.listen(mobileCoversProvider, (previous, _) {
    // 剛讀完設定不算切換。
    if (previous?.hasValue ?? false) prefetcher.wake();
  });
  ref.listen(userDataProvider, (_, next) {
    if (next.hasValue) prefetcher.reload();
  });
});

class _CoverPrefetcher {
  _CoverPrefetcher(this._ref) {
    _schedule(coverPrefetchDelay);
  }

  final Ref _ref;
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onShow: () {
      _visible = true;
      wake();
    },
    onHide: () {
      _visible = false;
      _timer?.cancel();
    },
  );
  final Set<String> _tried = {};

  /// 還沒處理的；null 是要重新讀。
  Queue<String>? _todo;
  Timer? _timer;
  bool _visible = true;
  bool _running = false;

  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
  }

  void reload() => _todo = null;

  /// 不等閒置時間，馬上看一次。
  void wake() => _schedule(Duration.zero);

  void _schedule(Duration delay) {
    _lifecycle; // 第一次用到才建立
    _timer?.cancel();
    if (_visible) _timer = Timer(delay, _tick);
  }

  Future<void> _tick() async {
    if (_running) return;
    _running = true;
    var worked = false;
    try {
      worked = await _step();
    } catch (e) {
      debugPrint('[covers] prefetch failed: ${e.runtimeType}');
    } finally {
      _running = false;
    }
    if (_ref.mounted) {
      _schedule(worked ? coverPrefetchInterval : coverPrefetchIdle);
    }
  }

  /// 抓一張；沒有要抓的或現在不能抓是 false。
  Future<bool> _step() async {
    if (!await _ref.read(coverDownloadAllowedProvider)() || !_ref.mounted) {
      return false;
    }
    final store = _ref.read(coverStoreProvider)..resume();
    if (store.paused || _ref.read(netJobProvider) != null) return false;
    final todo = _todo ??= Queue.of(await _wanted());
    if (!_ref.mounted) return false;
    while (todo.isNotEmpty) {
      final name = todo.removeFirst();
      if (store.cached(name) != null || !_tried.add(name)) continue;
      await store.request(name).file;
      return true;
    }
    return false;
  }

  Future<Set<String>> _wanted() async {
    final b50 = computeB50(
      _ref.read(userDataProvider).value?.bestRecords ?? const [],
    );
    return {
      for (final record in [...b50.fresh, ...b50.old]) ?record.chart.imageName,
      ...await _ref.read(appDatabaseProvider).recordsDao.playedImageNames(),
    };
  }
}
