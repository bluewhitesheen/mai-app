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
import 'play_stats_dao.dart';
import 'records_dao.dart';
import 'tables.dart';
import 'user_dao.dart';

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
    PlayDetails,
    RatingSnapshots,
    PlayerProfiles,
    ChartPlayStats,
    MusicDetailPages,
    AppSettings,
  ],
  daos: [CatalogDao, RecordsDao, UserDao, PlayStatsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: _schemaUpgrade,
  );
}

// 寫在 class 外面，避免 migration 步驟引用到「目前」的資料表定義
// （drift 文件 migrations/ 的建議）。
extension _Migrations on GeneratedDatabase {
  OnUpgrade get _schemaUpgrade => stepByStep(
    // v2：使用者資料分地區。v1 的 app 從來沒寫過這三張表，也看不出是哪一區的，
    // 所以整張重建、不搬舊資料；目錄資料（歌曲、譜面、版本）不動。
    // 包在交易裡：中途失敗就整步復原，下次開 app 再升級。
    from1To2: (m, schema) => transaction(() async {
      for (final table in ['best_records', 'plays', 'rating_snapshots']) {
        await m.deleteTable(table); // 索引會跟著刪掉
      }
      await m.createTable(schema.bestRecords);
      await m.createTable(schema.plays);
      await m.createTable(schema.ratingSnapshots);
      await m.createTable(schema.playerProfiles);
      await m.createTable(schema.appSettings);
      await m.createIndex(schema.bestRecordsChart);
      await m.createIndex(schema.bestRecordsRawTitle);
      await m.createIndex(schema.playsDedup);
      await m.createIndex(schema.playsChart);
      await m.createIndex(schema.playsPlayedAt);
      await m.createIndex(schema.ratingSnapshotsTakenAt);
    }),
    // v3：遊玩紀錄多記「刷新最佳達成率」。只加一欄（有預設值），所有資料都不動。
    from2To3: (m, schema) async {
      await m.addColumn(schema.plays, schema.plays.isNewBest);
    },
    // v4：遊玩次數（單曲頁）。只加兩張新表，所有資料都不動。
    // 包在交易裡：只建好一張就中斷的話，下次升級會因為表已經存在而失敗。
    from3To4: (m, schema) => transaction(() async {
      await m.createTable(schema.chartPlayStats);
      await m.createTable(schema.musicDetailPages);
    }),
    // v5：單次遊玩的判定數（新表），譜面多記物量（重新匯入目錄時會填）。
    from4To5: (m, schema) => transaction(() async {
      await m.createTable(schema.playDetails);
      await m.addColumn(schema.charts, schema.charts.notes);
    }),
  );
}
