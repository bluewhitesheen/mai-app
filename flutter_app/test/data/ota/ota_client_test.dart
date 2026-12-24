// OTA 的 HTTP client：只收 https、跟隨轉址、邊下載邊限制大小、逾時、不重試、
// 不帶 cookie。伺服器是本機的 HttpServer，不連外網。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/ota/ota_client.dart';

import '../../support/ota_support.dart';

void main() {
  late HttpServer server;
  late OtaClient client;
  late List<String> hits;
  late Map<String, FutureOr<void> Function(HttpRequest)> routes;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    hits = [];
    routes = {};
    server.listen((request) async {
      hits.add(request.uri.path);
      try {
        await routes[request.uri.path]!(request);
      } on IOException {
        // client 中斷連線
      }
    });
    client = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
  });
  tearDown(() async {
    client.close();
    await server.close(force: true);
  });

  Uri url(String path) => Uri.parse('http://127.0.0.1:${server.port}$path');

  void Function(HttpRequest) redirectTo(String location, [int status = 302]) =>
      (r) => r.response
        ..statusCode = status
        ..headers.set('location', location)
        ..close();

  void Function(HttpRequest) reply(List<int> body, {bool gzipped = false}) =>
      (r) {
        if (gzipped) r.response.headers.set('content-encoding', 'gzip');
        r.response
          ..add(gzipped ? gzip.encode(body) : body)
          ..close();
      };

  Future<String> getText(String path, {int maxBytes = 1000}) async =>
      utf8.decode(await client.getBytes(url(path), maxBytes: maxBytes));

  group('網址規則', () {
    test('isHttpsUrl 只收 https，不收帳密', () {
      expect(isHttpsUrl(Uri.parse('https://a.example/x')), isTrue);
      for (final bad in [
        'http://a.example/x',
        'http://127.0.0.1/x',
        'ftp://a.example/x',
        'file:///etc/hosts',
        'https:///x',
        'https://user:pw@a.example/x',
        '/x',
        '',
      ]) {
        expect(isHttpsUrl(Uri.parse(bad)), isFalse, reason: bad);
      }
    });

    test('預設連本機 http 也拒絕，不會送出請求', () async {
      final strict = OtaClient();
      addTearDown(strict.close);
      await expectLater(
        strict.getBytes(url('/a'), maxBytes: 10),
        throwsOta(OtaErrorKind.badUrl),
      );
      expect(hits, isEmpty);
    });
  });

  group('轉址', () {
    test('跟隨絕對和相對的轉址，各種狀態碼都可以', () async {
      for (final status in [301, 302, 303, 307, 308]) {
        routes['/a'] = redirectTo('${url('/b')}', status);
        routes['/b'] = redirectTo('c');
        routes['/c'] = reply(utf8.encode('ok'));
        expect(await getText('/a'), 'ok', reason: '$status');
      }
    });

    test('中間任何一跳不是 https 就拒絕，不會連過去', () async {
      routes['/a'] = redirectTo('/b');
      routes['/b'] = redirectTo('http://evil.example/x');
      await expectLater(getText('/a'), throwsOta(OtaErrorKind.badUrl));
      expect(hits, ['/a', '/b']);
    });

    test('正式設定：轉到 http 的目標會被擋', () async {
      // 第一跳放行本機，之後用正式規則
      var first = true;
      final c = OtaClient(
        allowUrl: (u) {
          if (first) {
            first = false;
            return true;
          }
          return isHttpsUrl(u);
        },
      );
      addTearDown(c.close);
      routes['/a'] = redirectTo('${url('/b')}');
      await expectLater(
        c.getBytes(url('/a'), maxBytes: 10),
        throwsOta(OtaErrorKind.badUrl),
      );
      expect(hits, ['/a']);
    });

    test('剛好到上限可以，超過就停', () async {
      for (var i = 0; i < 6; i++) {
        routes['/$i'] = redirectTo('/${i + 1}');
      }
      routes['/6'] = reply(utf8.encode('ok'));
      expect(await getText('/1'), 'ok');
      hits.clear();
      await expectLater(getText('/0'), throwsOta(OtaErrorKind.badUrl));
      expect(hits, hasLength(6));
    });

    test('沒有 Location', () async {
      routes['/a'] = (r) => r.response
        ..statusCode = 302
        ..close();
      await expectLater(getText('/a'), throwsOta(OtaErrorKind.badUrl));
    });
  });

  test('主機或埠號不合法：badUrl，直接給或從轉址來都一樣', () async {
    for (final bad in ['https://127.0.0.1:99999/x', 'https://a%20b/x']) {
      routes['/a'] = redirectTo(bad);
      for (final u in [Uri.parse(bad), url('/a')]) {
        await expectLater(
          client.getBytes(u, maxBytes: 10),
          throwsOta(OtaErrorKind.badUrl),
          reason: '$u → $bad',
        );
      }
    }
  });

  group('大小', () {
    test('剛好等於上限可以，Content-Length 超過就拒絕', () async {
      routes['/a'] = (r) => r.response
        ..contentLength = 100
        ..add(Uint8List(100))
        ..close();
      expect(await client.getBytes(url('/a'), maxBytes: 100), hasLength(100));
      await expectLater(
        getText('/a', maxBytes: 99),
        throwsOta(OtaErrorKind.tooLarge),
      );
    });

    test('沒有 Content-Length、傳不完的內容：超過上限就中斷', () async {
      final stopped = Completer<void>();
      routes['/a'] = (r) async {
        // 直接寫 socket，才知道 client 什麼時候斷線
        final socket = await r.response.detachSocket(writeHeaders: false);
        void stop([Object? _]) {
          if (!stopped.isCompleted) stopped.complete();
        }

        socket.listen((_) {}, onDone: stop, onError: stop);
        socket.done.then(stop, onError: stop).ignore();
        socket.write('HTTP/1.1 200 OK\r\n\r\n');
        while (!stopped.isCompleted) {
          socket.add(Uint8List(16 * 1024));
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        socket.destroy();
      };
      await expectLater(
        getText('/a', maxBytes: 100 * 1024),
        throwsOta(OtaErrorKind.tooLarge),
      );
      await stopped.future.timeout(const Duration(seconds: 10));
    });

    test('gzip：用解壓後的大小比', () async {
      final body = Uint8List(5000);
      routes['/a'] = reply(body, gzipped: true);
      expect(await client.getBytes(url('/a'), maxBytes: 5000), body);
      await expectLater(
        getText('/a', maxBytes: 4999),
        throwsOta(OtaErrorKind.tooLarge),
      );
    });

    test('gzip 後反而比較大的小檔案，不會誤判', () async {
      routes['/a'] = reply(utf8.encode('x'), gzipped: true);
      expect(await getText('/a', maxBytes: 1), 'x');
    });
  });

  group('失敗', () {
    test('不是 200：帶狀態碼，不重試', () async {
      for (final status in [204, 403, 404, 429, 500, 503]) {
        hits.clear();
        routes['/a'] = (r) => r.response
          ..statusCode = status
          ..close();
        await expectLater(
          getText('/a'),
          throwsOta(OtaErrorKind.http, statusCode: status),
        );
        expect(hits, ['/a']);
      }
    });

    test('連不上', () async {
      final target = url('/a');
      await server.close(force: true);
      await expectLater(
        client.getBytes(target, maxBytes: 10),
        throwsOta(OtaErrorKind.network),
      );
    });

    test('傳到一半斷線，不重試', () async {
      routes['/a'] = (r) async {
        final socket = await r.response.detachSocket(writeHeaders: false);
        socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\nabc');
        await socket.flush();
        socket.destroy();
      };
      await expectLater(getText('/a'), throwsOta(OtaErrorKind.network));
      expect(hits, ['/a']);
    });

    test('close 之後，或等回應、下載途中 close：都是 OtaException', () async {
      final done = Completer<void>();
      addTearDown(done.complete);
      late OtaClient c;
      routes['/silent'] = (r) {
        c.close();
        return done.future;
      };
      routes['/stall'] = (r) async {
        r.response
          ..bufferOutput = false
          ..write('abc');
        await r.response.flush();
        Timer(const Duration(milliseconds: 50), c.close);
        await done.future;
      };
      for (final path in ['/silent', '/stall']) {
        c = OtaClient(allowUrl: isHttpsOrLoopbackUrl);
        for (var i = 0; i < 2; i++) {
          await expectLater(
            c
                .getBytes(url(path), maxBytes: 10)
                .timeout(const Duration(seconds: 5)),
            throwsOta(OtaErrorKind.network),
            reason: '$path $i',
          );
        }
      }
      expect(hits, ['/silent', '/stall']);
    });

    test('gzip 內容壞掉', () async {
      routes['/a'] = (r) {
        r.response.headers.set('content-encoding', 'gzip');
        r.response
          ..add(utf8.encode('not gzip at all'))
          ..close();
      };
      await expectLater(getText('/a'), throwsOta(OtaErrorKind.network));
    });

    test('逾時：一直不回應、內容停住、內容慢慢滴', () async {
      final done = Completer<void>();
      addTearDown(done.complete);
      final quick = OtaClient(
        allowUrl: isHttpsOrLoopbackUrl,
        totalTimeout: const Duration(milliseconds: 600),
        idleTimeout: const Duration(milliseconds: 300),
      );
      addTearDown(quick.close);
      routes['/silent'] = (r) => done.future;
      routes['/stall'] = (r) async {
        r.response
          ..bufferOutput = false
          ..write('abc');
        await r.response.flush();
        await done.future;
      };
      routes['/drip'] = (r) async {
        r.response.bufferOutput = false;
        while (!done.isCompleted) {
          r.response.write('a');
          await r.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      };
      for (final path in ['/silent', '/stall', '/drip']) {
        await expectLater(
          quick
              .getBytes(url(path), maxBytes: 1000000)
              .timeout(const Duration(seconds: 5)),
          throwsOta(OtaErrorKind.network),
          reason: path,
        );
      }
      expect(hits, ['/silent', '/stall', '/drip']);
    });
  });

  test('不送 cookie，也不把伺服器給的 cookie 帶到下一個請求', () async {
    final cookies = <Object?>[];
    routes['/a'] = (r) {
      cookies.add(r.headers['cookie']);
      r.response.headers.set('set-cookie', 'userId=1; Path=/');
      redirectTo('/b')(r);
    };
    routes['/b'] = (r) {
      cookies.add(r.headers['cookie']);
      reply(utf8.encode('ok'))(r);
    };
    await getText('/a');
    await getText('/a');
    expect(cookies, [null, null, null, null]);
  });
}
