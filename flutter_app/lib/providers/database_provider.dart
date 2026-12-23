import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/db/open_database.dart';

/// App 的資料庫（[openAppDatabase]，drift_flutter 在背景 isolate 開檔）。
/// 整個 app 共用一個連線，[ProviderScope] 拆掉時關掉。
///
/// 測試換成記憶體資料庫：
/// `appDatabaseProvider.overrideWith((ref) { final db = AppDatabase(NativeDatabase.memory()); ref.onDispose(db.close); return db; })`。
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = openAppDatabase();
  ref.onDispose(db.close);
  return db;
});
