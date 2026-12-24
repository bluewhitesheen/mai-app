import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_page_dump.dart';
import 'package:mai_app/data/net/net_playlog_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';

import '../../support/fake_net_adapter.dart';

const _cookies = [
  NetCookie(name: '_t', value: 'SECRETTOKEN123'),
  NetCookie(name: 'userId', value: 'SECRET%2BUSER=='),
  NetCookie(name: 'flag', value: '1'),
];

NetSession _session([NetRegion region = NetRegion.intl]) => NetSession(
  region: region,
  cookies: _cookies,
  loggedInAt: DateTime(2026, 12, 24),
);

/// 假的清單頁（結構照公開資料推測，值都是假的）。
String _list(int count) =>
    '<html><body>PAGE-CONTENT '
    '<form action="https://example.invalid/maimai-mobile/record/musicDetail/">'
    '<input type="hidden" name="idx" value="999"></form>'
    '${[for (var i = 0; i < count; i++) //
    '<form action="https://example.invalid/maimai-mobile/record/playlogDetail/" method="get">'
          '<input type="hidden" name="idx" value="$i,170000000$i"></form>'].join()}</body></html>';

FakeNetResponse _ok(String body) => FakeNetResponse(200, body: body);

List<FakeNetResponse> _all() => [
  _ok(_list(5)),
  for (final s in ['detail1', 'detail2', 'player', 'target', 'remaster'])
    _ok('<p>$s</p>'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory dir;
  late FakeNetAdapter adapter;
  late List<Duration> waits;
  late List<String> logs;
  late DebugPrintCallback originalPrint;

  setUp(() {
    root = Directory.systemTemp.createTempSync('net_page_dump_test');
    dir = Directory('${root.path}/$netDumpDirName');
    waits = [];
    logs = [];
    originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
  });

  tearDown(() {
    debugPrint = originalPrint;
    root.deleteSync(recursive: true);
  });

  HttpNetPageDumper dumper(
    List<FakeNetResponse> responses, {
    Future<Directory> Function()? directory,
  }) {
    adapter = FakeNetAdapter(responses);
    return HttpNetPageDumper(
      clientFor: (session, _) => NetClient(session, adapter: adapter),
      wait: (d) async => waits.add(d),
      directory: directory ?? () async => dir,
    );
  }

  String read(String name) => File('${dir.path}/$name').readAsStringSync();
  Set<String> files() => {
    if (dir.existsSync())
      for (final f in dir.listSync()) f.uri.pathSegments.last,
  };

  test('成功：清單、2 個明細、3 個 fixture 頁，只發 GET、每次間隔 2 秒', () async {
    final progress = <String>[];
    final r = await dumper(_all()).dump(
      _session(),
      onPageStart: (i, total, label) => progress.add('$i/$total $label'),
    );
    expect(r.failures, isEmpty);
    expect(r.stopped, isFalse);
    expect(r.directory, dir.path);
    expect(r.savedFiles, [
      'playlog_intl.html',
      'playlog_detail_intl_1.html',
      'playlog_detail_intl_2.html',
      'player_intl.html',
      'rating_target_intl.html',
      'record_intl_remaster.html',
    ]);
    expect(r.savedFiles, netDumpFileNames(NetRegion.intl));
    expect(files(), r.savedFiles.toSet());
    expect(read('playlog_intl.html'), _list(5));
    expect(read('playlog_detail_intl_2.html'), '<p>detail2</p>');
    expect(read('record_intl_remaster.html'), '<p>remaster</p>');

    expect(
      [for (final q in adapter.requests) q.uri.path],
      [
        netPlaylogPath,
        netPlaylogDetailPath,
        netPlaylogDetailPath,
        '/maimai-mobile/home/',
        '/maimai-mobile/home/ratingTargetMusic/',
        '/maimai-mobile/record/musicGenre/search/',
      ],
    );
    expect({for (final q in adapter.requests) q.method}, {'GET'});
    expect(
      {for (final q in adapter.requests) q.uri.host},
      {NetRegion.intl.host},
    );
    expect(adapter.requests[1].uri.queryParameters, {'idx': '0,1700000000'});
    expect(adapter.requests[2].uri.queryParameters, {'idx': '1,1700000001'});
    expect(adapter.requests[5].uri.queryParameters, {
      'genre': '99',
      'diff': '4',
    });
    expect(waits, List.filled(5, const Duration(seconds: 2)));
    expect(progress.first, '0/6 最近遊玩紀錄');
    expect(progress.last, '5/6 Re:MASTER 成績頁');
    expect(adapter.closed, isTrue);
  });

  test('單一頁失敗：記下來繼續抓其他頁', () async {
    final responses = _all();
    responses[1] = const FakeNetResponse(500);
    responses[4] = const FakeNetResponse(503);
    final r = await dumper(responses).dump(_session());
    expect(r.savedFiles, hasLength(4));
    expect(files(), r.savedFiles.toSet());
    expect([for (final f in r.failures) f.label], ['明細頁 1', 'Rating 對象曲頁']);
    expect(r.failures.last.message, contains('HTTP 503'));
    expect(r.stopped, isFalse);
    expect(adapter.requests, hasLength(6));
  });

  test('清單頁失敗：明細頁記成沒抓，其他頁照抓', () async {
    final r = await dumper([const FakeNetResponse(500), ..._all().skip(3)])
        .dump(_session());
    expect([for (final f in r.failures) f.label], ['最近遊玩紀錄', '明細頁']);
    expect(r.savedFiles, hasLength(3));
  });

  test('清單頁沒有明細連結：清單照存，其他頁照抓', () async {
    final r = await dumper([_ok(_list(0)), ..._all().skip(3)]).dump(_session());
    expect(r.savedFiles, hasLength(4));
    expect(r.failures.single.label, '明細頁');
  });

  for (final (name, lost) in [
    ('轉到錯誤頁', const FakeNetResponse(302, location: '/maimai-mobile/error/')),
    (
      '回來的是登入頁',
      const FakeNetResponse(
        200,
        body: '<form action="/maimai-mobile/submit/">',
      ),
    ),
    (
      '回來的是錯誤頁',
      const FakeNetResponse(200, body: '<div>ERROR CODE：100001</div>'),
    ),
  ]) {
    test('登入失效（$name）：停下來，那一頁不存，已存的留著', () async {
      final r = await dumper([_ok(_list(5)), lost]).dump(_session());
      expect(r.stopped, isTrue);
      expect(r.savedFiles, ['playlog_intl.html']);
      expect(files(), {'playlog_intl.html'});
      expect(r.failures.single.message, contains('登入已失效'));
      expect(adapter.requests, hasLength(2));
      expect(adapter.closed, isTrue);
    });
  }

  test('每次先清掉自己上次存的檔案（兩區都清），別的檔案不動', () async {
    dir.createSync();
    for (final name in [
      'playlog_detail_intl_2.html',
      'playlog_jp.html',
      'other.txt',
    ]) {
      File('${dir.path}/$name').writeAsStringSync('old');
    }
    final r = await dumper([_ok(_list(1)), ..._all().skip(2)]).dump(_session());
    expect(r.savedFiles, hasLength(5));
    expect(files(), {...r.savedFiles, 'other.txt'});
  });

  test('不能存檔：不送請求', () async {
    final r = await dumper(
      _all(),
      directory: () async => throw const FileSystemException('x'),
    ).dump(_session());
    expect(r.stopped, isTrue);
    expect(r.savedFiles, isEmpty);
    expect(adapter.requests, isEmpty);
  });

  test('取消：不再送請求，抓到一半的也不存', () async {
    var cancelled = false;
    final r = await dumper(_all()).dump(
      _session(),
      onPageStart: (i, _, _) => cancelled = i == 1,
      isCancelled: () => cancelled,
    );
    expect(r.savedFiles, ['playlog_intl.html']);
    expect(files(), {'playlog_intl.html'});
    expect(adapter.requests, hasLength(2));
  });

  test('檔案不含 cookie 值和表單 token；短的值不取代', () async {
    final responses = _all();
    responses[0] = _ok(
      '${_list(1)}SECRETTOKEN123 SECRET%2BUSER== SECRET+USER== 1 '
      '<input type="hidden" name="token" value="ROTATED-TOKEN">'
      "<input value='ROTATED-2' name='token'>",
    );
    await dumper([responses[0], ...responses.skip(2)]).dump(_session());
    final html = read('playlog_intl.html');
    expect(html, contains('PAGE-CONTENT'));
    expect(html, isNot(contains('SECRET')));
    expect(html, isNot(contains('ROTATED')));
    expect(html, contains('name="token"'));
    expect(html, contains('value="0,1700000000"'));
    expect(html, contains(' 1 '));
  });

  test('log 不含 cookie、query、頁面內容', () async {
    final responses = _all();
    responses[2] = const FakeNetResponse(500);
    responses[4] = const FakeNetResponse(
      302,
      location: '/maimai-mobile/error/?idx=0,1700000000',
    );
    await dumper(responses).dump(_session());
    final all = logs.join('\n');
    expect(all, contains('200 maimaidx-eng.com$netPlaylogPath'));
    for (final secret in [
      'SECRET',
      '17000000',
      'idx=',
      '?',
      'PAGE-CONTENT',
      'detail1',
    ]) {
      expect(all, isNot(contains(secret)), reason: secret);
    }
  });

  test('日版：檔名帶 jp、只送到日版 host', () async {
    final r = await dumper(_all()).dump(_session(NetRegion.jp));
    expect(r.savedFiles, netDumpFileNames(NetRegion.jp));
    expect(r.savedFiles.every((f) => f.contains('_jp')), isTrue);
    expect({for (final q in adapter.requests) q.uri.host}, {'maimaidx.jp'});
  });
}
