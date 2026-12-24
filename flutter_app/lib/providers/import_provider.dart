import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/import/export_file.dart';
import '../data/import/import_writer.dart';
import '../data/import/share_inbox.dart';
import '../data/net/net_regions.dart';
import '../data/sync/sync_writer.dart';
import 'catalog_provider.dart';
import 'database_provider.dart';
import 'net_dump_provider.dart';
import 'net_player_provider.dart';
import 'net_records_provider.dart';
import 'net_region_provider.dart';
import 'net_session_provider.dart';
import 'net_sync_provider.dart';
import 'user_data_provider.dart';

/// 收別的 app 分享進來的檔案、打開官網（widget 測試換成假的）。
final shareInboxProvider = Provider<ShareInbox>(
  (ref) => MethodChannelShareInbox(),
);

/// 讀匯出檔的做法。正式的會開 isolate，widget 測試的假時間等不到，要換掉。
typedef ExportFileReader = Future<ExportFile> Function(String path);

final exportFileReaderProvider = Provider<ExportFileReader>(
  (ref) => readExportFile,
);

/// 匯入時的「現在」（測試可以固定）。
final importClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// 匯出書籤的內容，教學頁複製到剪貼簿用。
final bookmarkletProvider = FutureProvider<String>(
  (ref) async => (await rootBundle.loadString('assets/bookmarklet.txt')).trim(),
  retry: (_, _) => null,
);

/// app 內的同步正在跑（整個同步流程、其中一段、診斷版存頁面）。這時候不能匯入。
final syncBusyProvider = Provider<bool>(
  (ref) =>
      ref.watch(netSyncProvider) ||
      ref.watch(netPlayerProvider.select((s) => s?.isLoading ?? false)) ||
      ref.watch(netRecordsProvider.select((s) => s?.running ?? false)) ||
      ref.watch(netDumpProvider.select((s) => s?.running ?? false)),
);

/// 匯入正在寫資料庫。這時候不能開始同步。
///
/// 跟 [importProvider] 分開，因為 [importProvider] 會聽 [syncBusyProvider]，同步的
/// provider 反過來讀它就變成循環。
final importWritingProvider = NotifierProvider<ImportWritingNotifier, bool>(
  ImportWritingNotifier.new,
);

class ImportWritingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

/// 讀檔最多等多久。推估正常的幾秒內就好；故意做壞的檔案可能會讓 HTML parser 跑很久。
const Duration importReadTimeout = Duration(seconds: 60);

/// 檔案比現在早這麼久就提醒。
const Duration importStaleAfter = Duration(days: 7);

/// 檔案時間比現在晚這麼多以內，當成一般的時鐘誤差，不提醒。
const Duration importClockTolerance = Duration(minutes: 5);

/// 匯入頁的狀態。
@immutable
sealed class ImportState {
  const ImportState({this.previous});

  /// 寫入中又收到新檔時，前一個檔案的結果；沒有就是 null。
  final String? previous;
}

/// 正在讀檔。
final class ImportReading extends ImportState {
  const ImportReading({super.previous});
}

/// 檔案不能用。
final class ImportFailed extends ImportState {
  const ImportFailed(this.message, {super.previous});

  final String message;
}

/// 讀好了，等玩家確認；[writing] 是已經按下「匯入」、正在寫。
final class ImportPreview extends ImportState {
  const ImportPreview({
    required this.file,
    required this.takenAt,
    required this.plan,
    required this.stale,
    this.clockAhead = false,
    this.writing = false,
    this.error,
    super.previous,
  });

  final ExportFile file;

  /// 檔案的抓取時間；檔案寫的比現在晚就是現在。
  final DateTime takenAt;
  final ImportPlan plan;

  /// 檔案超過 [importStaleAfter]。
  final bool stale;

  /// 檔案的時間比現在晚超過 [importClockTolerance]，時鐘不準，所以 [plan] 判斷的
  /// 新舊不可靠：[takenAt] 是現在，同一個檔案每次都會算成比較新。
  final bool clockAhead;
  final bool writing;

