import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/net/net_tls.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/fake_net_adapter.dart';

NetSession _session(NetRegion region) => NetSession(
  region: region,
  cookies: const [NetCookie(name: 'userId', value: 'SECRET')],
  loggedInAt: DateTime(2026, 12, 23),
);

/// 去個資的日版成績清單頁（`test/fixtures/record_jp_<difficulty>.html`）。
String _fixture(String difficulty) =>
    File('test/fixtures/record_jp_$difficulty.html').readAsStringSync();

/// 5 頁依序的回應。
List<FakeNetResponse> _allPages() => [
  for (final p in netRecordPages)
    FakeNetResponse(200, body: _fixture(p.difficulty)),
];

/// fixture 每頁的譜面數（BASIC～Re:MASTER），每頁都有 9 筆假成績。
const _fixtureRows = [28, 28, 28, 28, 21];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNetAdapter adapter;
  late List<String> events;
  List<int>? gotPem;

  HttpNetRecordsFetcher fetcher(
    List<FakeNetResponse> responses, {
    bool realWait = false,
    List<NetRecordPageSpec> pages = netRecordPages,
  }) {
    adapter = FakeNetAdapter(responses);
    events = [];
    gotPem = null;
    return HttpNetRecordsFetcher(
      clientFor: (session, pem) {
        gotPem = pem;
        return NetClient(session, adapter: adapter);
      },
      wait: realWait
          ? null
          : (d) async => events.add(
              'wait ${d.inSeconds}s after ${adapter.requests.length}',
            ),
      pages: pages,
    );
  }

  List<String> diffsRequested() => [
    for (final r in adapter.requests) r.uri.queryParameters['diff']!,
  ];

  test('要抓的頁面：BASIC～Re:MASTER 5 頁，不含宴', () {
    expect([for (final p in netRecordPages) p.difficulty], DifficultyCode.all);
    expect(
      [for (final p in netRecordPages) p.diffParam],
      ['0', '1', '2', '3', '4'],
    );
    for (final p in netRecordPages) {
      // 網址都過得了白名單
      expect(
        netPageUrl(NetRegion.jp, netRecordListPath, query: p.query).toString(),
        'https://maimaidx.jp/maimai-mobile/record/musicGenre/search/'
        '?genre=99&diff=${p.diffParam}',
      );
    }
  });

  test('宴排在最後，讀不懂只略過宴', () async {
    for (final valid in [true, false]) {
      final result = await fetcher([
        ..._allPages(),
        FakeNetResponse(
          200,
          body: valid
              ? File('test/fixtures/record_intl_utage.html').readAsStringSync()
              : '<html></html>',
        ),
      ], pages: netAllRecordPages).fetchRecords(_session(NetRegion.jp));
      expect(diffsRequested(), ['0', '1', '2', '3', '4', '10']);
      expect(events.last, 'wait 2s after 5');
      expect(result.error, isNull);
      expect(result.pages, hasLength(valid ? 6 : 5));
      expect(result.playedCount, valid ? 48 : 45);
    }
  });
  test('依序抓 5 頁，每兩個請求之間等 2 秒，不重試', () async {
    final f = fetcher(_allPages());
    final started = <int>[];
    final done = <String>[];
    final r = await f.fetchRecords(
      _session(NetRegion.jp),
      onPageStart: (i, spec) {
        started.add(i);
        // 送出請求前呼叫：這時候還沒送第 i 個
        expect(adapter.requests, hasLength(i));
      },
      onPageDone: (p) => done.add(p.spec.difficulty),
    );

    expect(r.error, isNull);
    expect(diffsRequested(), ['0', '1', '2', '3', '4']);
    for (final req in adapter.requests) {
      expect(req.uri.host, 'maimaidx.jp');
      expect(req.uri.path, netRecordListPath);
      expect(req.uri.queryParameters['genre'], '99');
    }
    // 第一頁前不等；之後每一頁前都等滿 2 秒（上一頁的回應收完之後）
    expect(events, [
      'wait 2s after 1',
      'wait 2s after 2',
      'wait 2s after 3',
      'wait 2s after 4',
    ]);
    expect(netRecordPageInterval, const Duration(seconds: 2));
    expect(started, [0, 1, 2, 3, 4]);
    expect(done, DifficultyCode.all);
    expect([for (final p in r.pages) p.records.length], _fixtureRows);
    expect([for (final p in r.pages) p.playedCount], [9, 9, 9, 9, 9]);
    for (final p in r.pages) {
      expect(p.records.map((x) => x.difficulty).toSet(), {p.spec.difficulty});
    }
    expect(r.recordCount, 133);
    expect(r.playedCount, 45);
    expect(adapter.closed, isTrue);
  });

  test('沒注入 wait 時真的會等至少 2 秒', () async {
    final f = fetcher(
      _allPages().take(2).toList(),
      realWait: true,
      pages: netRecordPages.take(2).toList(),
    );
    final times = <Duration>[];
    final sw = Stopwatch()..start();
    final r = await f.fetchRecords(
      _session(NetRegion.jp),
      onPageStart: (_, _) => times.add(sw.elapsed),
    );
    expect(r.error, isNull);
    expect(times, hasLength(2));
    expect(
      times[1] - times[0],
      greaterThanOrEqualTo(const Duration(seconds: 2)),
    );
  });

  test('中途登入失效：停下來，回傳已抓到的頁面和錯誤，不再送請求', () async {
    final pages = _allPages();
    final f = fetcher([
      pages[0],
      pages[1],
      const FakeNetResponse(302, location: '/maimai-mobile/error/'),
      pages[3],
    ]);
    final r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.sessionExpired);
    expect(
      [for (final p in r.pages) p.spec.difficulty],
      [DifficultyCode.basic, DifficultyCode.advanced],
    );
    expect(r.recordCount, 56);
    expect(diffsRequested(), ['0', '1', '2']);
    expect(events, hasLength(2));
    expect(adapter.closed, isTrue);
  });

  test('第一頁就是登入頁：登入失效、沒有任何頁面', () async {
    final f = fetcher([
      const FakeNetResponse(
        200,
        body: '<form action="https://maimaidx.jp/maimai-mobile/submit/">',
      ),
    ]);
    final r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.sessionExpired);
    expect(r.pages, isEmpty);
    expect(adapter.requests, hasLength(1));
    expect(events, isEmpty);
  });

  test('讀不懂的頁面：解析錯誤（背景 isolate 裡的 FormatException 接得到），停下來', () async {
    final pages = _allPages();
    final f = fetcher([
      pages[0],
      const FakeNetResponse(200, body: '<html><body><p>改版了</p></body></html>'),
      pages[2],
    ]);
    final r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.parse);
    expect(r.error?.page, NetPageKind.records);
    expect(r.error?.message, contains('成績清單頁'));
    expect(r.pages, hasLength(1));
    expect(adapter.requests, hasLength(2));
    expect(adapter.closed, isTrue);
  });

  test('拿錯難度的頁面（例如被導到別的難度）：解析錯誤', () async {
    final f = fetcher([
      FakeNetResponse(200, body: _fixture(DifficultyCode.master)),
    ]);
    final r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.parse);
    expect(r.pages, isEmpty);
  });

  test('HTTP 錯誤、連線錯誤也停下來', () async {
    var f = fetcher([_allPages().first, const FakeNetResponse(503)]);
    var r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.http);
    expect(r.error?.statusCode, 503);
    expect(r.pages, hasLength(1));
    expect(adapter.requests, hasLength(2));

    f = fetcher(const []);
    adapter.error = const SocketException('offline');
    r = await f.fetchRecords(_session(NetRegion.jp));
    expect(r.error?.kind, NetFetchErrorKind.network);
    expect(r.pages, isEmpty);
    expect(adapter.requests, hasLength(1));
  });

  test('沒料到的例外不往外丟，變成 unexpected 錯誤', () async {
    final f = fetcher(_allPages());
    final r = await f.fetchRecords(
      _session(NetRegion.jp),
      onPageDone: (p) {
        if (p.spec.difficulty == DifficultyCode.advanced) {
          throw StateError('boom');
        }
      },
    );
    expect(r.error?.kind, NetFetchErrorKind.unexpected);
    expect(r.pages, hasLength(2));
    expect(adapter.requests, hasLength(2));
    expect(adapter.closed, isTrue);
  });

  test('isCancelled 回 true 就不再送下一個請求', () async {
    final f = fetcher(_allPages());
    final r = await f.fetchRecords(
      _session(NetRegion.jp),
      isCancelled: () => adapter.requests.length >= 2,
    );
    expect(r.error, isNull);
    expect(r.pages, hasLength(2));
    expect(adapter.requests, hasLength(2));
    expect(adapter.closed, isTrue);
  });

  test('日版帶上中繼憑證，國際版不帶', () async {
    await fetcher(_allPages()).fetchRecords(_session(NetRegion.jp));
    expect(gotPem, File(netJpIntermediateCertAsset).readAsBytesSync());

    await fetcher(_allPages()).fetchRecords(_session(NetRegion.intl));
    expect(gotPem, isNull);
    expect(adapter.requests.first.uri.host, NetRegion.intl.host);
  });

  test('toString 不含 cookie、成績數字', () async {
    final r = await fetcher(_allPages()).fetchRecords(_session(NetRegion.jp));
    final played = r.pages.first.records.firstWhere((x) => x.played);
    final s = '$r ${r.pages} ${r.pages.first.records}';
    expect(s, isNot(contains('SECRET')));
    expect(s, isNot(contains('${played.achievement}')));
    expect(s, isNot(contains('${played.dxScore}')));
  });
}
