# 匯出書籤

給不能在 app 裡登入的玩家用。玩家在手機 Chrome 登入 maimai DX NET，從網址列執行書籤，書籤抓 7 個頁面、壓成一個檔案，再用分享選單傳給 mai-app。書籤只抓不解析，解析在 app 裡，所以官網改版通常只要改 app。

| 檔案 | 內容 |
|---|---|
| `src/main.js` | 主程式：面板、抓頁面、壓縮、分享 |
| `src/loader.js` | 書籤最前面的載入程式：解開主程式並執行 |
| `build.mjs` | 產生 `assets/bookmarklet.txt` |
| `verify.mjs` | 用電腦版 Chrome 和假官網跑真的書籤 |

只用 Node 內建模組，不用裝套件（用 Node 24 試過）。

## 建置與檢查

在 `flutter_app/` 執行：

```bash
node tool/bookmarklet/build.mjs                   # 改了 src/ 就要重跑
node tool/bookmarklet/verify.mjs                  # 約 20 秒，不會連到任何網站
flutter test test/tool/bookmarklet_test.dart      # 產物跟原始碼一致、匯出檔能解析
```

- Chrome 不在預設位置時，設環境變數 `CHROME_PATH`。
- 只跑一部分：後面加情境名稱，例如 `verify.mjs 成功 登入失效`。加 `--shots <資料夾>` 會存截圖。
- 改了 `test/fixtures/` 的官網頁面或檔案格式後，用 `verify.mjs --write-fixture` 重新產生 `test/fixtures/export_intl.txt`。這是真的書籤抓假官網做出來的檔案，內容只來自去個資的 fixture（BASIC～MASTER 沒有國際版的，用日版的代替）。

## 檔案格式（版本 1）

副檔名是 `.txt`、MIME 是 `text/plain`，因為 Chrome 的分享只收名單內的類型。內容其實是 gzip，解開是 UTF-8 JSON：

```json
{"format":"mai-app-export","version":1,"host":"maimaidx-eng.com","exportedAt":"2026-12-24T08:00:00.000Z","pages":[{"path":"/maimai-mobile/home/","html":"..."}]}
```

| 欄位 | 內容 |
|---|---|
| `format` | 固定是 `mai-app-export` |
| `version` | 目前是 `1`。不相容的改動才加一；app 讀到不認得的版本要拒絕 |
| `host` | `maimaidx-eng.com`（國際版）或 `maimaidx.jp`（日版） |
| `exportedAt` | 7 頁都抓完的時間，UTC，用手機的時鐘 |
| `pages` | 一定是 7 頁，照下面的順序 |
| `pages[].path` | 路徑，含 query |
| `pages[].html` | 官網回的 HTML，只有 token 和很長的 `idx` 被清空（見「規則」） |

`pages` 的順序，跟 `lib/data/net/` 抓的一樣：

1. `/maimai-mobile/home/`
2. `/maimai-mobile/record/musicGenre/search/?genre=99&diff=0`，到 `diff=4` 共 5 頁（BASIC～Re:MASTER）
3. `/maimai-mobile/record/`

檔名是 `mai-app-2026-12-24-16-00-00.txt`，用手機當地的時間。app 不要靠檔名判斷。

檔案來自別的 app，app 讀的時候要當成不可信的資料：

- 解壓縮設上限 32 MB，超過就停。解析前也先數 JSON 的物件、陣列、逗號（合計上限 1000 個）和每頁的 `<`（上限 30 萬個），不然很小的惡意檔也能吃掉幾 GB 記憶體。
- `format`、`version`、`host` 不對，或 7 個 `path` 跟上面的清單和順序不完全一樣，就整份拒絕。
- 不認得的欄位忽略，同一個版本以後可能會多欄位。

大小還沒有真的整份匯出量過。用真實頁面的內容推估，1584 個譜面全打過的帳號，解開約 9 MB，壓縮後約 0.3～0.5 MB。

檔案裡的個資：玩家名稱、稱號、留言、頭像、rating、全部成績，還有最近 50 筆遊玩紀錄的時間。沒有 cookie。

## 規則

- 只在 `https://maimaidx-eng.com` 和 `https://maimaidx.jp` 執行，其他網站只跳提示、不發請求。
- 一次抓一頁，不自動重試。上一個請求結束後至少等 2 秒才送下一個，取消、重新開始、關掉再執行也一樣。一頁最多等 60 秒。
- 7 頁都成功才有檔案。頁面裡沒有 `</html>` 就當成沒收完整，會停下來。
- 做好的檔案留在那個分頁的面板裡。再執行書籤不會重抓，畫面會寫是什麼時候抓的；要抓新的成績，先按「關閉」再執行。
- 抓取時請瀏覽器不要讓螢幕自動關掉（Wake Lock）。玩家自己關螢幕或切到別的 app 就擋不住，可能要重新開始。
- 不跟隨轉址。這幾頁登入中都直接回 200，所以只要被轉址就當成登入過期；回來的是登入頁或 `ERROR CODE` 頁也一樣。瀏覽器不讓程式看到轉去哪裡，所以分不出官網維護時的轉址，訊息裡有提到這個可能。
- 不讀寫 cookie 和網站儲存空間，不連第三方。
- `<input>` 的名稱含 `token`，或值超過 40 字元，就把值清空。成績頁每個譜面有一個 172 字元的 `idx`，看起來是加密過的，可能跟登入有關，app 也不讀，清掉後檔案還小很多。遊玩紀錄的 `idx` 是「編號,unix 秒」，很短，app 要用，會保留。
- 只處理 `<input>`，`<meta>`、網址、程式碼裡的 token 不會清。手上的國際版真實頁面沒有這些寫法；日版還沒用真實頁面確認。

## 長度限制

Android 的單行輸入欄最多 5000 字元，書籤更長會被無聲切掉。`build.mjs` 超過 4900 字元就不寫檔。主程式先壓縮再 base64，執行時用 `DecompressionStream` 解開，所以加功能大約只會多出一半的長度。

書籤被切斷或改到時：

- 壞在主程式：gzip 檢查碼對不上，會跳出「書籤不完整，請重新複製」。
- 切在最前面的載入程式裡（前 600 字元左右）：語法就不完整，點了沒反應，沒辦法提示。

`build.mjs` 只會去掉整行註解和行首空白。`src/` 裡每個敘述都要有分號，註解要自己一行；`loader.js` 的字串只能用雙引號。

## 其他限制

- 要從 Chrome 網址列輸入書籤名稱、點星號那一筆才會執行，從書籤清單點沒有作用。新分頁等 Chrome 自己的頁面也不能執行。
- 要支援 `navigator.share` 和 `DecompressionStream`。
- 玩家按下分享後，Chrome 有時不回報結果，所以按鈕鎖 3 秒就放開。