  /// 上一次按「匯入」沒寫進去的原因；資料庫維持原狀，可以再按。
  final SyncWriteException? error;

  ImportPreview _with({
    ImportPlan? plan,
    bool writing = false,
    SyncWriteException? error,
  }) => ImportPreview(
    file: file,
    takenAt: takenAt,
    plan: plan ?? this.plan,
    stale: stale,
    clockAhead: clockAhead,
    writing: writing,
    error: error,
    previous: previous,
  );
}

/// 寫好了。
final class ImportDone extends ImportState {
  const ImportDone(this.result, {this.loggedOut});

  final ImportResult result;

  /// 為了切換伺服器而清除的 app 內登入是哪一區；沒清除是 null。
  final NetRegion? loggedOut;
}

/// 匯入分享進來的成績檔：null 是沒有檔案。`MaiApp` 一啟動就 listen，變成不是 null
/// 就打開匯入頁；匯入頁關掉時呼叫 [ImportNotifier.dismiss] 回到 null。
///
/// 玩家按下「匯入」（[ImportNotifier.confirm]）才寫資料庫。
final importProvider = NotifierProvider<ImportNotifier, ImportState?>(
  ImportNotifier.new,
);

class ImportNotifier extends Notifier<ImportState?> {
  /// 每次換檔案或關掉就加一，舊檔案晚到的結果用它認出來丟掉。
  int _turn = 0;

  /// 寫入中收到的，等寫完再處理；只留最後一個。
  SharedItem? _next;

  bool get _writing => switch (state) {
    ImportPreview(:final writing) => writing,
    _ => false,
  };

  @override
  ImportState? build() {
    final inbox = ref.watch(shareInboxProvider);
    // 先聽再取，app 可能就是被分享打開的。
    final arrivals = inbox.arrivals.listen((_) => _take(inbox));
    ref.onDispose(arrivals.cancel);
    ref.listen(syncBusyProvider, (_, busy) {
      if (!busy) _refreshPlan();
    });
    _take(inbox);
    return null;
  }

  Future<void> _take(ShareInbox inbox) async {
    final item = await inbox.take();
    if (item == null) return;
    if (!ref.mounted) return _delete(item);
    _receive(item);
  }

  void _receive(SharedItem item, {String? previous}) {
    if (_writing) {
      if (_next case final replaced?) _delete(replaced);
      _next = item;
      return;
    }
    switch (item) {
      case SharedFile():
        _read(item, previous);
      case SharedError(:final kind):
        _turn++;
        debugPrint('[import] shared: ${kind.name}');
        state = ImportFailed(switch (kind) {
          SharedErrorKind.notFile => const ExportFileException(
            ExportFileErrorKind.notExport,
          ).message,
          SharedErrorKind.tooBig => const ExportFileException(
            ExportFileErrorKind.tooBig,
          ).message,
          SharedErrorKind.readFailed =>
            '讀不到分享過來的檔案。請回 Chrome 再按一次「傳到 mai-app」。',
        }, previous: previous);
    }
  }

  Future<void> _read(SharedFile item, String? previous) async {
    final turn = ++_turn;
    state = ImportReading(previous: previous);
    ImportState next;
    try {
      final file = await ref
          .read(exportFileReaderProvider)(item.path)
          .timeout(importReadTimeout);
      if (!ref.mounted || turn != _turn) return;
      final now = ref.read(importClockProvider)();
      final takenAt = file.exportedAt.isAfter(now) ? now : file.exportedAt;
      next = ImportPreview(
        file: file,
        takenAt: takenAt,
        plan: await planImport(
          ref.read(appDatabaseProvider),
          file,
          takenAt: takenAt,
        ),
        stale: now.difference(takenAt) > importStaleAfter,
        clockAhead: file.exportedAt.difference(now) > importClockTolerance,
        previous: previous,
      );
    } on ExportFileException catch (e) {
      debugPrint('[import] not usable: $e');
      next = ImportFailed(e.message, previous: previous);
    } on TimeoutException {
      debugPrint('[import] read timed out');
      next = ImportFailed(
        '這個檔案讀太久了，已經停止。請回 Chrome 重新匯出一次。',
        previous: previous,
      );
    } catch (e) {
      // 資料庫的例外可能帶內容，log 只印型別。
      debugPrint('[import] failed: ${e.runtimeType}');
      next = ImportFailed(
        '讀取檔案時發生錯誤。請回 Chrome 再按一次「傳到 mai-app」。',
        previous: previous,
      );
    } finally {
      _delete(item);
    }
    if (!ref.mounted || turn != _turn) return;
    state = next;
  }

