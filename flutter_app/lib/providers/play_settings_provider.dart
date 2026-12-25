import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/play_settings.dart';
import 'database_provider.dart';

/// 讀完才提供設定，避免啟動時短暫顯示預設的遊玩日。
final playSettingsProvider =
    AsyncNotifierProvider<PlaySettingsNotifier, PlaySettings>(
      PlaySettingsNotifier.new,
    );

class PlaySettingsNotifier extends AsyncNotifier<PlaySettings> {
  @override
  Future<PlaySettings> build() async {
    try {
      return await ref.watch(appDatabaseProvider).userDao.savedPlaySettings();
    } catch (e) {
      debugPrint('[settings] 讀取紀錄設定失敗：${e.runtimeType}');
      return const PlaySettings();
    }
  }

  /// 先更新畫面，寫入失敗時仍保留這次選擇。
  Future<void> select({required int startHour}) async {
    state = AsyncData(PlaySettings(startHour: startHour));
    try {
      final dao = ref.read(appDatabaseProvider).userDao;
      await dao.saveStartHour(startHour);
    } catch (e) {
      debugPrint('[settings] 儲存紀錄設定失敗：${e.runtimeType}');
    }
  }
}
