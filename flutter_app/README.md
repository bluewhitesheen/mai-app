# mai_app（Flutter 版）

精簡版 maimai DX 查分 app。還在開發中：歌曲資料格式改版做到一半，`flutter test` 目前編譯不過。

- Flutter 3.50.4 stable（Dart 3.14.4），裝在 `C:\dev\flutter`
- Android package／iOS bundle id：`dev.yajusenpai.maiapp`
- 只做 Android 和 iOS

## 第一次設定

1. `flutter doctor`：Flutter 和 Android toolchain 兩項要打勾（Visual Studio 那項不用管）。
2. 在這個資料夾執行 `flutter pub get`。

## 執行

```bash
flutter devices        # 看有哪些模擬器或手機
flutter run            # 只有一台時直接跑；多台用 flutter run -d <id>
```

- 模擬器：在 Android Studio → Device Manager 建一個 AVD，或用 `emulator -list-avds` 看已經有的。
- 實體手機：開啟「開發人員選項 → USB 偵錯」並用 USB 接上，用 `adb devices` 確認看得到。
- 跑起來之後，在終端機按 `r` 是 hot reload，按 `R` 是 hot restart。

## 編譯

```bash
flutter build apk --debug                       # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release --split-per-abi     # 依 CPU 架構各出一個 APK
```

## 檢查

```bash
flutter analyze
flutter test
dart run build_runner build   # drift 的資料表改了之後重新產生程式碼
flutter test integration_test/db_open_test.dart -d emulator-5554   # 在模擬器上開資料庫的冒煙測試（測完 app 會被移除，要重裝）
```

## 資料庫（drift）

- 資料表在 `lib/data/db/tables.dart`，DAO 是 `catalog_dao.dart`（歌曲目錄）和 `records_dao.dart`（成績、遊玩、Rating 快照）。
- 正式開檔：`lib/data/db/open_database.dart` 的 `openAppDatabase()`（`drift_flutter`），檔案在 `getApplicationSupportDirectory()/mai_app.sqlite`，Android 上是 `/data/user/0/dev.yajusenpai.maiapp/files/mai_app.sqlite`。
- 測試用 `AppDatabase(NativeDatabase.memory())`。主機上跑 `flutter test` 用的 SQLite 由 `sqlite3` 套件的 build hook 下載（`.dart_tool/hooks_runner/shared/sqlite3/`），不用另外裝。

### 資料庫 migration

照 drift 官方的 `make-migrations` 流程（設定在 `build.yaml`）：

1. 改 `tables.dart`，把 `app_database.dart` 的 `schemaVersion` 加一。
2. `dart run build_runner build`
3. `dart run drift_dev make-migrations`：匯出新版 schema 到 `drift_schemas/app_database/`、更新 `lib/data/db/app_database.steps.dart`、在 `test/drift/app_database/` 產生測試（第一次升級時會產生 `migration_test.dart`）。
4. 在 `app_database.dart` 的 `stepByStep(...)` 補 `fromXToY: (m, schema) async { ... }`。
5. `flutter test test/drift`

`drift_schemas/` 和 `test/drift/app_database/generated/` 是產生的檔案，要一起進版控，不要手改。

## 目錄

```
lib/
├─ app/         路由（go_router）、theme
├─ domain/      純 Dart 邏輯：rating 計算、場次切分
├─ data/
│   ├─ net/     WebView 登入、cookie、官方網頁 HTML 解析
│   ├─ db/      drift 本地資料庫
│   └─ songs/   歌曲與定數資料
├─ providers/   riverpod provider
└─ features/    home / songs / rating / history / sync / settings 各畫面
```

## 環境上的坑

- **新版 Android Command-line Tools 的 `sdkmanager` 已經 deprecated**，會轉呼叫新的 Android CLI。舊格式的套件名稱（`ndk;28.2.13676358`）會被拆錯，所以 Gradle 自動安裝 SDK 元件（例如 NDK）時會失敗。遇到 `sdkmanager did not install ...` 時，手動用新格式裝：

  ```powershell
  & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install ndk/28.2.13676358
  ```

  套件名稱用 `/` 分隔，用 `android sdk list --all` 看有哪些可以裝。
- **不用加 `sqlite3_flutter_libs`。** `sqlite3` 從 3.x 起不需要它，它的 0.6.0 版是空殼。
