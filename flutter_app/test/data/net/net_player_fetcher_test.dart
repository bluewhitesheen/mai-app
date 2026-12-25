import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_collection.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/net/net_tls.dart';

import '../../support/fake_net_adapter.dart';

/// 去個資的日版首頁（假資料）。
final _playerHtml = File('test/fixtures/player_jp.html').readAsStringSync();

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'userId', value: 'SECRET')],
  loggedInAt: DateTime(2026, 12, 23),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNetAdapter adapter;
  List<int>? gotPem;
  var clientCreated = false;

  HttpNetPlayerFetcher fetcher(List<FakeNetResponse> responses) {
    adapter = FakeNetAdapter(responses);
    clientCreated = false;
    return HttpNetPlayerFetcher(
      clientFor: (session, pem) {
        clientCreated = true;
        gotPem = pem;
        return NetClient(session, adapter: adapter);
      },
    );
  }

  test('只抓首頁一次，讀出玩家名稱和 Rating', () async {
    final f = fetcher([FakeNetResponse(200, body: _playerHtml)]);
    final p = await f.fetchPlayer(_session(NetRegion.jp));
    expect(p.name, 'ＴＥＳＴＰＬＡＹＥＲ');
    expect(p.rating, 12345);
    expect([for (final r in adapter.requests) r.uri.path], [netHomePagePath]);
    expect(adapter.closed, isTrue);
  });

  test('收藏品頁：只抓那一頁；讀不出來是解析失敗', () async {
    const kind = NetCollectionKind.frame;
    final f = fetcher([
      const FakeNetResponse(
        200,
        body:
            '<div class="collection_setting_block">'
            '<img src="/maimai-mobile/img/Frame/a.png"></div>',
      ),
    ]);
    expect(
      await f.fetchCollectionImage(_session(NetRegion.jp), kind),
      '/maimai-mobile/img/Frame/a.png',
    );
    expect([for (final r in adapter.requests) r.uri.path], [kind.path]);
    await expectLater(
      fetcher([const FakeNetResponse(200, body: '<p></p>')])
          .fetchCollectionImage(_session(NetRegion.jp), kind),
      throwsA(
        isA<NetFetchException>()
            .having((e) => e.kind, 'kind', NetFetchErrorKind.parse)
            .having((e) => e.page, 'page', NetPageKind.collection),
      ),
    );
  });

  test('首頁讀不出來：解析失敗，不再抓別頁', () async {
    final f = fetcher([
      const FakeNetResponse(200, body: '<p>home</p>'),
      FakeNetResponse(200, body: _playerHtml),
    ]);
    await expectLater(
      f.fetchPlayer(_session(NetRegion.jp)),
      throwsA(
        isA<NetFetchException>()
            .having((e) => e.kind, 'kind', NetFetchErrorKind.parse)
            .having((e) => e.page, 'page', NetPageKind.player),
      ),
    );
    expect(adapter.requests, hasLength(1));
    expect(adapter.closed, isTrue);
  });

  test('登入失效照樣往外丟，client 有關掉', () async {
    final f = fetcher([
      const FakeNetResponse(302, location: '/maimai-mobile/'),
    ]);
    await expectLater(
      f.fetchPlayer(_session(NetRegion.jp)),
      throwsA(
        isA<NetFetchException>().having(
          (e) => e.kind,
          'kind',
          NetFetchErrorKind.sessionExpired,
        ),
      ),
    );
    expect(adapter.requests, hasLength(1));
    expect(adapter.closed, isTrue);
  });

  test('日版帶上中繼憑證，國際版不帶', () async {
    await fetcher([FakeNetResponse(200, body: _playerHtml)])
        .fetchPlayer(_session(NetRegion.jp));
    expect(clientCreated, isTrue);
    expect(gotPem, File(netJpIntermediateCertAsset).readAsBytesSync());

    await fetcher([FakeNetResponse(200, body: _playerHtml)])
        .fetchPlayer(_session(NetRegion.intl));
    expect(clientCreated, isTrue);
    expect(gotPem, isNull);
    expect(adapter.requests.single.uri.host, NetRegion.intl.host);
  });
}
