// 封面下載與永久快取：圖檔檢查、存檔、共用下載、同時下載數、失敗後多久再試、停用時刪除。
// 用假的 client，或本機的 HttpServer，不連外網。
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/ota/cover_store.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';

import '../../support/ota_support.dart';

/// 每個要求都交給 [respond]
class _FakeClient extends OtaClient {
  _FakeClient(this.respond);

  Future<Uint8List> Function(Uri url) respond;
  final urls = <Uri>[];

  @override
  Future<Uint8List> getBytes(Uri url, {required int maxBytes}) {
    expect(maxBytes, otaMaxCoverBytes);
    urls.add(url);
    return respond(url);
  }
}

/// 暫存檔寫完後停在 [_finish]，讓測試在「還沒改名」時做事
class _SlowFile implements File {
  _SlowFile(this._real, this._written, this._finish);

  final File _real;
  final Completer<void> _written;
  final Future<void> _finish;

  @override
  String get path => _real.path;

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    await _real.writeAsBytes(bytes, mode: mode, flush: flush);
    _written.complete();
    await _finish;
    return this;
  }

  @override
  Future<File> rename(String newPath) => _real.rename(newPath);

  @override
  Future<bool> exists() => _real.exists();

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) =>
      _real.delete(recursive: recursive);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 第 [i] 張封面的檔名
String _name(int i) => '${'$i'.padLeft(64, '0')}.png';

OtaCovers _covers([String host = 'a.example']) =>
    OtaCovers(baseUrl: Uri.parse('https://$host/covers/'));

const _notFound = OtaException(OtaErrorKind.http, 'HTTP 404', statusCode: 404);
const _offline = OtaException(OtaErrorKind.network, 'offline');