  /// 預覽開著時同步剛跑完：檔案可能從比較新變成比較舊，說明要跟著改。
  Future<void> _refreshPlan() async {
    final shown = state;
    if (shown is! ImportPreview || shown.writing) return;
    try {
      final plan = await planImport(
        ref.read(appDatabaseProvider),
        shown.file,
        takenAt: shown.takenAt,
      );
      if (!ref.mounted || !identical(state, shown)) return;
      state = shown._with(plan: plan, error: shown.error);
    } catch (e) {
      // 只影響說明；寫入時會再判斷一次。
      debugPrint('[import] refresh failed: ${e.runtimeType}');
    }
  }

  /// 玩家按下「匯入」。不在預覽、正在寫、或同步正在跑就什麼都不做。
  Future<void> confirm() async {
    final shown = state;
    if (shown is! ImportPreview || shown.writing) return;
    if (ref.read(syncBusyProvider)) return;
    final db = ref.read(appDatabaseProvider);
    final writing = ref.read(importWritingProvider.notifier);
    writing.set(true);
    state = shown._with(writing: true);

    ImportState next;
    String outcome;
    try {
      await ref.read(catalogImportProvider.future);
      final result = await writeExportFile(
        db,
        shown.file,
        takenAt: shown.takenAt,
      );
      debugPrint(
        '[import] saved: records ${result.records?.savedCount ?? 'skipped'}, '
        'plays ${result.plays.inserted} new of ${result.plays.total}',
      );
      if (!ref.mounted) return;
      final loggedOut = await _showRegion(result.region);
      if (!ref.mounted) return;
      ref.invalidate(userDataProvider);
      next = ImportDone(result, loggedOut: loggedOut);
      outcome = '前一個檔案已經匯入完成。';
    } on SyncWriteException catch (e) {
      debugPrint('[import] not saved: $e');
      next = shown._with(error: e);
      outcome = '前一個檔案沒有匯入：${e.message}';
    } catch (e) {
      // 上面照理只會丟 SyncWriteException；保險起見不要停在「匯入中」。
      debugPrint('[import] not saved: ${e.runtimeType}');
      const error = SyncWriteException(SyncWriteErrorKind.database);
      next = shown._with(error: error);
      outcome = '前一個檔案沒有匯入：${error.message}';
    }
    if (!ref.mounted) return;
    writing.set(false);
    state = next;
    if (_next case final item?) {
      _next = null;
      _receive(item, previous: outcome);
    }
  }

  /// 把目前的伺服器切到 [region]，首頁才會顯示剛匯入的資料。app 內登入著另一區時，
  /// 伺服器跟著登入走，切不過去，所以先清除登入。回傳清除的是哪一區。
  Future<NetRegion?> _showRegion(NetRegion region) async {
    final session = ref.read(netSessionProvider)?.region;
    final other = session == null || session == region ? null : session;
    if (other != null) ref.read(netSessionProvider.notifier).clear();
    await ref.read(netRegionProvider.notifier).select(region);
    return other;
  }

  /// 匯入頁關掉了：忘掉這個檔案。正在寫的時候不能關。
  void dismiss() {
    if (!ref.mounted || _writing) return;
    _turn++;
    state = null;
  }

  /// 收件匣的檔案有個資，用完就刪。刪不掉的下次啟動時原生端會清。
  void _delete(SharedItem item) {
    if (item is! SharedFile) return;
    try {
      File(item.path).deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('[import] cannot delete: ${e.runtimeType}');
    }
  }
}
