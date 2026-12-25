// 封面下載：只抓需要的、一次一張、抓過不重抓、失敗就收手。
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/songs/song_matcher.dart';

import '../../support/catalog_fixture.dart';

String _official(int i) => '$i'.padLeft(16, '0');
String _name(int i) => catalogImageName('${_official(i)}.png')!;

void main() {
  late Directory dir;
  late List<String> requested;
  late List<Duration> waits;
  late DateTime now;
  late Future<Uint8List> Function(Uri uri) respond;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('mai_covers');
    requested = [];
    waits = [];
    now = DateTime(2026);
    respond = (_) async => Uint8List.fromList([1, 2, 3]);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  FileCoverStore open({Future<void> Function(Duration)? wait}) =>
      FileCoverStore(
        cacheDirectory: () async => dir,
        loadNames: () async => [
          for (var i = 0; i < 8; i++) _official(i),
          '${_official(9)} jp',
          '',
        ].join('\n'),
        download: (_, uri) {
          requested.add('$uri');
          return respond(uri);
        },
        wait: wait ?? (d) async => waits.add(d),
        now: () => now,
      );

  test('下載官方封面，抓過就不再抓，重開 app 也還在', () async {
    var store = open();
    expect(store.cached(_name(1)), isNull);
    final file = await store.request(_name(1)).file;
    expect(file!.readAsBytesSync(), [1, 2, 3]);
    expect(requested, [
      'https://maimaidx-eng.com/maimai-mobile/img/Music/${_official(1)}.png',
    ]);
    expect(waits, [coverInterval]);
    expect(store.cached(_name(1))!.path, file.path);
    await store.request(_name(1)).file;

    store = open();
    expect(await store.request(_name(1)).file, isNotNull);
    expect(requested, hasLength(1));
  });

  test('只有日版有的從日版抓；不認得的檔名不抓', () async {
    final store = open();
    await store.request(_name(9)).file;
    expect(Uri.parse(requested.single).host, NetRegion.jp.host);
    expect(await store.request('unknown.png').file, isNull);
    expect(requested, hasLength(1));
  });

  test('一次一張；同一張同時要兩次只抓一次；等的時候取消就不抓', () async {
    final gates = <Completer<void>>[];
    final store = open(
      wait: (_) {
        final gate = Completer<void>();
        gates.add(gate);
        return gate.future;
      },
    );
    final a = store.request(_name(1));
    final a2 = store.request(_name(1));
    final b = store.request(_name(2));
    final c = store.request(_name(3));
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));
    await settle();
    expect(gates, hasLength(1));
    b.cancel();
    gates[0].complete();
    expect(await a.file, isNotNull);
    expect(await a2.file, isNotNull);
    expect(await b.file, isNull);
    await settle();
    expect(gates, hasLength(2));
    c.cancel();
    gates[1].complete();
    await settle();
    expect(requested, hasLength(1));
  });

  test('官網沒有的不再問；連續失敗三張就停一分鐘', () async {
    final store = open();
    respond = (_) => Future.error(const HttpException('status 404'));
    expect(await store.request(_name(1)).file, isNull);
    expect(await store.request(_name(1)).file, isNull);
    expect(requested, hasLength(1));

    respond = (_) => Future.error(const SocketException('x'));
    await store.request(_name(2)).file;
    await store.request(_name(3)).file;
    expect(requested, hasLength(3));
    await store.request(_name(4)).file;
    expect(requested, hasLength(3));

    now = now.add(const Duration(minutes: 2));
    respond = (_) async => Uint8List(1);
    expect(await store.request(_name(2)).file, isNotNull);
  });

  test('不准下載時不抓、不算失敗；可以了就通知', () async {
    var allowed = false;
    final store = FileCoverStore(
      cacheDirectory: () async => dir,
      loadNames: () async => _official(1),
      download: (_, uri) {
        requested.add('$uri');
        return respond(uri);
      },
      wait: (_) async {},
      allowed: () async => allowed,
    );
    final events = <String?>[];
    store.changes.listen(events.add);
    store.resume();
    for (var i = 0; i < 4; i++) {
      expect(await store.request(_name(1)).file, isNull);
    }
    expect(requested, isEmpty);
    expect(store.paused, isFalse);
    allowed = true;
    store
      ..resume()
      ..resume();
    expect(await store.request(_name(1)).file, isNotNull);
    await pumpEventQueue();
    expect(events, [null, _name(1)]);
  });

  test('拿不到資料夾也不丟例外', () async {
    final store = FileCoverStore(
      cacheDirectory: () => Future.error(StateError('x')),
      loadNames: () async => _official(1),
      download: (_, _) => throw StateError('不該下載'),
    );
    expect(await store.request(_name(1)).file, isNull);
  });

  test('內建的檔名清單對得到大部分歌曲；app 裡沒有封面圖', () {
    final names = parseCoverNames(File(coverNamesAsset).readAsStringSync());
    final images = loadBundledCatalogFile().songs
        .map((s) => s.imageName)
        .toSet();
    final found = images.where(names.containsKey).length;
    expect(found / images.length, greaterThan(0.85));
    expect(Directory('assets/covers').existsSync(), isFalse);
  });
}
