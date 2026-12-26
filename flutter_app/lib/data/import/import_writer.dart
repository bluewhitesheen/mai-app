/// 把匯出檔（[ExportFile]）寫進資料庫（T14c）。寫入本身用 app 內同步的那三個
/// 函式（`data/sync/sync_writer.dart`），這裡只決定哪些要寫，並包成一個交易。
///
/// 匯出檔可能比 app 裡的資料舊，但 [writeSyncedRecords]、[writeSyncedPlayer]
/// 不比新舊、直接蓋掉，舊檔會讓成績變差。所以檔案比較舊的部分不寫；遊玩紀錄只會
/// 補沒存過的，舊檔也安全，一律寫。
library;

import '../db/app_database.dart';
import '../net/net_regions.dart';
import '../sync/sync_writer.dart';
import 'export_file.dart';

/// 檔案跟 app 裡同一種資料比，是新是舊。
enum FileAge {
  /// 檔案比較新，或 app 裡還沒有。
  newer,

  /// 同一個時間，也就是這個檔案匯入過了。
  same,

  /// 檔案比較舊。
  older,
}

/// 匯入前，這一區在 app 裡有什麼、檔案的哪些部分會寫進去。
class ImportPlan {
  const ImportPlan({
    required this.records,
    required this.player,
    this.lastSync,
    this.savedPlayerName,
  });

  /// 成績。[FileAge.newer] 才會寫（連同 Rating 快照）；一樣新的再寫一次，只會多一筆
  /// 重複的快照。
  final FileAge records;

  /// 玩家資料。[FileAge.newer] 才會寫。
  final FileAge player;

  /// 這一區上次存成績的時間；沒存過是 null。
  final DateTime? lastSync;

  /// 這一區現在存的玩家名稱；沒存過是 null。
  final String? savedPlayerName;

  bool get writesRecords => records == FileAge.newer;
  bool get writesPlayer => player == FileAge.newer;
}

/// 匯入完成的結果。
class ImportResult {
  const ImportResult({
    required this.region,
    required this.plan,
    required this.plays,
    required this.officialRating,
    this.records,
    this.addedRecords = 0,
    this.updatedRecords = 0,
  });

  final NetRegion region;

  /// 寫入當下決定的，可能跟預覽時不同。
  final ImportPlan plan;

  /// 成績的寫入結果；沒寫是 null。
  final SyncWriteResult? records;

  /// app 裡本來沒有的成績筆數。
  final int addedRecords;

  /// 本來就有、這次內容有變的成績筆數。
  final int updatedRecords;

  final SyncPlaysResult plays;

  /// 檔案裡的官方 Rating。
  final int officialRating;
}

/// 看 [file] 的哪些部分要寫。[takenAt] 是檔案的抓取時間（不能比現在晚）。
Future<ImportPlan> planImport(
  AppDatabase db,
  ExportFile file, {
  required DateTime takenAt,
}) async {
  final snapshots = await db.recordsDao.latestSnapshots(file.region, 1);
  final profile = await db.userDao.playerProfile(file.region);
  final lastSync = snapshots.firstOrNull?.takenAt;
  return ImportPlan(
    records: _ageOf(takenAt, lastSync),
    player: _ageOf(takenAt, profile?.fetchedAt),
    lastSync: lastSync,
    savedPlayerName: profile?.name,
  );
}

/// 資料庫的時間只存到秒，所以都取到秒再比。
FileAge _ageOf(DateTime takenAt, DateTime? saved) {
  if (saved == null) return FileAge.newer;
  int seconds(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
  return switch (seconds(takenAt).compareTo(seconds(saved))) {
    > 0 => FileAge.newer,
    0 => FileAge.same,
    _ => FileAge.older,
  };
}

/// 寫入 [file]，全部在一個交易裡：任何一步失敗就整個復原，丟
/// [SyncWriteException]。寫完由呼叫端 invalidate
/// 那一區的 `regionUserDataProvider`。
///
/// 呼叫前歌曲資料要已經匯入。要寫哪些在交易裡重新判斷，不沿用預覽時的
/// [planImport]，這樣預覽之後才同步的成績也不會被舊檔蓋掉。
Future<ImportResult> writeExportFile(
  AppDatabase db,
  ExportFile file, {
  required DateTime takenAt,
}) async {
  final region = file.region;
  try {
    return await db.transaction(() async {
      final plan = await planImport(db, file, takenAt: takenAt);
      if (plan.writesPlayer) {
        await writeSyncedPlayer(
          db,
          region: region,
          player: file.player,
          fetchedAt: takenAt,
        );
      }
      SyncWriteResult? records;
      var added = 0;
      var updated = 0;
      if (plan.writesRecords) {
        // 成績換成檔案裡的了，下次同步不能只看遊玩紀錄就跳過。
        await db.userDao.saveSyncedPlaylog(region, null);
        final before = await _records(db, region);
        records = await writeSyncedRecords(
          db,
          region: region,
          pages: file.pages,
          syncedAt: takenAt,
          officialRating: file.player.rating,
        );
        final after = await _records(db, region);
        for (final MapEntry(:key, :value) in after.entries) {
          final old = before[key];
          if (old == null) {
            added++;
          } else if (old != value) {
            updated++;
          }
        }
      }
      return ImportResult(
        region: region,
        plan: plan,
        records: records,
        addedRecords: added,
        updatedRecords: updated,
        plays: await writeSyncedPlays(
          db,
          region: region,
          plays: file.plays,
          syncedAt: takenAt,
        ),
        officialRating: file.player.rating,
      );
    });
  } on SyncWriteException {
    rethrow;
  } catch (_) {
    // 資料庫的例外會帶 SQL 參數（玩家名稱、成績），不往外丟。
    throw const SyncWriteException(SyncWriteErrorKind.database);
  }
}

/// 頁面上的譜面（曲名、類別、類型、難度）→ 成績內容。不用資料庫的 id 或 song_id
/// 對，因為原本對不到歌曲、這次對到的，那一列會換掉。
Future<Map<(String, String?, String, String), (int, int?, String?, String?)>>
_records(AppDatabase db, NetRegion region) async => {
  for (final row in await db.recordsDao.bestRecordsWithCharts(region))
    if (row.record case final r)
      (r.rawTitle, r.rawCategory, r.type, r.difficulty): (
        r.achievement,
        r.dxScore,
        r.fc,
        r.fs,
      ),
};