void main() {
  late Directory root;
  late Directory dir;
  late _FakeClient client;
  late DateTime now;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mai_cover_test');
    dir = Directory('${root.path}/covers');
    client = _FakeClient((_) async => sampleWebp());
    now = DateTime(2026, 12, 24, 21);
    final original = debugPrint;
    debugPrint = (_, {wrapWidth}) {};
    addTearDown(() => debugPrint = original);
  });
  tearDown(() {
    client.close();
    root.deleteSync(recursive: true);
  });

  CoverStore newStore({OtaClient? using, int maxConcurrent = 4}) => CoverStore(
    client: using ?? client,
    openDirectory: () async => dir,
    now: () => now,
    maxConcurrent: maxConcurrent,
  );

  List<String> stored() => dir.existsSync()
      ? (dir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort())
      : [];

  /// 等到 [n] 個要求送出去
  Future<void> requested(int n) async {
    for (var i = 0; i < 200 && client.urls.length < n; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(client.urls, hasLength(n));
  }

  /// 給背景工作一點時間，確認沒有多做事
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  test('isCompleteCover：完整的 PNG、WebP 才行', () {
    final png = samplePng();
    final webp = sampleWebp();
    expect(isCompleteCover(png), isTrue);
    expect(isCompleteCover(webp), isTrue);
    for (final bad in [
      Uint8List(0),
      Uint8List.fromList('<!DOCTYPE html>'.codeUnits),
      Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, ...List.filled(40, 0)]),
      for (final whole in [png, webp])
        for (final length in [4, 8, 11, 12, whole.length - 1])
          Uint8List.sublistView(whole, 0, length),
    ]) {
      expect(isCompleteCover(bad), isFalse, reason: '$bad');
    }
  });

  group('下載與存檔', () {
    test('從伺服器抓 WebP 內容、.png 檔名、標成 image/png 的封面；第二次不連線', () async {
      final site = await FakeOtaSite.start();
      addTearDown(site.close);
      final http = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
      addTearDown(http.close);
      site.overrides['/covers/${_name(1)}'] = (r) {
        r.response
          ..headers.set('content-type', 'image/png')
          ..add(sampleWebp());
        return r.response.close();
      };
      final covers = OtaCovers(baseUrl: Uri.parse('${site.base}/covers/'));

      final first = newStore(using: http);
      unawaited(first.apply(covers));
      final file = (await first.fileOf(_name(1)))!;
      expect(file.path, endsWith('covers/${_name(1)}'));
      expect(file.readAsBytesSync(), sampleWebp());
      expect(stored(), [_name(1)]);

      expect(await first.fileOf(_name(1)), isNotNull);
      final restarted = newStore(using: http);
      unawaited(restarted.apply(covers));
      expect((await restarted.fileOf(_name(1)))!.path, file.path);
      expect(site.hits, ['/covers/${_name(1)}']);

      // 伺服器沒有的檔案
      expect(await restarted.fileOf(_name(2)), isNull);
      expect(stored(), [_name(1), '${_name(2)}.404']);
    });

    test('換 baseUrl：已下載的不重抓，新的用新網址', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      await store.fileOf(_name(1));
      unawaited(store.apply(_covers('b.example')));
      expect(await store.fileOf(_name(1)), isNotNull);
      expect(client.urls, hasLength(1));
      await store.fileOf(_name(2));
      expect(
        client.urls.last,
        Uri.parse('https://b.example/covers/${_name(2)}'),
      );
    });

    test('檔名不對、還沒有封面設定：不連線、不碰檔案', () async {
      final store = newStore();
      expect(await store.fileOf(_name(1)), isNull);
      unawaited(store.apply(_covers()));
      for (final bad in ['', 'a.png', '../${_name(1)}', '${_name(1)}\n']) {
        expect(await store.fileOf(bad), isNull, reason: bad);
      }
      expect(client.urls, isEmpty);
      expect(dir.existsSync(), isFalse);
    });

    test('啟動時清掉殘留的暫存檔，其他的留著', () async {
      dir.createSync();
      for (final name in ['${_name(1)}.tmp', _name(2), '${_name(3)}.404']) {
        File('${dir.path}/$name').writeAsStringSync('x');
      }
      await newStore().apply(_covers());
      expect(stored(), [_name(2), '${_name(3)}.404']);
    });

    test('拿不到存放位置：當作沒有封面，不連線', () async {
      final store = CoverStore(
        client: client,
        openDirectory: () async => throw const FileSystemException('x'),
      );
      await store.apply(_covers());
      expect(await store.fileOf(_name(1)), isNull);
      await store.apply(null);
      expect(client.urls, isEmpty);
    });

    test('存不了檔：回 null，先停一陣子不再下載', () async {
      File(dir.path).writeAsStringSync('資料夾的位置被檔案佔走');
      final store = newStore();
      unawaited(store.apply(_covers()));
      expect(await store.fileOf(_name(1)), isNull);
      expect(await store.fileOf(_name(2)), isNull);
      expect(client.urls, hasLength(1));
    });
  });

  group('寫檔途中', () {
    late Completer<void> written;
    late Completer<void> finish;

    /// 要第 1 張封面，等到暫存檔寫好、還沒改名
    Future<Future<File?>> startWriting(CoverStore store) async {
      written = Completer();
      finish = Completer();
      final file = IOOverrides.runZoned(
        () => store.fileOf(_name(1)),
        createFile: (path) {
          final real = Zone.root.run(() => File(path));
          return path.endsWith('.tmp')
              ? _SlowFile(real, written, finish.future)
              : real;
        },
      );
      await written.future.timeout(const Duration(seconds: 5));
      return file;
    }

    test('寫完才改成正式檔名', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      final file = await startWriting(store);
      expect(stored(), ['${_name(1)}.tmp']);
      finish.complete();
      expect((await file)!.readAsBytesSync(), sampleWebp());
      expect(stored(), [_name(1)]);
    });

    test('寫到一半失敗：回 null，暫存檔也刪掉', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      final file = await startWriting(store);
      finish.completeError(const FileSystemException('空間不夠'));
      expect(await file, isNull);
      expect(stored(), isEmpty);
    });

    test('停用：等寫完再刪，不會留下檔案', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      final file = await startWriting(store);
      var deleted = false;
      final deleting = store.apply(null).then((_) => deleted = true);
      await settle();
      expect(deleted, isFalse);
      finish.complete();
      expect(await file, isNull);
      await deleting;
      expect(dir.existsSync(), isFalse);
    });
  });

  test('同一張圖同時要：只下載一次', () async {
    final store = newStore();
    unawaited(store.apply(_covers()));
    final files = await Future.wait([
      for (var i = 0; i < 5; i++) store.fileOf(_name(1)),
    ]);
    expect(files, everyElement(isNotNull));
    expect(client.urls, hasLength(1));
  });

  test('限制同時下載數；排隊的後要先抓', () async {
    final pending = <String, Completer<Uint8List>>{};
    client.respond = (url) =>
        (pending[url.pathSegments.last] = Completer()).future;
    final store = newStore(maxConcurrent: 2);
    unawaited(store.apply(_covers()));
    final all = <Future<File?>>[];
    for (var i = 1; i <= 5; i++) {
      all.add(store.fileOf(_name(i)));
      await settle(); // 照順序排隊
    }
    expect(pending.keys, [_name(1), _name(2)]);

    pending[_name(1)]!.complete(sampleWebp());
    await requested(3);
    expect(pending.keys.last, _name(5));
    // 失敗也要讓出名額
    pending[_name(2)]!.completeError(_notFound);
    await requested(4);
    expect(pending.keys.last, _name(4));

    pending[_name(5)]!.complete(sampleWebp());
    await requested(5);
    pending[_name(4)]!.complete(sampleWebp());
    pending[_name(3)]!.complete(sampleWebp());
    final files = await Future.wait(all);
    expect([for (final f in files) f != null], [true, false, true, true, true]);
  });

  test('輪到時沒人要的跳過；同一張只要還有人要就抓；之後再要會重新排', () async {
    final first = Completer<Uint8List>();
    client.respond = (_) => first.future;
    final store = newStore(maxConcurrent: 1);
    unawaited(store.apply(_covers()));
    final running = store.fileOf(_name(1), isWanted: () => true);
    await requested(1);
    var wanted = true;
    final gone = store.fileOf(_name(2), isWanted: () => wanted);
    final shared = [
      store.fileOf(_name(3), isWanted: () => wanted),
      store.fileOf(_name(3), isWanted: () => true),
    ];
    await settle(); // 排進隊伍
    wanted = false;
    client.respond = (_) async => sampleWebp();
    first.complete(sampleWebp());
    expect(await running, isNotNull);
    expect(await gone, isNull);
    expect(await Future.wait(shared), everyElement(isNotNull));
    expect(client.urls, hasLength(2));

    wanted = true;
    expect(await store.fileOf(_name(2), isWanted: () => wanted), isNotNull);
  });

  test('storedFile：確認過在手機裡的不用等；停用後就沒有', () async {
    final store = newStore();
    unawaited(store.apply(_covers()));
    expect(store.storedFile(_name(1)), isNull);
    final file = await store.fileOf(_name(1));
    expect(store.storedFile(_name(1))!.path, file!.path);
    unawaited(store.apply(_covers('b.example')));
    expect(store.storedFile(_name(1)), isNotNull);
    final deleted = store.apply(null);
    expect(store.storedFile(_name(1)), isNull);
    await deleted;
  });

  test('換網址時還在下載的：立刻可以用新網址再要', () async {
    final slow = Completer<Uint8List>();
    client.respond = (_) => slow.future;
    final store = newStore();
    unawaited(store.apply(_covers()));
    final old = store.fileOf(_name(1));
    await requested(1);
    unawaited(store.apply(_covers('b.example')));
    client.respond = (_) async => sampleWebp();
    expect(await store.fileOf(_name(1)), isNotNull);
    expect(client.urls.last.host, 'b.example');
    slow.complete(sampleWebp());
    expect(await old, isNull);
    expect(stored(), [_name(1)]);
  });

  group('失敗後多久再試', () {
    /// 重開 app 再要一次，回傳有沒有連線
    Future<bool> asksAfterRestart([OtaCovers? covers]) async {
      final before = client.urls.length;
      final store = newStore();
      unawaited(store.apply(covers ?? _covers()));
      await store.fileOf(_name(1));
      return client.urls.length > before;
    }

    test('404 記 7 天，重開 app 也算；補上之後就有圖', () async {
      client.respond = (_) async => throw _notFound;
      expect(await asksAfterRestart(), isTrue);
      now = now.add(const Duration(days: 7, seconds: -1));
      expect(await asksAfterRestart(), isFalse);
      now = now.add(const Duration(seconds: 1));
      client.respond = (_) async => sampleWebp();
      expect(await asksAfterRestart(), isTrue);
      expect(stored(), [_name(1)]); // 404 的紀錄也清掉了
    });

    test('404 之後換網址、時鐘被往回調、紀錄壞掉：再問一次', () async {
      client.respond = (_) async => throw _notFound;
      expect(await asksAfterRestart(), isTrue);
      expect(await asksAfterRestart(_covers('b.example')), isTrue);
      expect(await asksAfterRestart(_covers('b.example')), isFalse);
      now = now.subtract(const Duration(days: 1));
      expect(await asksAfterRestart(_covers('b.example')), isTrue);
      File('${dir.path}/${_name(1)}.404')
          .writeAsBytesSync([0xff, 0xfe, 0x0a, 0x80]);
      expect(await asksAfterRestart(_covers('b.example')), isTrue);
    });

    test('404 不影響別張', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      client.respond = (_) async => throw _notFound;
      expect(await store.fileOf(_name(1)), isNull);
      client.respond = (_) async => sampleWebp();
      expect(await store.fileOf(_name(2)), isNotNull);
    });

    for (final (what, error) in [
      ('斷線', _offline),
      (
        '429',
        const OtaException(OtaErrorKind.http, 'HTTP 429', statusCode: 429),
      ),
    ]) {
      test('$what：全部先停 1 分鐘，同一張停 10 分鐘；不留紀錄在手機', () async {
        final store = newStore();
        unawaited(store.apply(_covers()));
        client.respond = (_) async => throw error;
        expect(await store.fileOf(_name(1)), isNull);
        client.respond = (_) async => sampleWebp();
        expect(await store.fileOf(_name(1)), isNull);
        expect(await store.fileOf(_name(2)), isNull);
        expect(client.urls, hasLength(1));
        expect(stored(), isEmpty);

        now = now.add(coverPauseFor);
        expect(await store.fileOf(_name(1)), isNull);
        expect(await store.fileOf(_name(2)), isNotNull);
        now = now.add(coverRetryAfter);
        expect(await store.fileOf(_name(1)), isNotNull);
      });
    }

    test('斷線時還在排隊的也不送出', () async {
      final first = Completer<Uint8List>();
      client.respond = (_) => first.future;
      final store = newStore(maxConcurrent: 1);
      unawaited(store.apply(_covers()));
      final all = [for (var i = 1; i <= 3; i++) store.fileOf(_name(i))];
      await requested(1);
      await settle(); // 其他的排進隊伍
      first.completeError(_offline);
      expect(await Future.wait(all), everyElement(isNull));
      expect(client.urls, hasLength(1));
    });

    test('不是圖或不完整：不存，只停這一張', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      final webp = sampleWebp();
      client.respond = (_) async =>
          Uint8List.sublistView(webp, 0, webp.length - 1);
      expect(await store.fileOf(_name(1)), isNull);
      expect(stored(), isEmpty);
      client.respond = (_) async => webp;
      expect(await store.fileOf(_name(1)), isNull);
      expect(await store.fileOf(_name(2)), isNotNull);
    });

    test('換網址後立刻可以再試；舊網址晚到的失敗不算數', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      client.respond = (_) async => throw _offline;
      expect(await store.fileOf(_name(1)), isNull);

      final late = Completer<Uint8List>();
      now = now.add(coverPauseFor);
      client.respond = (_) => late.future;
      final old = store.fileOf(_name(2));
      await requested(2);
      unawaited(store.apply(_covers('b.example')));
      late.completeError(_offline);
      expect(await old, isNull);

      client.respond = (_) async => sampleWebp();
      expect(await store.fileOf(_name(1)), isNotNull);
      expect(await store.fileOf(_name(2)), isNotNull);
    });
  });

  group('停用（covers 是 null）', () {
    test('刪掉全部封面，之後不連線；重新啟用後再抓', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      await store.fileOf(_name(1));
      expect(stored(), [_name(1)]);

      final deleted = store.apply(null);
      expect(await store.fileOf(_name(1)), isNull); // 立刻生效
      await deleted;
      expect(dir.existsSync(), isFalse);
      expect(await store.fileOf(_name(1)), isNull);
      expect(client.urls, hasLength(1));

      unawaited(store.apply(_covers()));
      expect(await store.fileOf(_name(1)), isNotNull);
      expect(client.urls, hasLength(2));
    });

    test('停用後馬上又啟用：等刪完才看檔案，不會回傳已經刪掉的', () async {
      final store = newStore();
      unawaited(store.apply(_covers()));
      await store.fileOf(_name(1));
      unawaited(store.apply(null));
      unawaited(store.apply(_covers()));
      final file = await store.fileOf(_name(1));
      expect(file!.existsSync(), isTrue);
      expect(client.urls, hasLength(2));
    });

    test('下載中、排隊中的都取消，不會再寫檔；重新啟用時不受影響', () async {
      final slow = Completer<Uint8List>();
      client.respond = (_) => slow.future;
      final store = newStore(maxConcurrent: 1);
      unawaited(store.apply(_covers()));
      final running = store.fileOf(_name(1));
      await requested(1);
      final queued = store.fileOf(_name(2));
      await settle();

      await store.apply(null);
      slow.complete(sampleWebp());
      expect(await running, isNull);
      expect(await queued, isNull);
      expect(client.urls, hasLength(1));
      expect(stored(), isEmpty);

      unawaited(store.apply(_covers()));
      expect(await store.fileOf(_name(1)), isNotNull);
    });

    for (final (what, error) in [('404', _notFound), ('斷線', _offline)]) {
      test('停用後馬上又啟用：舊的下載晚到的$what不算數，舊的排隊不送出', () async {
        final slow = Completer<Uint8List>();
        client.respond = (_) => slow.future;
        final store = newStore(maxConcurrent: 1);
        unawaited(store.apply(_covers()));
        final running = store.fileOf(_name(1));
        await requested(1);
        final queued = store.fileOf(_name(2));
        await settle();

        unawaited(store.apply(null));
        unawaited(store.apply(_covers()));
        client.respond = (_) async => sampleWebp();
        slow.completeError(error);
        expect(await running, isNull);
        expect(await queued, isNull);
        expect(client.urls, hasLength(1));
        expect(stored(), isEmpty);
        expect(await store.fileOf(_name(1)), isNotNull);
      });
    }
  });

  test('兩份 Android 備份規則都排除封面資料夾', () {
    const exclude = '<exclude domain="file" path="$coverDirectoryName/" />';
    int count(String name) => exclude
        .allMatches(
          File('android/app/src/main/res/xml/$name').readAsStringSync(),
        )
        .length;
    expect(count('backup_rules.xml'), 1);
    expect(count('data_extraction_rules.xml'), 2); // 雲端備份、換機傳輸
  });
}
