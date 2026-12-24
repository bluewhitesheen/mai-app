import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_playlog_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';

import '../../support/fake_net_adapter.dart';

final _html = File('test/fixtures/playlog_intl.html').readAsStringSync();

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'userId', value: 'SECRET')],
  loggedInAt: DateTime(2026, 12, 24),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNetAdapter adapter;
  late List<String> events;

  HttpNetPlaylogFetcher fetcher(List<FakeNetResponse> responses) {
    adapter = FakeNetAdapter(responses);
    events = [];
    return HttpNetPlaylogFetcher(
      clientFor: (session, pem) => NetClient(session, adapter: adapter),
      wait: (d) async =>
          events.add('wait ${d.inSeconds}s after ${adapter.requests.length}'),
    );
  }

  test('先等 2 秒，只送一個請求到清單頁（不抓明細頁）；log 不含內容', () async {
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add('$message');
    addTearDown(() => debugPrint = original);

    for (final region in NetRegion.values) {
      final f = fetcher([FakeNetResponse(200, body: _html)]);
      final plays = await f.fetchPlaylog(_session(region));
      expect(plays, hasLength(8));
      expect(events, ['wait 2s after 0']);
      expect(
        adapter.requests.single.uri.toString(),
        'https://${region.host}/maimai-mobile/record/',
      );
      expect(adapter.closed, isTrue);
    }
    final log = logs.join('\n');
    for (final secret in [
      'Fraq',
      '98.1234',
      '981234',
      '1000090000',
      'SECRET',
    ]) {
      expect(log, isNot(contains(secret)));
    }
  });

  test('等的時候被取消：不送請求，回 null', () async {
    final f = fetcher([]);
    expect(
      await f.fetchPlaylog(_session(NetRegion.intl), isCancelled: () => true),
      isNull,
    );
    expect(adapter.requests, isEmpty);
  });

  test('讀不懂、登入失效、伺服器錯誤：丟 NetFetchException，不重試', () async {
    Future<NetFetchException> failure(FakeNetResponse r) async {
      try {
        await fetcher([r]).fetchPlaylog(_session(NetRegion.intl));
      } on NetFetchException catch (e) {
        expect(adapter.requests, hasLength(1));
        expect(adapter.closed, isTrue);
        return e;
      }
      throw TestFailure('沒有丟錯');
    }

    final parse = await failure(const FakeNetResponse(200, body: '<p>x</p>'));
    expect(parse.kind, NetFetchErrorKind.parse);
    expect(parse.message, '讀不懂最近遊玩紀錄頁，官方網頁可能改版了。');
    expect(
      (await failure(
        const FakeNetResponse(302, location: '/maimai-mobile/error/'),
      )).kind,
      NetFetchErrorKind.sessionExpired,
    );
    expect(
      (await failure(const FakeNetResponse(503))).kind,
      NetFetchErrorKind.http,
    );
  });
}
