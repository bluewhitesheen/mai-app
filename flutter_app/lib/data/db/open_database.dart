/// 正式 app 開資料庫的方式（drift 官方 Flutter 設定：`drift_flutter` 的
/// [driftDatabase]，在背景 isolate 開檔）。
///
/// 檔案位置：path_provider 的 `getApplicationSupportDirectory()` 底下的
/// `mai_app.sqlite`。Android 上是 `/data/user/0/<applicationId>/files/mai_app.sqlite`
/// （另有 `-wal`／`-journal` 暫存檔）。這個資料夾預設**會**被 Android 備份，
/// 使用者決定資料庫跟著備份（PLAN.md T16）。
///
/// app 裡用 `providers/database_provider.dart` 的 `appDatabaseProvider` 拿，
/// 不要自己呼叫。
library;

import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'app_database.dart';

/// 資料庫檔名（不含副檔名，drift_flutter 會加 `.sqlite`）
const appDatabaseName = 'mai_app';

AppDatabase openAppDatabase() => AppDatabase(
  driftDatabase(
    name: appDatabaseName,
    native: const DriftNativeOptions(
      databaseDirectory: getApplicationSupportDirectory,
    ),
  ),
);
