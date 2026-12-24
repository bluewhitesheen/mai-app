# mai_app（Flutter 版）

精簡版 maimai DX 查分 app，還在開發中。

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

### 正式簽章

release 用 `android/key.properties` 指定的 keystore 簽章。這個檔案和 keystore 都不進 git：

```properties
storeFile=<keystore 的路徑；相對路徑從 android/ 算起，Windows 也用 / 分隔>
storePassword=<keystore 密碼>
keyAlias=<alias>
keyPassword=<key 密碼>
```

- 沒有 `key.properties` 時，release 會退回 debug key 並印出警告。這種 APK 只能自己測試，不要散布。
- 確認 APK 是用哪個憑證簽的：`apksigner verify --print-certs -v <apk>`（在 Android SDK 的 `build-tools/<版本>/`）。
- **keystore 或密碼弄丟，就不能再更新已安裝的 app**：Android 只接受同一個 key 簽的更新，換 key 只能先移除再裝，app 裡的資料會不見。keystore 和密碼要一起備份到這台電腦以外的地方，也不要外流。
- 已經裝了 debug key 版本的手機，不能直接裝正式版。要先裝一次帶 key rotation lineage（debug → 正式）的過渡版，之後才能裝正式版（Android 13 以上）。做法見 [apksigner](https://developer.android.com/tools/apksigner) 的 `rotate` 和 `sign --lineage`。lineage 裡舊 key 的 `installed-data` 和 `permission` 能力要開，少了 `permission` 會被拒絕（`INSTALL_FAILED_DUPLICATE_PERMISSION`）。
- **裝了正式版、有真實資料的手機，不要對它跑 `flutter run`（debug）、`flutter install` 或 integration test**：debug 版的簽章不同，裝不上去時 flutter 會自動移除舊 app 再裝，資料會全部不見；`flutter install` 則是一律先移除。更新只用 `adb install -r <apk>`，失敗時不會動到舊 app。

## 檢查

```bash
flutter analyze
flutter test
dart run build_runner build   # drift 的資料表改了之後重新產生程式碼
dart run tool/build_catalog.dart <songs.json>   # 重新產生內建歌曲資料（見「歌曲資料格式」）
node tool/bookmarklet/build.mjs                # 重新產生 Chrome 匯出書籤（見 tool/bookmarklet/README.md）
flutter test integration_test/db_open_test.dart -d emulator-5554   # 在模擬器上開資料庫的冒煙測試（測完 app 會被移除，要重裝）
```

## 資料庫（drift）

- 資料表在 `lib/data/db/tables.dart`，DAO 是 `catalog_dao.dart`（歌曲目錄）、`records_dao.dart`（成績、遊玩、Rating 快照）、`play_stats_dao.dart`（遊玩次數）和 `user_dao.dart`（玩家資料、設定）。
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

版本紀錄：

- v1 → v2：`best_records`、`plays`、`rating_snapshots` 加上 `region`（國際版、日版是不同帳號，成績分開存），新增 `player_profiles`、`app_settings`。v1 的 app 沒寫過使用者資料，所以那三張表直接重建；歌曲資料不動。
- v2 → v3：`plays` 加 `is_new_best`（官方頁面的 NEW RECORD，官方只留最近 50 筆，不存就補不回來）。只加欄位，資料都不動。
- v3 → v4：新增 `chart_play_stats`（官方單曲頁的遊玩次數、最後遊玩時間）和 `music_detail_pages`（每首歌的單曲頁抓過沒、要不要再抓）。只加新表，資料都不動。

## 歌曲資料格式

app 只讀我們自己的精簡格式（`assets/catalog.json`，之後 OTA 也是同一個格式）。來源是 [JP-maimai-Net](https://github.com/KJLavender/JP-maimai-Net) 的 `data/songs.json`，由發佈端用轉檔工具轉出來：

```bash
dart run tool/build_catalog.dart <songs.json 路徑> [--out assets/catalog.json] [--allow-missing-ids]
```

- 同樣的輸入一定產生一模一樣的檔案。
- 輸出檔已經存在時會比對歌曲 id：舊檔有、新檔沒有的 id 會列出來、不寫檔（exit 2）；確認是故意的再加 `--allow-missing-ids`。
- 寫檔前會用 app 的 `parseCatalog` 讀一次。
- 轉換在 `tool/src/catalog_builder.dart`，app 端解析在 `lib/data/songs/catalog.dart`，內建檔讀取在 `lib/data/songs/bundled_catalog.dart`。測試：`test/tool/build_catalog_test.dart`（本機有 `../../maimai-net/JP-maimai-Net` clone 時，會用完整的 songs.json 檢查譜面數）。
- 改了轉檔規則要重新產生測試用的 fixture：`dart run tool/build_catalog.dart test/fixtures/songs_sample.json --out test/fixtures/catalog_sample.json`。
- 換了內建的 `assets/catalog.json` 之後，`test/data/songs/catalog_test.dart` 與 `test/data/db/catalog_dao_test.dart` 裡寫死的內建資料數字（歌曲數、譜面數、兩區譜面數與新曲數、`dataVersion`）要跟著改，數字要從新的 songs.json 獨立數出來，不要抄測試的實際輸出。

### 線上更新（OTA）

版本檔網址在建置時設定，沒設定就完全不連線：

```bash
flutter build apk --dart-define=MAI_CATALOG_MANIFEST_URL=https://<專案ID>.web.app/v1/manifest.json
```

啟動時匯入內建資料後在背景檢查，24 小時最多一次，失敗也算（`lib/data/ota/ota_updater.dart`）。

封面用到才下載，之後一直留著（`lib/data/ota/cover_store.dart`）。存在 `getApplicationSupportDirectory()/covers/`，兩份 Android 備份規則都排除；版本檔的 `covers` 變成 `null` 時整個刪掉。

- 成績和歌曲資料都不用等線上更新：連不上、檔案有問題就沿用手機裡的，隔天再試。
- 封面由 `Jacket`（`lib/widgets/jacket.dart`）顯示。還沒下載到、沒有圖、圖壞掉或封面停用時，是同樣大小的色塊加曲名首字。
- 同時最多下載 4 張，畫面上最新要的先抓；輪到時已經捲過去或換分頁的不抓。
- 沒有圖（404）7 天後再問；其他失敗同一張停 10 分鐘，連不上時全部先停 1 分鐘。時間到之後，等那一列重新出現在畫面上才會再試。

### 檔案格式

UTF-8 JSON。最上層每個鍵一行、`versions` 和 `songs` 每個元素一行，方便看 git diff。

| 鍵 | 內容 |
|---|---|
| `formatVersion` | 目前是 `1`。只在**不相容**的改動時加一；app 讀到不是 1 就拒絕（`UnsupportedCatalogFormatException`）。新增欄位不用加，app 會忽略不認得的欄位 |
| `dataVersion` | `<songs.json 的 updated>+<sha256 前 12 碼>`，例如 `2026-12-11+b2f5ecf34b94`。sha256 算的是「`dataVersion` 填空字串時」的整份輸出，可以重現。只拿來比對一不一樣，不要比大小 |
| `sourceDate` | 上游資料日期（songs.json 的 `updated`），給畫面顯示 |
| `currentVersion` | `{"jp": 版本索引, "intl": 版本索引}`，兩區的目前版本。新曲枠＝版本 ≥ 目前版本 − 1 |
| `versions` | `[{"name", "abbr", "releaseDate"}]`，陣列位置就是版本索引，只能往後加 |
| `songs` | 歌曲陣列，見下表。不收宴 |

歌曲：

| 鍵 | 內容 |
|---|---|
| `id` | 穩定的歌曲 id（見下面） |
| `title` | 官方曲名，原樣保留、不 trim（有一首的曲名就是一個全形空白） |
| `artist`、`category` | 藝術家、日文類別名稱（例如 `POPS＆アニメ`） |
| `bpm` | 整數，可能是 null |
| `version` | 歌曲的版本索引 |
| `releaseDate` | `YYYY-MM-DD` |
| `imageName` | 封面檔名（sha256 + `.png`，內容可能是 WebP），下載封面、對應官方封面用 |
| `locked` | 未解禁，只在 true 時出現 |
| `comment` | 備註，非空才出現 |
| `charts` | `[{"type", "difficulty", "jp", "intl"}]`：`type` 是 `dx`／`std`；`difficulty` 是 `basic`～`remaster`；`jp`／`intl` 各是 `[等級, 定數 或 null, 版本索引, 是否收錄]` |

- 定數是 null：上游只有用等級估的值（估計旗標是 1），沒有真正的定數。
- 國際版沒有覆寫時，`intl` 的等級、定數、版本等於日版；是否收錄看地區位元。
- 兩區都下架的譜面照樣收（`[…, false]`），成績才對得回去。

### 歌曲 id

- 曲名不重複：id＝曲名（原樣）。
- 曲名重複：**最舊的那首**（版本索引 → 發行日 → 在輸入裡的順序）用曲名，其他的用 `曲名（類別）`（全形括號）。之後再出同名歌，舊的 id 不會變。
- 目前只有 `Link`（maimai）與 `Link（niconico＆ボーカロイド）`。
- 加了類別還是撞號就轉檔失敗，要在 `assignSongIds` 加特例。

## 目錄

```
lib/
├─ app/         路由（go_router）、theme
├─ domain/      純 Dart 邏輯：rating 計算、場次切分
├─ data/
│   ├─ net/     WebView 登入、cookie、官方網頁 HTML 解析
│   ├─ import/  接收、讀取 Chrome 書籤匯出的成績檔，寫進資料庫
│   ├─ db/      drift 本地資料庫
│   ├─ share/   把圖片分享出去、存到相簿
│   └─ songs/   歌曲與定數資料
├─ providers/   riverpod provider
└─ features/    home / songs / song_detail（單曲頁）/ rating / b50_image / history / sync / import / settings 各畫面
```

## 環境上的坑

- **新版 Android Command-line Tools 的 `sdkmanager` 已經 deprecated**，會轉呼叫新的 Android CLI。舊格式的套件名稱（`ndk;28.2.13676358`）會被拆錯，所以 Gradle 自動安裝 SDK 元件（例如 NDK）時會失敗。遇到 `sdkmanager did not install ...` 時，手動用新格式裝：

  ```powershell
  & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install ndk/28.2.13676358
  ```

  套件名稱用 `/` 分隔，用 `android sdk list --all` 看有哪些可以裝。
- **不用加 `sqlite3_flutter_libs`。** `sqlite3` 從 3.x 起不需要它，它的 0.6.0 版是空殼。
