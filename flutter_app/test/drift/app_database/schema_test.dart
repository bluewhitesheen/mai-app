// 資料庫 schema 的測試（drift 官方 migration 測試工具 SchemaVerifier）。
//
// - `drift_schemas/app_database/drift_schema_vN.json`：各版本匯出的 schema。
// - `generated/`：`dart run drift_dev make-migrations`（或
//   `drift_dev schema generate`）產生的各版本 schema，不要手改。
// - schemaVersion 改成 2 後跑 make-migrations，會在這個資料夾另外產生
//   `migration_test.dart`（測所有版本之間的升級），這個檔案保留。
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/db/app_database.dart';

import 'generated/schema.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('匯出的 v1 schema 和程式碼一致', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 1);
    await db.close();
  });

  test('新安裝（onCreate）建出來的就是目前版本的 schema', () async {
    final db = AppDatabase(NativeDatabase.memory());
    expect(db.schemaVersion, GeneratedHelper.versions.last);
    await verifier.migrateAndValidate(db, db.schemaVersion);
    await db.close();
  });
}
