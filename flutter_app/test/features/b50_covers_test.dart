// 產生 B50 圖片前等封面：都拿到、部分缺、壞掉、逾時、停用。不連外網。
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/ota/cover_store.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';
import 'package:mai_app/features/b50_image/b50_renderer.dart';

import '../support/b50_fixture.dart';
import '../support/ota_support.dart';

class _FakeClient extends OtaClient {
  _FakeClient(this.respond);

  final Future<Uint8List> Function(String name) respond;
  final names = <String>[];

  @override
  Future<Uint8List> getBytes(Uri url, {required int maxBytes}) {
    names.add(url.pathSegments.last);
    return respond(url.pathSegments.last);
  }
}

const _notFound = OtaException(OtaErrorKind.http, 'HTTP 404', statusCode: 404);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late _FakeClient client;
  final log = debugPrint;

  setUp(() {
    debugPrint = (_, {wrapWidth}) {};
    root = Directory.systemTemp.createTempSync('mai_b50_covers_test');
  });
  tearDown(() {
    debugPrint = log;
    client.close();
    root.deleteSync(recursive: true);
  });

  Future<CoverStore> store(
    Future<Uint8List> Function(String name) respond, {
    bool enabled = true,
  }) async {
    client = _FakeClient(respond);
    final store = CoverStore(client: client, openDirectory: () async => root);
    if (enabled) {
      await store.apply(
        OtaCovers(baseUrl: Uri.parse('https://a.example/covers/')),
      );
    }
    return store;
  }

  void disposeAll(Map<String, ui.Image> covers) {
    for (final image in covers.values) {
      image.dispose();
    }
  }

  final names = {for (var i = 0; i < 50; i++) b50CoverName(i)};

  test('50 張都等到', () async {
    final covers = await loadB50Covers(
      await store((_) async => sampleWebp()),
      names,
    );
    expect(covers.keys.toSet(), names);
    disposeAll(covers);
  });

  test('404、解不開的圖只缺那一張', () async {
    final missing = b50CoverName(3), broken = b50CoverName(4);
    final covers = await loadB50Covers(
      await store((name) async {
        if (name == missing) throw _notFound;
        if (name == broken) {
          // 檔頭檔尾都對，中間壞掉，CoverStore 看不出來
          final bytes = samplePng();
          return bytes..fillRange(12, bytes.length - 12, 0);
        }
        return samplePng();
      }),
      names,
    );
    expect(covers.keys.toSet(), names.difference({missing, broken}));
    disposeAll(covers);
  });

  test('逾時：用已經拿到的，不再下載排隊中的', () async {
    final stuck = Completer<Uint8List>();
    final slow = {b50CoverName(0), b50CoverName(1), b50CoverName(2)};
    // 一次下載 4 張，3 張卡住，剩下的還是下載得完
    final covers = await loadB50Covers(
      await store((n) async => slow.contains(n) ? stuck.future : sampleWebp()),
      names,
      timeout: const Duration(seconds: 2),
    );
    expect(covers.keys.toSet(), names.difference(slow));

    // 全部卡住：時間到就回來，沒輪到的不會再下載
    disposeAll(covers);
    stuck.complete(sampleWebp());
    final never = Completer<Uint8List>();
    for (final file in root.listSync()) {
      file.deleteSync();
    }
    final none = await loadB50Covers(
      await store((_) => never.future),
      names,
      timeout: const Duration(milliseconds: 50),
    );
    expect(none, isEmpty);
    final asked = client.names.length;
    expect(asked, 4);
    never.completeError(_notFound);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(client.names, hasLength(asked));
    // 逾時之後才回來的不會混進結果
    expect(none, isEmpty);
  });

  test('封面停用：馬上回來，不連線', () async {
    final covers = await loadB50Covers(
      await store((_) => Completer<Uint8List>().future, enabled: false),
      names,
      timeout: const Duration(days: 1),
    );
    expect(covers, isEmpty);
    expect(client.names, isEmpty);
  });
}
