/// drift 資料表定義。
///
/// 分兩類（`notes/T15_data_sources.md` §7）：
/// - **目錄資料**（`songs`、`charts`、`versions`、`catalog_meta`）：從我們的精簡格式
///   （`assets/catalog.json`，格式見 `flutter_app/README.md`「歌曲資料格式」）
///   匯入，可以整批換掉。
/// - **使用者資料**（`best_records`、`plays`、`play_details`、`rating_snapshots`、
///   `player_profiles`、`chart_play_stats`、`music_detail_pages`、`app_settings`）：
///   換目錄時不動。除了 `app_settings` 都有 `region`（`NetRegion.name`：`intl`／`jp`），
///   兩區是不同的帳號，資料不能混。
///
/// 兩邊之間不設外鍵（更不設連帶刪除），用文字的自然鍵
/// `(song_id, type, difficulty)` 關聯。`type`／`difficulty` 存精簡格式的代碼
/// （見 `lib/data/songs/catalog.dart` 的 `ChartTypeCode`／`DifficultyCode`），
/// 宴的類型和難度都用 `utage`。
///
/// 改了這個檔案要照 `flutter_app/README.md` 的「資料庫 migration」步驟做。
library;

import 'package:drift/drift.dart';

// ---------------------------------------------------------------- 目錄資料

