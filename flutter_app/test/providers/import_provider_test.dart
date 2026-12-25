// 收到分享 → 讀檔 → 預覽 → 按匯入 → 資料庫 → userDataProvider（T14c）。
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_collection.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/import/import_writer.dart';
import 'package:mai_app/data/import/share_inbox.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/data/sync/sync_writer.dart';
import 'package:mai_app/providers/catalog_provider.dart';
import 'package:mai_app/providers/import_provider.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_records_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import '../support/app_overrides.dart';
import '../support/fake_share_inbox.dart';
import '../support/net_pages.dart';

/// 測試自己決定什麼時候抓完。
class _PlayerFetcher implements NetPlayerFetcher {
  @override
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  ) async => throw const NetFetchException(NetFetchErrorKind.parse);

  final Completer<NetPlayer> completer = Completer();
  int calls = 0;

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) {
    calls++;
    return completer.future;
  }
}

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'n', value: 'v')],
  loggedInAt: DateTime(2026, 12, 24),
);

void main() {
  final now = DateTime.utc(2026, 12, 24, 12);
  late AppDatabase db;
  late FakeShareInbox inbox;
  late _PlayerFetcher player;
  late Directory dir;

  /// 路徑 → 讀出來的結果。
  late Map<String, Future<ExportFile> Function()> files;

  setUp(() {
    db = openTestDatabase();
    inbox = FakeShareInbox();
    player = _PlayerFetcher();
    files = {};
    dir = Directory.systemTemp.createTempSync('mai_import_test');
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  /// 收件匣裡的一個檔案，讀的時候回 [read]。
  SharedFile shared(String name, Future<ExportFile> Function() read) {
    final path = '${dir.path}/$name';
    File(path).writeAsStringSync('x');
    files[path] = read;
    return SharedFile(path);
  }

  SharedFile good(String name, ExportFile file) =>
      shared(name, () async => file);

  ProviderContainer container({
    CatalogImporter? importer,
    PlayerImageStore? images,
  }) {
    final c = ProviderContainer(
      overrides: [
        ...testAppOverrides(db: db, importer: importer, images: images),
        shareInboxProvider.overrideWithValue(inbox),
        exportFileReaderProvider.overrideWithValue((path) => files[path]!()),
        importClockProvider.overrideWithValue(() => now),
        netPlayerFetcherProvider.overrideWithValue(player),
      ],
    );
    addTearDown(c.dispose);
    // 跟 app 一樣一直聽著
    c.listen(userDataProvider, (_, _) {});
    c.listen(importProvider, (_, _) {});
    return c;
  }

  /// 等到狀態是 [S]。
  Future<S> until<S extends ImportState>(
    ProviderContainer c, [
    bool Function(S)? test,
  ]) async {
    for (var i = 0; i < 500; i++) {
      final s = c.read(importProvider);
      if (s is S && (test?.call(s) ?? true)) return s;
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    fail('等不到 $S，現在是 ${c.read(importProvider).runtimeType}');
  }

  Future<void> settle() => Future.delayed(const Duration(milliseconds: 50));

  ImportNotifier notifier(ProviderContainer c) =>
      c.read(importProvider.notifier);

  test('匯入後更新圖片；玩家資料比較舊就不更新', () async {
    final store = FakePlayerImageStore();
    inbox.item = good('a', exportFile(exportedAt: now));
    final c = container(images: store);
    await until<ImportPreview>(c);
    expect(store.updated, isEmpty);
    await notifier(c).confirm();
    expect(store.updated.single.$1, NetRegion.intl);

    notifier(c).dismiss();
    inbox.put(
      good('b', exportFile(exportedAt: now.subtract(const Duration(days: 1)))),
    );
    await until<ImportPreview>(c);
    await notifier(c).confirm();
    expect(store.updated, hasLength(1));
  });

  test('冷啟動就有檔案：預覽，不自動寫；按匯入才寫，畫面資料跟著更新', () async {
    inbox.item = good('a', exportFile(exportedAt: now));
    final c = container();
    expect(c.read(importProvider), isNull);
    final preview = await until<ImportPreview>(c);
    expect(preview.file.player.name, 'テスト');
    expect((preview.stale, preview.writing), (false, false));
    // 讀完就刪，裡面有個資
    expect(dir.listSync(), isEmpty);

    await settle();
    expect(await db.recordsDao.hasBestRecords(NetRegion.intl), isFalse);
    expect((await readUserData(c)).hasRecords, isFalse);

    await notifier(c).confirm();
    final done = c.read(importProvider)! as ImportDone;
    expect(done.result.addedRecords, 1);
    final data = await readUserData(c);
    expect((data.region, data.player!.name), (NetRegion.intl, 'テスト'));
    expect(data.bestRecords.single.achievement, 100);
    expect(data.lastSync!.isAtSameMomentAs(now), isTrue);
    expect(c.read(importWritingProvider), isFalse);

    notifier(c).dismiss();
    expect(c.read(importProvider), isNull);
  });

  test('沒有檔案就一直是 null', () async {
    final c = container();
    await settle();
    expect(c.read(importProvider), isNull);
  });

  test('真的匯出檔、真的讀檔：從 fixture 一路到首頁的資料', () async {
    final path = '${dir.path}/real';
    File('test/fixtures/export_intl.txt').copySync(path);
    inbox.item = SharedFile(path);
    files[path] = () => readExportFile(path);
    final c = container();
    final preview = await until<ImportPreview>(c);
    expect(preview.file.playedCount, greaterThan(0));
    await notifier(c).confirm();
    final done = c.read(importProvider)! as ImportDone;
    expect(done.result.records!.savedCount, preview.file.playedCount);
    expect(done.result.plays.inserted, preview.file.plays.length);
    final data = await readUserData(c);
    expect(data.player!.officialRating, preview.file.player.rating);
    expect(dir.listSync(), isEmpty);
  });

  test('抓取時間比現在晚：用現在；超過 7 天才提醒', () async {
    inbox.item = good(
      'a',
      exportFile(exportedAt: now.add(const Duration(hours: 3))),
    );
    final c = container();
    expect((await until<ImportPreview>(c)).takenAt, now);

    inbox.put(
      good('b', exportFile(exportedAt: now.subtract(importStaleAfter))),
    );
    final week = await until<ImportPreview>(c, (s) => s.takenAt != now);
    expect(week.stale, isFalse);

    final old = now.subtract(importStaleAfter + const Duration(seconds: 1));
    inbox.put(good('c', exportFile(exportedAt: old)));
    expect(
      (await until<ImportPreview>(c, (s) => s.takenAt == old)).stale,
      isTrue,
    );
  });

  test('時間明顯比現在晚：標記時鐘不準；差幾分鐘不算', () async {
    inbox.item = good(
      'a',
      exportFile(exportedAt: now.add(importClockTolerance)),
    );
    final c = container();
    expect((await until<ImportPreview>(c)).clockAhead, isFalse);

    const second = Duration(seconds: 1);
    inbox.put(
      good('b', exportFile(exportedAt: now.add(importClockTolerance + second))),
    );
    final ahead = await until<ImportPreview>(c, (s) => s.clockAhead);
    expect(ahead.takenAt, now);
  });

  group('不能用的檔案', () {
    for (final kind in ExportFileErrorKind.values) {
      test('${kind.name}：顯示原因，檔案刪掉，資料庫不動', () async {
        inbox.item = shared('a', () async => throw ExportFileException(kind));
        final c = container();
        final failed = await until<ImportFailed>(c);
        expect(failed.message, ExportFileException(kind).message);
        expect(dir.listSync(), isEmpty);
        await notifier(c).confirm();
        expect(await db.userDao.playerProfile(NetRegion.intl), isNull);
      });
    }

    for (final (kind, text) in [
      (SharedErrorKind.notFile, '這不是 mai-app 的匯出檔'),
      (SharedErrorKind.tooBig, '檔案太大'),
      (SharedErrorKind.readFailed, '讀不到分享過來的檔案'),
    ]) {
      test('分享失敗（${kind.name}）也要有說明', () async {
        inbox.item = SharedError(kind);
        final failed = await until<ImportFailed>(container());
        expect(failed.message, contains(text));
      });
    }

    test('沒料到的例外不會當掉，也不顯示例外內容', () async {
      inbox.item = shared('a', () async => throw StateError('SECRET'));
      final failed = await until<ImportFailed>(container());
      expect(failed.message, isNot(contains('SECRET')));
      expect(failed.message, contains('讀取檔案時發生錯誤'));
    });
  });

  // 用 testWidgets 的假時間
  testWidgets('讀太久就停；晚到的結果丟掉', (tester) async {
    final read = Completer<ExportFile>();
    inbox.item = shared('a', () => read.future);
    final c = container();
    await tester.pump();
    expect(c.read(importProvider), isA<ImportReading>());
    await tester.pump(importReadTimeout);
    expect((c.read(importProvider)! as ImportFailed).message, contains('讀太久'));
    read.complete(exportFile(exportedAt: now));
    await tester.pump();
    expect(c.read(importProvider), isA<ImportFailed>());
  });

  group('又收到新檔', () {
    test('還在讀舊的：換成新的，舊的晚到也不理', () async {
      final slow = Completer<ExportFile>();
      inbox.item = shared('slow', () => slow.future);
      final c = container();
      await until<ImportReading>(c);

      inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
      expect((await until<ImportPreview>(c)).file.player.name, 'B');
      slow.complete(exportFile(exportedAt: now, name: 'SLOW'));
      await settle();
      expect((c.read(importProvider)! as ImportPreview).file.player.name, 'B');
      expect(dir.listSync(), isEmpty);
    });

    test('預覽、失敗、完成的畫面都換成新的', () async {
      final c = container();
      inbox.put(good('a', exportFile(exportedAt: now, name: 'A')));
      await until<ImportPreview>(c);
      inbox.put(const SharedError(SharedErrorKind.notFile));
      await until<ImportFailed>(c);
      inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
      await until<ImportPreview>(c);
      await notifier(c).confirm();
      expect(c.read(importProvider), isA<ImportDone>());
      inbox.put(good('c', exportFile(exportedAt: now, name: 'C')));
      final last = await until<ImportPreview>(c);
      expect((last.file.player.name, last.plan.savedPlayerName), ('C', 'B'));
    });

    test('寫入中：等寫完才換，只留最後一個，並說明前一個的結果', () async {
      final catalog = Completer<void>();
      inbox.item = good('a', exportFile(exportedAt: now, name: 'A'));
      final c = container(
        importer: (db) async {
          await catalog.future;
          return fixtureImporter()(db);
        },
      );
      await until<ImportPreview>(c);
      final confirm = notifier(c).confirm();
      expect(c.read(importWritingProvider), isTrue);
      // 寫入中不能關、再按也沒用
      notifier(c).dismiss();
      await notifier(c).confirm();

      inbox.put(good('b', exportFile(exportedAt: now, name: 'B')));
      await settle();
      inbox.put(good('c', exportFile(exportedAt: now, name: 'C')));
      await settle();
      final writing = c.read(importProvider)! as ImportPreview;
      expect((writing.writing, writing.file.player.name), (true, 'A'));

      catalog.complete();
      await confirm;
      final next = await until<ImportPreview>(c, (s) => !s.writing);
      expect(next.file.player.name, 'C');
      expect(next.previous, '前一個檔案已經匯入完成。');
      expect(next.plan.savedPlayerName, 'A');
      expect(dir.listSync(), isEmpty);
    });
  });

  for (final (name, finish) in <(String, void Function(Completer<ExportFile>))>[
    ('讀好', (c) => c.complete(exportFile(exportedAt: now))),
    (
      '壞檔',
      (c) => c.completeError(
        const ExportFileException(ExportFileErrorKind.damaged),
      ),
    ),
    ('其他錯誤', (c) => c.completeError(StateError('x'))),
  ]) {
    test('關掉後，還在讀的檔案不會再跳出來（晚到的是$name）', () async {
      final slow = Completer<ExportFile>();
      inbox.item = shared('slow', () => slow.future);
      final c = container();
      await until<ImportReading>(c);
      notifier(c).dismiss();
      finish(slow);
      await settle();
      expect(c.read(importProvider), isNull);
      expect(dir.listSync(), isEmpty);
    });
  }

  test('寫入失敗：回到預覽、說明原因，資料庫不動，可以再按', () async {
    inbox.item = good('a', exportFile(exportedAt: now));
    final c = container(
      importer: (db) async => const CatalogImportResult(
        status: CatalogImportStatus.failed,
        dataVersion: null,
      ),
    );
    await until<ImportPreview>(c);
    await notifier(c).confirm();
    final failed = c.read(importProvider)! as ImportPreview;
    expect(failed.writing, isFalse);
    expect(failed.error!.kind, SyncWriteErrorKind.noCatalog);
    expect(c.read(importWritingProvider), isFalse);
    expect(await db.userDao.playerProfile(NetRegion.intl), isNull);

    await fixtureImporter()(db);
    await notifier(c).confirm();
    expect(c.read(importProvider), isA<ImportDone>());
  });

  test('同步進行中不能匯入；同步完預覽的說明跟著更新', () async {
    inbox.item = good('a', exportFile(exportedAt: now));
    final c = container();
    final preview = await until<ImportPreview>(c);
    expect(preview.plan.player, FileAge.newer);
    c
        .read(netSessionProvider(NetRegion.intl).notifier)
        .loggedIn(_session(NetRegion.intl));
    final sync = c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
    expect(c.read(syncBusyProvider), isTrue);
    await notifier(c).confirm();
    expect(c.read(importProvider), same(preview));

    player.completer.complete(const NetPlayer(name: 'SYNC', rating: 1));
    await sync;
    // 同步存的是真的現在時間，跟檔案誰新不一定；這裡只看有沒有重讀
    final fresh = await until<ImportPreview>(
      c,
      (s) => s.plan.savedPlayerName == 'SYNC',
    );
    expect(fresh.file, same(preview.file));
    await notifier(c).confirm();
    expect(c.read(importProvider), isA<ImportDone>());
  });

  test('寫入中不能開始同步', () async {
    final catalog = Completer<void>();
    inbox.item = good('a', exportFile(exportedAt: now));
    final c = container(
      importer: (db) async {
        await catalog.future;
        return fixtureImporter()(db);
      },
    );
    await until<ImportPreview>(c);
    c
        .read(netSessionProvider(NetRegion.intl).notifier)
        .loggedIn(_session(NetRegion.intl));
    final confirm = notifier(c).confirm();
    await c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
    await c.read(netRecordsProvider(NetRegion.intl).notifier).fetch();
    expect(player.calls, 0);
    expect(c.read(netPlayerProvider(NetRegion.intl)), isNull);
    expect(c.read(netRecordsProvider(NetRegion.intl)), isNull);
    catalog.complete();
    await confirm;
    expect(c.read(netSessionProvider(NetRegion.intl)), isNotNull);
  });

  test('切到檔案的那一區並存起來；登入著另一區也不會登出', () async {
    inbox.item = good('a', exportFile(region: NetRegion.jp, exportedAt: now));
    final c = container();
    c
        .read(netSessionProvider(NetRegion.intl).notifier)
        .loggedIn(_session(NetRegion.intl));
    await until<ImportPreview>(c);
    // 日版先讀過（首頁兩張卡都會讀），匯入後要重讀
    final before = await c.read(regionUserDataProvider(NetRegion.jp).future);
    expect(before.hasRecords, isFalse);
    // 只是預覽，還沒動
    expect(c.read(netRegionProvider), NetRegion.intl);

    await notifier(c).confirm();
    expect(c.read(importProvider), isA<ImportDone>());
    expect(c.read(netSessionProvider(NetRegion.intl)), isNotNull);
    expect(c.read(netRegionProvider), NetRegion.jp);
    expect(await db.userDao.savedNetRegion(), NetRegion.jp);
    final data = await readUserData(c);
    expect((data.region, data.hasRecords), (NetRegion.jp, true));
  });

  test('舊檔：成績不會變差，只補遊玩紀錄', () async {
    inbox.item = good(
      'a',
      exportFile(
        exportedAt: now,
        records: [netRecord('Saika', achievement: 1005000)],
      ),
    );
    final c = container();
    await until<ImportPreview>(c);
    await notifier(c).confirm();

    final old = now.subtract(const Duration(days: 1));
    inbox.put(
      good(
        'b',
        exportFile(
          exportedAt: old,
          records: [netRecord('Saika', achievement: 900000)],
        ),
      ),
    );
    final preview = await until<ImportPreview>(c);
    expect(preview.plan.records, FileAge.older);
    await notifier(c).confirm();
    expect(c.read(importProvider), isA<ImportDone>());
    final data = await readUserData(c);
    expect(data.bestRecords.single.achievement, 100.5);
    expect(data.ratingSnapshots, hasLength(1));
  });
}
