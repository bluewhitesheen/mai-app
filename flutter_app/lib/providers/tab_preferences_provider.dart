import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/tab_preferences.dart';
import 'database_provider.dart';

final tabPreferencesProvider =
    AsyncNotifierProvider<TabPreferencesNotifier, List<TabPreference>>(
      TabPreferencesNotifier.new,
    );

class TabPreferencesNotifier extends AsyncNotifier<List<TabPreference>> {
  Future<void> _pendingSave = Future.value();

  @override
  Future<List<TabPreference>> build() async {
    try {
      final dao = ref.watch(appDatabaseProvider).userDao;
      return List.unmodifiable(await dao.savedTabPreferences());
    } catch (e) {
      debugPrint('[settings] 讀取底部分頁設定失敗：${e.runtimeType}');
      return List.unmodifiable(defaultTabPreferences());
    }
  }

  Future<void> reorder(int oldIndex, int newIndex) {
    final next = [...state.requireValue];
    next.insert(newIndex, next.removeAt(oldIndex));
    return _save(next);
  }

  Future<void> setVisible(AppTab tab, bool visible) async {
    final current = state.requireValue;
    if (tab == AppTab.settings ||
        (!visible && current.where((entry) => entry.visible).length <= 2)) {
      return;
    }
    await _save([
      for (final entry in current)
        if (entry.tab == tab) (tab: tab, visible: visible) else entry,
    ]);
  }

  Future<void> reset() => _save(defaultTabPreferences());

  Future<void> _save(List<TabPreference> entries) {
    final dao = ref.read(appDatabaseProvider).userDao;
    state = AsyncData(List.unmodifiable(entries));
    // 連續調整時，依操作順序寫入。
    return _pendingSave = _pendingSave.then((_) async {
      try {
        await dao.saveTabPreferences(entries);
      } catch (e) {
        debugPrint('[settings] 儲存底部分頁設定失敗：${e.runtimeType}');
      }
    });
  }
}
