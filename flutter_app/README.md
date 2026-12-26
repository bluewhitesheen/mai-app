# 星軌

精簡版 maimai DX 查分 app，還在開發中。

- Flutter 3.50.4 stable（Dart 3.14.4），裝在 `C:\dev\flutter`
- Android package／iOS bundle id：`dev.yajusenpai.maiapp`
- 只做 Android 和 iOS

## 自己打包 APK

不想安裝 Release 裡的 APK，可以用原始碼自己打包一份，不需要我們的簽章金鑰。

**1. 準備工具**

- [Git](https://git-scm.com/)
- [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4 stable
- [Android Studio](https://developer.android.com/studio)（會一起裝好 Android SDK 和 Java）

裝好後執行 `flutter doctor`，Flutter 和 Android toolchain 兩項都打勾就可以了。如果提示還沒接受 Android 授權，執行 `flutter doctor --android-licenses`。

**2. 下載原始碼並打包**

```bash
git clone https://github.com/bluewhitesheen/mai-app.git
cd mai-app/flutter_app
flutter pub get
flutter build apk --release --target-platform android-arm64
```

想打包某個發佈版本，在 `cd` 之前改用 `git clone --branch v1.0.0 https://github.com/bluewhitesheen/mai-app.git`（換成要的版本）。

過程中會出現 `This release build is signed with the DEBUG key. Do not distribute it.`，這是正常的：你沒有我們的金鑰，所以改用你電腦上的測試金鑰簽章。自己用沒問題，不要拿去散布。

**3. 安裝到手機**

APK 在 `build/app/outputs/flutter-apk/app-release.apk`，傳到手機上打開，或用 USB 接上手機後執行：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

**自己打包的版本和 Release 版不能互相更新**，因為簽章不同。要換就得先移除舊的 app，裡面的資料會不見。之後要更新，也要在同一台電腦上打包（測試金鑰每台電腦不同）。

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
dart run tool/build_catalog.dart <data.json>    # 重新產生內建歌曲資料（見「歌曲資料格式」）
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
- v4 → v5：新增 `play_details`（官方明細頁的判定數，官方只留最近 50 筆），`charts` 加 `notes`（物量，重新匯入歌曲資料時填）。原有資料都不動。

## 歌曲資料格式

app 只讀我們自己的精簡格式（內建的是 `assets/catalog.json`）。來源是 [bluewhitesheen/mai-bot 的 data.json](https://github.com/bluewhitesheen/mai-bot/blob/main/data.json)（zetaraku 格式，歌曲、定數、物量都在裡面），內建的由發佈端用轉檔工具轉出來（app 自己下載的見「線上更新」）：

```bash
dart run tool/build_catalog.dart <data.json 路徑> [--out assets/catalog.json] [--allow-missing-ids] [--allow-version-change]
```

- 同樣的輸入一定產生一模一樣的檔案。
- 輸出檔已經存在時會比對歌曲 id：舊檔有、新檔沒有的 id 會列出來、不寫檔（exit 2）；確認是故意的再加 `--allow-missing-ids`。
- 日版或國際版的目前版本跟舊檔不同時也會停下（exit 2），因為新曲枠（B15）會跟著換；確認遊戲真的改版了再加 `--allow-version-change`。
- 寫檔前會用 app 的 `parseCatalog` 讀一次。
- 轉換在 `lib/data/songs/catalog_builder.dart`，app 端解析在 `lib/data/songs/catalog.dart`，內建檔讀取在 `lib/data/songs/bundled_catalog.dart`。測試：`test/tool/build_catalog_test.dart`（本機有 `../../mai-bot` clone 時，會用完整的 data.json 檢查譜面數）。
- 改了轉檔規則要重新產生測試用的 fixture：`dart run tool/build_catalog.dart test/fixtures/data_sample.json --out test/fixtures/catalog_sample.json`，並把 `catalogBuilderRevision` 加一（線上更新過的手機才會用新規則重轉）。
- 換了內建的 `assets/catalog.json` 之後，`test/data/songs/catalog_test.dart` 與 `test/data/db/catalog_dao_test.dart` 裡寫死的內建資料數字（歌曲數、譜面數、兩區譜面數與新曲數、`dataVersion`）要跟著改，數字要從新的 data.json 獨立數出來，不要抄測試的實際輸出。

### 更新歌曲資料

在 `flutter_app/` 執行：

```bash
curl -o data.json https://raw.githubusercontent.com/bluewhitesheen/mai-bot/main/data.json
dart run tool/build_catalog.dart data.json
```

轉檔會更新 `assets/catalog.json`，並列出缺物量的一般歌曲（通常是剛追加的歌；缺項或加總不符也當作缺）。下載的 `data.json` 不要 commit。有新歌時，封面檔名清單也要更新，見下面「歌曲封面」。

更新後重建 app 並發佈新版。不發新版也可以，app 會自己抓新的 data.json。

### 線上更新

`lib/data/songs/catalog_update.dart`、`lib/providers/catalog_update_provider.dart`。開 app 3 秒後、和隔 6 小時以上回到 app 時，去 `raw.githubusercontent.com` 看 mai-bot 的 `data.json`；設定頁點「歌曲資料日期」可以馬上檢查。

- 帶上次的 ETag，沒變只有一個 304。有變約下載 0.4 MB（gzip），在 isolate 用同一套轉檔程式轉。
- 日期比裝著的新（或同一天但內容不同）才換。內建的那份比較舊、或跟下載的同一天，都不會蓋掉下載的。
- 某版本至少 10 首歌才會成為目前版本，避免一首標錯就換掉整個新曲枠。
- 下載失敗、格式對不上、歌曲數少於裝著的 95%，都保留原本的資料，回到 app 時隔 10 分鐘以上再試。
- 新歌的封面靠內建的 `assets/cover_names.txt`，清單裡沒有的先顯示色塊。

### 歌曲封面

repo 和 APK 都不含封面圖。畫面上需要某張封面時，app 才從 maimai DX NET 下載，存在手機的快取資料夾，之後不再重抓。
一次只抓一張，每張間隔 0.25 秒；捲過去、還沒開始抓的會取消；連續失敗 3 張就停 1 分鐘。拿不到的封面顯示色塊和曲名第一個字。

開著 app 時，也會在背景慢慢下載打過的歌的封面（B50 先抓，每張至少隔 1 秒；同步中或 app 不在畫面上時不抓）。
所有封面預設只用 Wi-Fi 下載，要用行動數據就打開「設定」或同步頁的「用行動數據下載封面」。iOS 還沒做網路判斷，一律當成行動數據。

目錄的 `imageName` 是雜湊值，推不回官方網址，所以 app 內建一份官方檔名清單 `assets/cover_names.txt`（只有檔名，沒有圖）。更新時先下載兩區的官方歌曲清單，再轉檔：

```bash
curl -o jp.json https://maimai.sega.jp/data/maimai_songs.json
curl -o intl.json https://maimai.sega.com/assets/data/maimai_songs.json
dart run tool/build_cover_names.dart jp.json intl.json
```

已從官方清單刪除的歌多半沒有封面。下載在 `lib/data/net/cover_store.dart`，設定與背景下載在 `lib/providers/cover_provider.dart`，測試在 `test/data/net/cover_store_test.dart`。

### 檔案格式

UTF-8 JSON。最上層每個鍵一行、`versions` 和 `songs` 每個元素一行，方便看 git diff。

| 鍵 | 內容 |
|---|---|
| `formatVersion` | 目前是 `1`。只在**不相容**的改動時加一；app 讀到不是 1 就拒絕（`UnsupportedCatalogFormatException`）。新增欄位不用加，app 會忽略不認得的欄位 |
| `dataVersion` | `<data.json 的 updateTime 日期>+<sha256 前 12 碼>`，例如 `2026-12-25+bdbc1b0bb8b9`。sha256 算的是「`dataVersion` 填空字串時」的整份輸出，可以重現。只拿來比對一不一樣，不要比大小 |
| `sourceDate` | 上游資料日期（data.json 的 `updateTime`，UTC），給畫面顯示 |
| `currentVersion` | `{"jp": 版本索引, "intl": 版本索引}`，兩區的目前版本。新曲枠＝版本 ≥ 目前版本 − 1。兩者都排除宴 |
| `versions` | `[{"name", "abbr", "releaseDate"}]`，陣列位置就是版本索引，只能往後加 |
| `songs` | 歌曲陣列，含有 `[…]` 前綴的宴（含已下架） |

歌曲：

| 鍵 | 內容 |
|---|---|
| `id` | 穩定的歌曲 id（見下面） |
| `title` | 官方曲名，原樣保留、不 trim（有一首的曲名就是一個全形空白） |
| `artist`、`category` | 藝術家、日文類別名稱（例如 `POPS＆アニメ`） |
| `bpm` | 整數，可能是 null |
| `version` | 歌曲的版本索引 |
| `releaseDate` | `YYYY-MM-DD` |
| `imageName` | 封面檔名（sha256 + `.png`，內容可能是 WebP），用來對應官方封面，見「歌曲封面」 |
| `locked` | 未解禁，只在 true 時出現 |
| `comment` | 備註，非空才出現 |
| `charts` | `[{"type", "difficulty", "jp", "intl", "notes"}]`：`type` 是 `dx`／`std`；`difficulty` 是 `basic`～`remaster`。宴的兩個代碼都是 `utage`；`jp`／`intl` 各是 `[等級, 定數 或 null, 版本索引, 是否收錄]` |
| `charts[].notes` | 選填，`[tap, hold, slide, touch, break]`，各為非負整數，沒有 touch 時填 0 |

- 每首宴只有一張譜面，保留原等級（如 `13+?`），定數固定為 null。宴可查成績，不計 Rating、B50 和首頁 AP 統計。備註含「バディ」的宴是 Buddy，顯示合計達成率，評價按一半計算。
- 一般譜面定數是 null：上游的 `internalLevel` 是 null，沒有真正的定數（`internalLevelValue` 是用等級估的，不用）。國際版只覆寫等級、沒給定數時也是 null，不沿用日版的。
- 國際版沒有覆寫時，`intl` 的等級、定數、版本等於日版；是否收錄看 `regions`。
- 兩區都下架的譜面照樣收（`[…, false]`），成績才對得回去。

### 歌曲 id

- 曲名不重複：id＝曲名（原樣）。
- 一般歌曲和宴分開判斷重名。宴同名時每一首都用 `曲名（日版等級）`，例如 `[宴]Wonderland Wars　オープニング（12?）`。沒有前綴的舊宴略過，任一區仍可玩就轉檔失敗。
- 一般歌曲曲名重複：**最舊的那首**（版本索引 → 發行日 → 在輸入裡的順序）用曲名，其他的用 `曲名（類別）`（全形括號）。之後再出同名歌，舊的 id 不會變。
- 一般歌曲目前只有 `Link`（maimai）與 `Link（niconico＆ボーカロイド）`。
- 最後所有 id 一起檢查，撞號就轉檔失敗。

## 更新機廳資料

在 `flutter_app/` 執行，將 `<JP-maimai-Net>` 換成來源專案的路徑：

```bash
dart run tool/build_arcades.dart <JP-maimai-Net> [--out assets/arcades.json]
```

工具讀取 `data/arcades.csv` 和 `data/data_date.txt`，依來源順序產生 `assets/arcades.json`。相同輸入會產生相同檔案。營業時間不收：一部分來自 Google，條款不允許長期存放，而且用 Google 地圖打開就看得到最新的。

座標、地址修正與歇業名單維護在 `tool/src/arcade_overrides.dart`，以詳細連結的 sid 為鍵。轉檔會警告並略過座標無效或超出範圍的店，也會警告來源已找不到的人工修正 sid。台灣地址判斷不出縣市時會停止，請先核對來源地址。

轉檔後檢查輸出的間數與警告，執行 `flutter test test/tool/build_arcades_test.dart test/data/arcades`。重新建置 app 後，使用者可在「設定 → 機廳 → 附近機廳」查看新資料。

## 目錄

```
lib/
├─ app/         路由（go_router）、theme
├─ domain/      純 Dart 邏輯：rating 計算、遊玩紀錄分道
├─ data/
│   ├─ net/     WebView 登入、cookie、官方網頁 HTML 解析
│   ├─ import/  接收、讀取 Chrome 書籤匯出的成績檔，寫進資料庫
│   ├─ db/      drift 本地資料庫
│   ├─ share/   把圖片分享出去、存到相簿
│   └─ songs/   歌曲與定數資料
├─ providers/   riverpod provider
└─ features/    home / songs / song_detail（單曲頁）/ rating / b50_image / score_image（成績圖）/ history / sync / import / settings 各畫面
                image_rendering/ 共用的 Canvas 繪圖、封面解碼與 PNG 輸出
```

## 環境上的坑

- **新版 Android Command-line Tools 的 `sdkmanager` 已經 deprecated**，會轉呼叫新的 Android CLI。舊格式的套件名稱（`ndk;28.2.13676358`）會被拆錯，所以 Gradle 自動安裝 SDK 元件（例如 NDK）時會失敗。遇到 `sdkmanager did not install ...` 時，手動用新格式裝：

  ```powershell
  & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install ndk/28.2.13676358
  ```

  套件名稱用 `/` 分隔，用 `android sdk list --all` 看有哪些可以裝。
- **不用加 `sqlite3_flutter_libs`。** `sqlite3` 從 3.x 起不需要它，它的 0.6.0 版是空殼。
