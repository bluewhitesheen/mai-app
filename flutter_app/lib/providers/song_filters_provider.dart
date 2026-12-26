import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/song_filters.dart';
import 'database_provider.dart';

/// 歌曲頁上次的篩選選擇，重開 app 也還在。
final songFiltersProvider =
    AsyncNotifierProvider<SongFiltersNotifier, SongFilters>(
      SongFiltersNotifier.new,
    );

class SongFiltersNotifier extends AsyncNotifier<SongFilters> {
  Future<void> _pendingSave = Future.value();

  @override
  Future<SongFilters> build() async {
    try {
      return await ref.watch(appDatabaseProvider).userDao.savedSongFilters();
    } catch (e) {
      debugPrint('[settings] 讀取歌曲篩選失敗：${e.runtimeType}');
      return const SongFilters();
    }
  }

  /// 先更新畫面，寫入失敗時仍保留這次選擇。
  Future<void> save(SongFilters filters) {
    final dao = ref.read(appDatabaseProvider).userDao;
    state = AsyncData(filters);
    // 連續調整時，依操作順序寫入。
    return _pendingSave = _pendingSave.then((_) async {
      try {
        await dao.saveSongFilters(filters);
      } catch (e) {
        debugPrint('[settings] 儲存歌曲篩選失敗：${e.runtimeType}');
      }
    });
  }
}