/// 歌曲（精簡格式的 `songs`）
@DataClassName('DbSong')
@TableIndex(name: 'songs_title', columns: {#title})
@TableIndex(name: 'songs_image_name', columns: {#imageName})
class Songs extends Table {
  /// 發佈端產生的穩定 id：曲名；同名時最舊的那首用曲名、其他的用 `曲名（類別）`
  /// （例如 `Link` 和 `Link（niconico＆ボーカロイド）`）
  TextColumn get id => text()();

  /// 官方標題，原樣保留（不 trim）。不設 unique：`Link` 有兩首
  TextColumn get title => text()();
  TextColumn get artist => text()();

  /// 日文類別名稱
  TextColumn get category => text()();
  IntColumn get bpm => integer().nullable()();

  /// 封面檔名（sha256 + `.png`），一般歌曲不重複
  TextColumn get imageName => text()();

  /// 歌曲的版本（`versions.id`）
  IntColumn get versionId => integer().nullable()();
  TextColumn get releaseDate => text().nullable()();
  BoolColumn get isLocked => boolean().withDefault(const Constant(false))();

  /// 宴的歌
  BoolColumn get isUtage => boolean().withDefault(const Constant(false))();
  TextColumn get comment => text().nullable()();

  /// 新的目錄資料裡沒有這首歌。不刪掉，舊成績才找得到它
  BoolColumn get removed => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 譜面。日版、國際版各一組等級／定數／版本／是否可玩
@DataClassName('DbChart')
class Charts extends Table {
  TextColumn get songId => text()();

  /// `dx`／`std`／`utage`
  TextColumn get type => text()();

  /// `basic`…`remaster`／`utage`
  TextColumn get difficulty => text()();

  /// 日版顯示等級，例如 `13+`
  TextColumn get levelJp => text()();

  /// 日版定數；null 表示沒有真正的定數（上游只有等級）
  RealColumn get constantJp => real().nullable()();
  IntColumn get versionJpId => integer().nullable()();
  BoolColumn get inJp => boolean()();

  /// 國際版等級（發佈端已套用國際版覆寫，沒有覆寫就等於日版）
  TextColumn get levelIntl => text()();
  RealColumn get constantIntl => real().nullable()();
  IntColumn get versionIntlId => integer().nullable()();
  BoolColumn get inIntl => boolean()();

  /// 新曲枠（B15），匯入時依各地區的目前版本算好
  BoolColumn get isNewJp => boolean().withDefault(const Constant(false))();
  BoolColumn get isNewIntl => boolean().withDefault(const Constant(false))();

  /// 物量 `tap,hold,slide,touch,break`，例如 `312,45,173,0,2`；沒有資料是 null
  TextColumn get notes => text().nullable()();

  /// 新的目錄資料裡沒有這個譜面
  BoolColumn get removed => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {songId, type, difficulty};
}

/// 版本（精簡格式的 `versions`）
@DataClassName('DbVersion')
class Versions extends Table {
  /// 在 `versions` 陣列裡的位置（0 起算），越大越新
  IntColumn get id => integer()();
  TextColumn get name => text().unique()();
  TextColumn get abbr => text().nullable()();
  TextColumn get releaseDate => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// `catalog_meta.source` 的值
abstract final class CatalogSource {
  /// 內建在 app
  static const bundled = 'bundled';

  /// 線上更新下載的
  static const downloaded = 'downloaded';
}

/// 目前目錄資料的版本，只有一列（id = 1）
@DataClassName('DbCatalogMeta')
class CatalogMeta extends Table {
  // drift 文件的 check 寫法就是在 getter 裡引用自己
  // ignore: recursive_getters
  IntColumn get id => integer().check(id.equals(1))();

  /// 資料版本（精簡格式的 `dataVersion`，例如 `2026-12-11+0123456789ab`）。
  /// 只比對一不一樣，不比大小
  TextColumn get dataVersion => text()();

  /// 精簡格式的 `formatVersion`
  IntColumn get formatVersion => integer()();

  /// 上游資料日期（精簡格式的 `sourceDate`），給設定頁顯示
  TextColumn get sourceDate => text().nullable()();

  /// 歌曲資料來源（[CatalogSource]）
  TextColumn get source => text()();
  DateTimeColumn get importedAt => dateTime()();
  IntColumn get songCount => integer()();
  IntColumn get chartCount => integer()();
  IntColumn get currentVersionJpId => integer().nullable()();
  IntColumn get currentVersionIntlId => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ---------------------------------------------------------------- 使用者資料

/// 各譜面的最佳成績（官方成績清單頁）。
///
/// `song_id` 是 null 表示「未對應」：曲名對不到目錄，換資料後會再對一次。
/// 已對應的成績 `(region, song_id, type, difficulty)` 不重複（SQLite 的 unique 允許多個 NULL）。
@DataClassName('DbBestRecord')
@TableIndex(
  name: 'best_records_chart',
  columns: {#region, #songId, #type, #difficulty},
  unique: true,
)
@TableIndex(name: 'best_records_raw_title', columns: {#region, #rawTitle})
class BestRecords extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();
  TextColumn get songId => text().nullable()();
  TextColumn get type => text()();
  TextColumn get difficulty => text()();

  /// 達成率 ×10000，例如 100.5113% → 1005113
  IntColumn get achievement => integer()();
  IntColumn get dxScore => integer().nullable()();
  IntColumn get dxScoreMax => integer().nullable()();

  /// `fc`／`fcp`／`ap`／`app`，null 表示沒有（官方圖示 `music_icon_<代碼>.png`，T14 確認）
  TextColumn get fc => text().nullable()();

  /// `sync`／`fs`／`fsp`／`fdx`／`fdxp`，null 表示沒有（官方圖示 `music_icon_<代碼>.png`，T14 確認）
  TextColumn get fs => text().nullable()();

  // 同步當下頁面上的原始資訊，換資料後重新對應用
  /// 原始曲名，不 trim
  TextColumn get rawTitle => text()();
  TextColumn get rawCategory => text().nullable()();
  TextColumn get rawLevel => text().nullable()();

  /// 官方封面檔名（例如 `7cc92964b5148cca.png`），成績清單頁沒有
  TextColumn get rawImageName => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// 每一次遊玩（官方最近遊玩頁，T18）。
///
/// 去重複的鍵：`(region, played_at, track, raw_title, type, difficulty)`。
/// 時間精確到秒，所以同一分鐘的多首不會被當成同一筆。
/// 用原始曲名而不是 song_id，重新對應後鍵也不會變。
@DataClassName('DbPlay')
@TableIndex(
  name: 'plays_dedup',
  columns: {#region, #playedAt, #track, #rawTitle, #type, #difficulty},
  unique: true,
)
@TableIndex(
  name: 'plays_chart',
  columns: {#region, #songId, #type, #difficulty},
)
@TableIndex(name: 'plays_played_at', columns: {#region, #playedAt})
class Plays extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();

  /// 遊玩時間（官方清單頁 `idx` 裡的 unix 秒，頁面上顯示的只到分）。讀回來是
  /// 裝置時區。
  DateTimeColumn get playedAt => dateTime()();

  /// TRACK 01～04；頁面上拿不到時存 0
  IntColumn get track => integer().withDefault(const Constant(0))();
  TextColumn get songId => text().nullable()();
  TextColumn get type => text()();
  TextColumn get difficulty => text()();

  /// 達成率 ×10000
  IntColumn get achievement => integer()();
  IntColumn get dxScore => integer().nullable()();
  IntColumn get dxScoreMax => integer().nullable()();
  TextColumn get fc => text().nullable()();
  TextColumn get fs => text().nullable()();

  /// 這次刷新了這個譜面的最佳達成率（官方頁面達成率旁的 NEW RECORD，v3 加的）
  BoolColumn get isNewBest => boolean().withDefault(const Constant(false))();

  /// 遊玩當時的定數（可不填）。之後定數調整了，還能顯示當時的 rating
  RealColumn get constantAtPlay => real().nullable()();
  TextColumn get rawTitle => text()();
  TextColumn get rawCategory => text().nullable()();
  TextColumn get rawLevel => text().nullable()();

  /// 官方封面檔名；對同名歌用（`catalogImageName`）
  TextColumn get rawImageName => text().nullable()();
  DateTimeColumn get importedAt => dateTime()();
}

/// 一次遊玩的判定數（官方明細頁 `record/playlogDetail/`，T39）。
///
/// 官方只留最近 50 筆，所以同步時就抓。沒有列是還沒抓到（或已經抓不到了）。
@DataClassName('DbPlayDetail')
class PlayDetails extends Table {
  /// `plays.id`
  IntColumn get playId => integer()();

  /// 五種音符各一欄，存 `CP,P,GREAT,GOOD,MISS`，例如 `156,127,24,2,3`；
  /// 譜面沒有這種音符是 null
  TextColumn get tap => text().nullable()();
  TextColumn get hold => text().nullable()();
  TextColumn get slide => text().nullable()();
  TextColumn get touch => text().nullable()();
  TextColumn get breaks => text().nullable()();
  IntColumn get fast => integer().nullable()();
  IntColumn get late => integer().nullable()();
  IntColumn get maxCombo => integer().nullable()();
  IntColumn get maxComboTotal => integer().nullable()();

  /// 一個人玩的時候沒有
  IntColumn get maxSync => integer().nullable()();
  IntColumn get maxSyncTotal => integer().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {playId};
}

/// 每次同步後的 Rating 快照。換目錄時不回頭重算
@DataClassName('DbRatingSnapshot')
@TableIndex(name: 'rating_snapshots_taken_at', columns: {#region, #takenAt})
class RatingSnapshots extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();
  DateTimeColumn get takenAt => dateTime()();
  IntColumn get total => integer()();
  IntColumn get newTotal => integer()();
  IntColumn get oldTotal => integer()();

  /// 官方頁面顯示的 Rating（拿來核對，可不填）
  IntColumn get officialRating => integer().nullable()();

  /// 計算時用的目錄版本（`catalog_meta.data_version`）
  TextColumn get catalogDataVersion => text().nullable()();
}

/// 玩家卡用的玩家資料，每一區最多一列。
///
/// 只存畫面需要的欄位；好友代碼、cookie 之類的不存。
@DataClassName('DbPlayerProfile')
class PlayerProfiles extends Table {
  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();
  TextColumn get name => text()();

  /// 稱號，頁面上讀不到是 null
  TextColumn get title => text().nullable()();

  /// 官方頁面顯示的 Rating
  IntColumn get officialRating => integer()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {region};
}

/// 各譜面的遊玩次數和最後遊玩時間（官方單曲頁，T24c）。
///
/// 跟 [BestRecords] 分開，重新同步成績時才不會被蓋掉。官方只列出玩過的難度，所以沒有列
/// 就是沒玩過或還沒查詢，不存 0；是哪一種看 [MusicDetailPages.fetchedAt]。
@DataClassName('DbChartPlayStats')
class ChartPlayStats extends Table {
  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();
  TextColumn get songId => text()();
  TextColumn get type => text()();
  TextColumn get difficulty => text()();

  /// 官方的 PLAY COUNT。有成績也可能是 0（官方沒計到），實機看過
  IntColumn get playCount => integer()();

  /// 官方的最後遊玩時間，只到分；是整道結束的時間，比 [Plays.playedAt] 晚幾分鐘
  DateTimeColumn get lastPlayedAt => dateTime()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {region, songId, type, difficulty};
}

/// 官方單曲頁（一首歌的一種譜面一頁，包含全部難度）抓到哪裡了，用來決定下次先抓哪些
/// （`domain/play_stats.dart`）。沒有列就是還沒抓過。
@DataClassName('DbMusicDetailPage')
class MusicDetailPages extends Table {
  /// 哪一區的帳號（`NetRegion.name`）
  TextColumn get region => text()();
  TextColumn get songId => text()();
  TextColumn get type => text()();

  /// 上次讀成功的時間；null 是還沒成功過
  DateTimeColumn get fetchedAt => dateTime().nullable()();

  /// 上次讀成功之後，同步到的成績變過（又玩過了），要再抓一次
  BoolColumn get scoreChanged => boolean().withDefault(const Constant(false))();

  /// 上次跳過的時間：讀不懂，或官方清單裡沒有這首。讀成功就清掉
  DateTimeColumn get skippedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {region, songId, type};
}

/// app 設定，一個設定一列（鍵見 `user_dao.dart`）
@DataClassName('DbAppSetting')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
