// 官方圖片的下載與儲存：哪些網址能抓、什麼時候抓、失敗和換圖怎麼處理。
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_collection.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/player_images.dart';

import '../../support/image_fixture.dart';

const _base = 'https://maimaidx-eng.com/maimai-mobile/img';

NetPlayer _player({
  String? icon = '$_base/Icon/aaaa.png',
  String? course = '$_base/course/course_rank_a.png',
  String? rating = '$_base/rating_base_gold.png?ver=1.65',
}) => NetPlayer(
  name: 'P',
  rating: 1,
  iconUrl: icon,
  courseRankImageUrl: course,
  ratingBaseImageUrl: rating,
);

void main() {
  const region = NetRegion.intl;
  late Directory dir;
  late List<String> requested;
  late Future<Uint8List> Function(Uri uri) respond;
  late FilePlayerImageStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('mai_images_test');
    requested = [];
    respond = (uri) async => Uint8List.fromList(uri.path.codeUnits);
    store = FilePlayerImageStore(
      supportDirectory: () async => dir,
      download: (_, uri) {
        requested.add('$uri');
        return respond(uri);
      },
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  String? text(Uint8List? bytes) =>
      bytes == null ? null : String.fromCharCodes(bytes);

  test('只抓那一區官方 img 底下的 PNG', () {
    expect(playerImageUri(region, '$_base/Icon/a.png'), isNotNull);
    expect(
      '${playerImageUri(region, '/maimai-mobile/img/Icon/a.png')}',
      '$_base/Icon/a.png',
    );
    for (final bad in [
      null,
      '',
      'http://maimaidx-eng.com/maimai-mobile/img/a.png',
      'https://maimaidx.jp/maimai-mobile/img/a.png',
      'https://example.com/maimai-mobile/img/a.png',
      'https://u:p@maimaidx-eng.com/maimai-mobile/img/a.png',
      'https://maimaidx-eng.com:8443/maimai-mobile/img/a.png',
      '$_base/../home/a.png',
      '$_base/a.gif',
      'data:image/png;base64,AAAA',
    ]) {
      expect(playerImageUri(region, bad), isNull, reason: '$bad');
    }
  });

  test('存三張、各區分開；同一張不重抓', () async {
    await store.update(region, _player());
    expect(requested, hasLength(3));
    final images = await store.load(region);
    expect(text(images.icon), endsWith('Icon/aaaa.png'));
    expect(text(images.courseRank), endsWith('course_rank_a.png'));
    expect(text(images.ratingBase), endsWith('rating_base_gold.png'));
    expect((await store.load(NetRegion.jp)).icon, isNull);

    await store.update(region, _player());
    expect(requested, hasLength(3));
  });

  test('換圖、換版本：只抓變的那張，舊檔刪掉', () async {
    await store.update(region, _player());
    requested.clear();
    await store.update(
      region,
      _player(
        icon: '$_base/Icon/bbbb.png',
        rating: '$_base/rating_base_gold.png?ver=1.70',
      ),
    );
    expect(requested, [
      '$_base/Icon/bbbb.png',
      '$_base/rating_base_gold.png?ver=1.70',
    ]);
    expect(text((await store.load(region)).icon), endsWith('bbbb.png'));
    final files = dir.listSync(recursive: true).whereType<File>();
    expect(files, hasLength(3));
  });

  test('下載失敗：留著舊圖，其他張照抓；下次再試', () async {
    await store.update(region, _player());
    final next = _player(
      icon: '$_base/Icon/bbbb.png',
      course: '$_base/course/course_rank_b.png',
    );
    final ok = respond;
    respond = (uri) => uri.path.contains('Icon')
        ? Future.error(const SocketException('x'))
        : ok(uri);
    await store.update(region, next);
    var images = await store.load(region);
    expect(text(images.icon), endsWith('aaaa.png'));
    expect(text(images.courseRank), endsWith('course_rank_b.png'));

    respond = ok;
    await store.update(region, next);
    images = await store.load(region);
    expect(text(images.icon), endsWith('bbbb.png'));
  });

  test('頁面上沒有的圖刪掉；網址不能用就留著舊圖', () async {
    await store.update(region, _player());
    await store.update(
      region,
      _player(course: null, icon: 'https://example.com/a.png'),
    );
    final images = await store.load(region);
    expect(images.courseRank, isNull);
    expect(images.icon, isNotNull);
    expect(requested, hasLength(3));
  });

  test('稱號底條照稀有度抓；沒看過的稀有度不抓', () async {
    await store.update(
      region,
      const NetPlayer(name: 'P', rating: 1, titleRarity: 'Gold'),
    );
    expect(requested, ['$_base/trophy_gold.png']);
    expect(
      text((await store.load(region)).titleBase),
      endsWith('trophy_gold.png'),
    );
    await store.update(
      region,
      const NetPlayer(name: 'P', rating: 1, titleRarity: 'New'),
    );
    expect(requested, hasLength(1));
    expect((await store.load(region)).titleBase, isNull);
  });

  test('名牌、Frame 分開更新，抓玩家資料時不會刪掉', () async {
    for (final (kind, src) in [
      (NetCollectionKind.nameplate, '$_base/NamePlate/n.png'),
      (NetCollectionKind.frame, '$_base/Frame/f.png'),
    ]) {
      await store.updateCollection(region, kind, src);
    }
    await store.update(region, _player());
    final images = await store.load(region);
    expect(text(images.nameplate), endsWith('NamePlate/n.png'));
    expect(text(images.frame), endsWith('Frame/f.png'));
    expect(text(images.icon), endsWith('aaaa.png'));
  });

  test('連續更新照順序做，最後的算數', () async {
    respond = (uri) async {
      if (uri.path.contains('aaaa')) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      return Uint8List.fromList(uri.path.codeUnits);
    };
    await Future.wait([
      store.update(region, _player()),
      store.update(region, _player(icon: '$_base/Icon/bbbb.png')),
    ]);
    expect(text((await store.load(region)).icon), endsWith('bbbb.png'));
  });

  test('拿不到資料夾也不丟例外', () async {
    final broken = FilePlayerImageStore(
      supportDirectory: () => Future.error(StateError('x')),
      download: (_, _) async => Uint8List(0),
    );
    await broken.update(region, _player());
    expect((await broken.load(region)).icon, isNull);
  });

  group('fetchPlayerImage', () {
    late HttpServer server;
    late HttpClient client;
    late void Function(HttpResponse) answer;
    HttpHeaders? headers;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) {
        headers = r.headers;
        answer(r.response);
        r.response.close();
      });
      client = HttpClient();
    });
    tearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });

    Future<Uint8List> fetch() => fetchPlayerImage(
      client,
      Uri.http('127.0.0.1:${server.port}', '/a.png'),
    );

    test('回傳 PNG，不帶 cookie', () async {
      answer = (r) => r.add(samplePng());
      expect(await fetch(), samplePng());
      expect(headers!['cookie'], isNull);
    });

    test('不是 200、轉址、不是 PNG、太大都算失敗', () async {
      answer = (r) => r.statusCode = 404;
      await expectLater(fetch(), throwsA(isA<HttpException>()));
      answer = (r) {
        r.statusCode = 302;
        r.headers.set('location', '/b.png');
      };
      await expectLater(fetch(), throwsA(isA<HttpException>()));
      answer = (r) => r.write('<html></html>');
      await expectLater(fetch(), throwsFormatException);
      answer = (r) => r.add(Uint8List(playerImageMaxBytes + 1));
      await expectLater(fetch(), throwsA(isA<HttpException>()));
    });
  });
}
