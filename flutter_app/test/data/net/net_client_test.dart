import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';

import '../../support/fake_net_adapter.dart';

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [
    NetCookie(name: '_t', value: 'TOKEN-AAA'),
    NetCookie(name: 'userId', value: 'USER-BBB'),
    NetCookie(name: 'friendCodeList', value: 'FC-CCC'),
    // 同名的只留第一個；名稱空白的略過
    NetCookie(name: 'userId', value: 'DUPLICATE'),
    NetCookie(name: '', value: 'NAMELESS'),
  ],
  loggedInAt: DateTime(2026, 12, 23),
);

void main() {
  group('netCookieHeader', () {
    test('name=value 用「; 」接起來，同名留第一個、空名略過', () {
      expect(
        netCookieHeader(_session(NetRegion.jp).cookies),
        '_t=TOKEN-AAA; userId=USER-BBB; friendCodeList=FC-CCC',
      );
    });

    test('沒有 cookie 回 null', () {
      expect(netCookieHeader(const []), isNull);
      expect(netCookieHeader(const [NetCookie(name: '', value: 'x')]), isNull);
    });
  });

  group('NetSession.renewCookies', () {
    final now = DateTime.utc(2026, 12, 24, 12);

    test('回傳有換的名稱；值照原樣（含 = 和引號）；同名的一起換', () {
      final s = _session(NetRegion.jp);
      expect(
        s.renewCookies(['userId="a=b=="; Path=/', '_t=TOKEN-AAA'], now: now),
        ['userId'],
      );
      expect(
        [
          for (final c in s.cookies)
            if (c.name == 'userId') c.value,
        ],
        ['"a=b=="', '"a=b=="'],
      );
      expect(s.toString(), isNot(contains('a=b')));
    });

    test('刪除、過期、空值、讀不懂、沒看過的名稱：不動', () {
      final s = _session(NetRegion.jp);
      final before = s.cookies;
      expect(
        s.renewCookies([
          'userId=x; Max-Age=0',
          'userId=x; expires=Thu, 01 Jan 1970 00:00:00 GMT',
          'userId=; Path=/',
          'userId',
          '=x',
          '',
          'other=x',
        ], now: now),
        isEmpty,
      );
      expect(s.cookies, same(before));
    });

    test('還沒過期、期限讀不懂：照換', () {
      final s = _session(NetRegion.jp);
      const future = 'expires=Fri, 25 Dec 2026 12:00:00 GMT';
      expect(s.renewCookies(['_t=1; $future'], now: now), ['_t']);
      expect(s.renewCookies(['_t=2; expires=someday'], now: now), ['_t']);
    });
  });

  group('netPageUrl', () {
    test('網址固定是區域的 host、https', () {
      expect(
        netPageUrl(NetRegion.jp, '/maimai-mobile/home/').toString(),
        'https://maimaidx.jp/maimai-mobile/home/',
      );
      expect(
        netPageUrl(NetRegion.intl, '/maimai-mobile/home/').toString(),
        'https://maimaidx-eng.com/maimai-mobile/home/',
      );
    });

    test('不在 /maimai-mobile/ 底下、帶 query 或想換 host 的路徑都拒絕', () {
      for (final bad in [
        '/',
        'maimai-mobile/home/',
        '/maimai-mobile/home/?x=1',
        '/maimai-mobile/home/#a',
        '/maimai-mobile//evil.example/',
        'https://evil.example/maimai-mobile/',
        '//evil.example/maimai-mobile/',
      ]) {
        expect(
          () => netPageUrl(NetRegion.jp, bad),
          throwsArgumentError,
          reason: bad,
        );
      }
    });
  });

  group('netPageUrl 的 query 白名單', () {
    const records = '/maimai-mobile/record/musicGenre/search/';
    const playlogDetail = '/maimai-mobile/record/playlogDetail/';
    const musicDetail = '/maimai-mobile/record/musicDetail/';

    test('遊玩紀錄明細頁可以帶 idx（編號,時間）', () {
      final url = netPageUrl(
        NetRegion.intl,
        playlogDetail,
        query: const {'idx': '3,1700000000'},
      );
      expect(url.host, 'maimaidx-eng.com');
      expect(url.path, playlogDetail);
      expect(url.queryParameters, {'idx': '3,1700000000'});
    });

    test('成績清單頁可以帶 genre、diff（數字）', () {
      expect(
        netPageUrl(
          NetRegion.jp,
          records,
          query: const {'genre': '99', 'diff': '3'},
        ).toString(),
        'https://maimaidx.jp/maimai-mobile/record/musicGenre/search/'
        '?genre=99&diff=3',
      );
      expect(netAllowedQueryParams.keys, [records, playlogDetail, musicDetail]);
    });

    test('單曲頁可以帶 base64 的 idx，+、/、= 會編碼、解回來是原值', () {
      final idx = '${'Ab+/' * 42}ab+=';
      expect(idx, hasLength(172));
      final url = netPageUrl(NetRegion.intl, musicDetail, query: {'idx': idx});
      expect(url.query, isNot(contains('+')));
      expect(url.query, contains('%2B%2F'));
      expect(url.query, endsWith('%3D'));
      expect(url.queryParameters, {'idx': idx});
      for (final ok in ['a_b-c', 'a' * 510, '${'a' * 510}==']) {
        expect(
          netPageUrl(
            NetRegion.jp,
            musicDetail,
            query: {'idx': ok},
          ).queryParameters,
          {'idx': ok},
        );
      }
    });

    test('單曲頁的 idx 格式不對：拒絕，錯誤訊息不含原值', () {
      for (final bad in [
        '',
        'SECRET IDX',
        'SECRET&x=1',
        'SECRET%2B',
        'SECRET=x',
        'SECRET===',
        'SECRET\n',
        '../SECRET',
        'SECRET${'a' * 510}',
      ]) {
        expect(
          () => netPageUrl(NetRegion.jp, musicDetail, query: {'idx': bad}),
          throwsA(
            isA<ArgumentError>().having(
              (e) => '$e',
              'toString',
              isNot(contains('SECRET')),
            ),
          ),
          reason: bad,
        );
      }
    });

    test('沒帶 query 時跟原本一樣', () {
      expect(
        netPageUrl(NetRegion.jp, records).toString(),
        'https://maimaidx.jp/maimai-mobile/record/musicGenre/search/',
      );
    });

    test('不在白名單的頁面、參數或非數字的值都拒絕', () {
      for (final (path, query) in [
        ('/maimai-mobile/home/', {'diff': '3'}),
        ('/maimai-mobile/record/musicGenre/', {'diff': '3'}),
        (musicDetail, {'diff': '3'}),
        (records, {'idx': '123'}),
        (records, {'genre': '99', 'diff': '3', 'x': '1'}),
        (records, {'diff': ''}),
        (records, {'diff': '3&x=1'}),
        (records, {'diff': '../'}),
        (records, {'diff': 'abc'}),
        (records, {'diff': '1234'}),
        (records, {'diff': '%33'}),
        (records, {'diff': '3,4'}),
        (playlogDetail, {'diff': '3'}),
        (playlogDetail, {'idx': ''}),
        (playlogDetail, {'idx': '3,'}),
        (playlogDetail, {'idx': '3,1&x=1'}),
      ]) {
        expect(
          () => netPageUrl(NetRegion.jp, path, query: query),
          throwsArgumentError,
          reason: '$path $query',
        );
      }
    });

    test('path 裡直接寫 query 仍然拒絕', () {
      expect(
        () => netPageUrl(NetRegion.jp, '$records?genre=99&diff=3'),
        throwsArgumentError,
      );
    });
  });

  for (final region in NetRegion.values) {
    group('isNetSessionLostRedirect（${region.name}）', () {
      final req = Uri.parse('https://${region.host}/maimai-mobile/home/');
      bool lost(String? location) =>
          isNetSessionLostRedirect(req, location, region: region);

      test('轉到登入頁、首頁、error 頁、submit 算登入失效', () {
        expect(lost('/maimai-mobile/'), isTrue);
        expect(lost('https://${region.host}/maimai-mobile/'), isTrue);
        expect(lost('/maimai-mobile'), isTrue);
        expect(lost('/'), isTrue);
        expect(lost('https://${region.host}/'), isTrue);
        expect(lost('/maimai-mobile/error/'), isTrue);
        expect(lost('/maimai-mobile/error/?err=1'), isTrue);
        expect(lost('../error/'), isTrue);
        expect(lost('/maimai-mobile/submit/'), isTrue);
      });

      test('轉到別的 host（例如官方登入頁）算登入失效', () {
        expect(
          lost('https://lng-tgk-aime-gw.am-all.net/common_auth/login?x=1'),
          isTrue,
        );
        final other = region == NetRegion.jp ? NetRegion.intl : NetRegion.jp;
        expect(lost('https://${other.host}/maimai-mobile/home/'), isTrue);
      });

      test('沒有 Location 算登入失效', () {
        expect(lost(null), isTrue);
        expect(lost(''), isTrue);
      });

      test('同 host 的其他頁不算（不跟隨，當 HTTP 錯誤）', () {
        expect(lost('/maimai-mobile/playerData/'), isFalse);
        expect(lost('/maimai-mobile/home/'), isFalse);
      });
    });
  }

  group('NetClient.getPage', () {
    late FakeNetAdapter adapter;
    late NetClient client;

    void setUpClient(NetRegion region, List<FakeNetResponse> responses) {
      adapter = FakeNetAdapter(responses);
      client = NetClient(_session(region), adapter: adapter);
    }

    for (final region in NetRegion.values) {
      test(
        '（${region.name}）cookie 只送給 session 區域的 host，帶 User-Agent',
        () async {
          setUpClient(region, [const FakeNetResponse(200, body: '<p>ok</p>')]);
          final page = await client.getPage('/maimai-mobile/home/');
          expect(page.html, '<p>ok</p>');
          expect(adapter.requests, hasLength(1));
          final req = adapter.requests.single;
          expect(
            req.uri.toString(),
            'https://${region.host}/maimai-mobile/home/',
          );
          expect(
            req.headers[HttpHeaders.cookieHeader],
            '_t=TOKEN-AAA; userId=USER-BBB; friendCodeList=FC-CCC',
          );
          expect(req.headers[HttpHeaders.userAgentHeader], netUserAgent);
          expect(req.method, 'GET');
          // 不讓 dio／HttpClient 自己跟隨轉址
          expect(req.followRedirects, isFalse);
          // 不重用連線
          expect(req.persistentConnection, isFalse);
        },
      );
    }

    test('帶 query 的頁面：網址有 query，cookie 照樣只送給 session 的 host', () async {
      setUpClient(NetRegion.jp, [
        const FakeNetResponse(200, body: '<p>ok</p>'),
      ]);
      await client.getPage(
        '/maimai-mobile/record/musicGenre/search/',
        query: const {'genre': '99', 'diff': '0'},
      );
      final req = adapter.requests.single;
      expect(
        req.uri.toString(),
        'https://maimaidx.jp/maimai-mobile/record/musicGenre/search/'
        '?genre=99&diff=0',
      );
      expect(
        req.headers[HttpHeaders.cookieHeader],
        contains('userId=USER-BBB'),
      );
    });

    test('官方中途換了 userId：之後的請求（含新的 client）用新的，其他不變', () async {
      setUpClient(NetRegion.intl, [
        const FakeNetResponse(
          200,
          body: '<p>1</p>',
          setCookies: [
            '_t=TOKEN-AAA; Max-Age=315360000; Path=/',
            'userId=USER-NEW; Path=/; HttpOnly',
            'tracker=X; Path=/',
          ],
        ),
        const FakeNetResponse(200, body: '<p>2</p>'),
      ]);
      await client.getPage('/maimai-mobile/home/');
      await client.getPage('/maimai-mobile/home/');
      const renewed = '_t=TOKEN-AAA; userId=USER-NEW; friendCodeList=FC-CCC';
      expect(adapter.requests.last.headers[HttpHeaders.cookieHeader], renewed);

      final next = FakeNetAdapter([const FakeNetResponse(200)]);
      await NetClient(
        client.session,
        adapter: next,
      ).getPage('/maimai-mobile/home/');
      expect(next.requests.single.headers[HttpHeaders.cookieHeader], renewed);
    });

    test('登入失效的回應帶的 cookie 不採用', () async {
      setUpClient(NetRegion.intl, [
        const FakeNetResponse(
          302,
          location: '/maimai-mobile/error/',
          setCookies: ['userId=OTHER; Path=/'],
        ),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(isA<NetFetchException>()),
      );
      expect(
        netCookieHeader(client.session.cookies),
        contains('userId=USER-BBB'),
      );
    });

    test('不在白名單的 query：不送請求', () async {
      setUpClient(NetRegion.jp, const []);
      await expectLater(
        client.getPage('/maimai-mobile/home/', query: const {'diff': '0'}),
        throwsArgumentError,
      );
      expect(adapter.requests, isEmpty);
    });

    test('302 到登入頁：登入失效，不跟隨（只送一個請求）', () async {
      setUpClient(NetRegion.jp, [
        const FakeNetResponse(
          302,
          location: 'https://maimaidx.jp/maimai-mobile/',
        ),
        const FakeNetResponse(200, body: 'should not be fetched'),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.sessionExpired,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });

    test('302 到 error 頁：登入失效', () async {
      setUpClient(NetRegion.jp, [
        const FakeNetResponse(302, location: '/maimai-mobile/error/'),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.sessionExpired,
          ),
        ),
      );
    });

    test('302 到別的 host：登入失效，cookie 沒有送過去', () async {
      setUpClient(NetRegion.intl, [
        const FakeNetResponse(
          302,
          location: 'https://lng-tgk-aime-gw.am-all.net/common_auth/login',
        ),
        const FakeNetResponse(200),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.sessionExpired,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.uri.host, 'maimaidx-eng.com');
    });

    test('同 host 的其他轉址：不跟隨，當 HTTP 錯誤', () async {
      setUpClient(NetRegion.jp, [
        const FakeNetResponse(301, location: '/maimai-mobile/playerData/'),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>()
              .having((e) => e.kind, 'kind', NetFetchErrorKind.http)
              .having((e) => e.statusCode, 'statusCode', 301),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });

    test('200 但其實是登入頁（表單送到 submit）：登入失效', () async {
      setUpClient(NetRegion.jp, [
        const FakeNetResponse(
          200,
          body:
              '<form action="https://maimaidx.jp/maimai-mobile/submit/" '
              'method="post"><input name="segaId"></form>',
        ),
      ]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.sessionExpired,
          ),
        ),
      );
    });

    test('503（維護）：HTTP 錯誤，帶狀態碼', () async {
      setUpClient(NetRegion.jp, [const FakeNetResponse(503)]);
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>()
              .having((e) => e.kind, 'kind', NetFetchErrorKind.http)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });

    test('連線錯誤：網路錯誤', () async {
      setUpClient(NetRegion.jp, const []);
      adapter.error = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.network,
          ),
        ),
      );
    });

    test('握手失敗：憑證錯誤', () async {
      setUpClient(NetRegion.jp, const []);
      adapter.error = const HandshakeException('CERTIFICATE_VERIFY_FAILED');
      await expectLater(
        client.getPage('/maimai-mobile/home/'),
        throwsA(
          isA<NetFetchException>().having(
            (e) => e.kind,
            'kind',
            NetFetchErrorKind.certificate,
          ),
        ),
      );
    });

    test('close 會關掉 adapter', () {
      setUpClient(NetRegion.jp, const []);
      client.close();
      expect(adapter.closed, isTrue);
    });
  });

  test('解析錯誤的訊息依頁面種類分開；沒指定是通用的寫法', () {
    expect(
      const NetFetchException(
        NetFetchErrorKind.parse,
        page: NetPageKind.player,
      ).message,
      '讀不懂玩家資料頁，官方網頁可能改版了。',
    );
    expect(
      const NetFetchException(
        NetFetchErrorKind.parse,
        page: NetPageKind.records,
      ).message,
      '讀不懂成績清單頁，官方網頁可能改版了。',
    );
    expect(
      const NetFetchException(NetFetchErrorKind.parse).message,
      '讀不懂官方網頁的內容，官方網頁可能改版了。',
    );
  });

  test('錯誤訊息和 toString 不含 cookie 值', () {
    for (final kind in NetFetchErrorKind.values) {
      final e = NetFetchException(kind, statusCode: 500);
      expect(e.message, isNotEmpty);
      for (final s in [e.message, e.toString()]) {
        expect(s, isNot(contains('TOKEN')));
      }
    }
    expect(
      const NetFetchException(NetFetchErrorKind.http, statusCode: 503).message,
      contains('503'),
    );
  });
}
