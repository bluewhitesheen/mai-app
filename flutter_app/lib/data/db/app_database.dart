/// App 的本地資料庫（drift）。
///
/// - 正式開檔用 `open_database.dart` 的 [openAppDatabase]。
/// - 測試傳 `NativeDatabase.memory()` 進建構子。
///
/// migration 照 drift 官方的 `make-migrations` 流程（見 `flutter_app/README.md`）：
/// 改資料表 → [schemaVersion] 加一 → `dart run drift_dev make-migrations` →
/// 在 [_schemaUpgrade] 補 `fromXToY` → 跑 `test/drift/` 的測試。
library;

import 'package:drift/drift.dart';

import 'app_database.steps.dart';
import 'catalog_dao.dart';
import 'records_dao.dart';
import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Songs,
    Charts,
    Versions,
    CatalogMeta,
    BestRecords,
    Plays,
    RatingSnapshots,
  ],
  daos: [CatalogDao, RecordsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: _schemaUpgrade,
  );
}

// 寫在 class 外面，避免 migration 步驟引用到「目前」的資料表定義
// （drift 文件 migrations/ 的建議）。
extension _Migrations on GeneratedDatabase {
  OnUpgrade get _schemaUpgrade => stepByStep();
}
