import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_music_detail_source.dart';
import 'package:mai_app/data/net/net_page_dump.dart';
import 'package:mai_app/data/net/net_playlog_fetcher.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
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

/// 假的 `idx`：172 字元、有 `+`、`/`、`=`，每個 [n] 不一樣。
String _idx(int n) => '${'$n'.padLeft(4, '0')}${'Zq+/' * 41}Zq+=';

/// 清單上的一個譜面：曲名、類型、有沒有成績。
typedef _Chart = (String title, String type, bool played);

/// 假的成績清單頁（結構同 `test/fixtures/record_jp_*.html`，值都是假的），
/// 第 i 個譜面的 `idx` 是 `_idx(firstIdx + i)`。
String _list(
  String difficulty,
  int firstIdx,
  List<_Chart> charts, {
  String category = 'POPS＆アニメ',
}) =>
    '<html><body>PAGE-CONTENT <div class="screw_block">$category</div>'
    '${[for (final (i, (title, type, played)) in charts.indexed) //
    '<div class="w_450"><div class="music_${difficulty}_score_back">'
          '<form action="https://example.invalid/maimai-mobile/record/musicDetail/" method="get">'
          '<div class="music_lv_block">13</div>'
          '<div class="music_name_block">$title</div>'
          '${played ? '<div class="music_score_block">99.1234%</div>'
                    '<div class="music_score_block">1,000 / 1,500</div>' : ''}'
          '<input type="hidden" name="idx" value="${_idx(firstIdx + i)}" />'
          '</form></div>'
          '<img src="/img/music_${type == 'dx' ? 'dx' : 'standard'}.png" class="music_kind_icon"></div>'].join()}'
    '</body></html>';

/// 清單 1：前 20 個譜面以外還有 5 個；有成績的是 R1、R2、R3。
final _remasterCharts = <_Chart>[
  ('R0', 'std', false),
  ('R1', 'std', true),
  ('R2', 'dx', true),
  ('R3', 'std', true),
  for (var i = 4; i < 25; i++) ('R$i', 'std', false),
];

/// 清單 2：DX、STD 都有成績的只有 M4（M1 的 DX 沒玩過）。
const _masterCharts = <_Chart>[
  ('M0', 'std', false),
  ('M1', 'std', true),
  ('M1', 'dx', false),
  ('M2', 'dx', true),
  ('M3', 'std', true),
  ('M4', 'std', true),
  ('M4', 'dx', true),
];

const _playlogHtml =
    '<form action="https://example.invalid/maimai-mobile/record/playlogDetail/">'
    '<input type="hidden" name="idx" value="0,1700000000"></form>';

FakeNetResponse _ok(String body) => FakeNetResponse(200, body: body);

FakeNetResponse _remaster() => _ok(_list('remaster', 100, _remasterCharts));
FakeNetResponse _master() => _ok(_list('master', 200, _masterCharts));

List<FakeNetResponse> _all() => [
  _remaster(),
  _master(),
  for (var i = 1; i <= 6; i++) _ok('<p>detail$i</p>'),
  _ok(_playlogHtml),
];

/// `_all()` 會挑到的譜面，照順序。
final _pickedIdx = [
  for (final n in [101, 102, 205, 206, 201, 203]) _idx(n),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory dir;
  late FakeNetAdapter adapter;
  late List<Duration> waits;
  late List<String> logs;
  late DebugPrintCallback originalPrint;
  late DateTime now;

  setUp(() {
    root = Directory.systemTemp.createTempSync('net_page_dump_test');
    dir = Directory('${root.path}/$netDumpDirName');
    waits = [];
    logs = [];
    now = DateTime(2026, 12, 24, 9, 5, 7);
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
      now: () => now,
    );
  }

  String read(String name) => File('${dir.path}/$name').readAsStringSync();
  Set<String> files() => {
    if (dir.existsSync())
      for (final f in dir.listSync()) f.uri.pathSegments.last,
  };

  List<String> lines(String name) => read(name).trimRight().split('\n');
  const intlHash = 'idx_hash_intl_20261224_090507.txt';
  const intlIndex = 'detail_index_intl.txt';

  test('成功：2 份清單、6 個單曲頁、遊玩紀錄，只發 GET、每次間隔 2 秒', () async {
    final progress = <String>[];
    final r = await dumper(_all()).dump(
      _session(),
      onPageStart: (i, total, label) => progress.add('$i/$total $label'),
    );
    expect(r.failures, isEmpty);
    expect(r.stopped, isFalse);
    expect(r.directory, dir.path);
    expect(r.savedFiles, [
      'record_intl_remaster.html',
      'record_intl_master_101.html',
      for (var i = 1; i <= 6; i++) 'music_detail_intl_$i.html',
      'playlog_intl.html',
    ]);
    expect(r.savedFiles, netDumpFileNames(NetRegion.intl));
    expect(files(), {...r.savedFiles, intlIndex, intlHash});
    expect(read('music_detail_intl_2.html'), '<p>detail2</p>');

    expect(
      [for (final q in adapter.requests) q.uri.path],
      [
        netRecordListPath,
        netRecordListPath,
        for (var i = 0; i < 6; i++) netMusicDetailPath,
        netPlaylogPath,
      ],
    );
    expect(adapter.requests[0].uri.queryParameters, {
      'genre': '99',
      'diff': '4',
    });
    expect(adapter.requests[1].uri.queryParameters, {
      'genre': '101',
      'diff': '3',
    });
    expect({for (final q in adapter.requests) q.method}, {'GET'});
    expect(
      {for (final q in adapter.requests) q.uri.host},
      {NetRegion.intl.host},
    );
    expect(waits, List.filled(8, const Duration(seconds: 2)));
    expect(progress.first, '0/9 Re:MASTER 清單');
    expect(progress.last, '8/9 最近遊玩紀錄');
    expect(adapter.closed, isTrue);
  });

  test('單曲頁的 idx：+、/、= 有編碼，伺服器端解出來是原值', () async {
    await dumper(_all()).dump(_session());
    final details = adapter.requests.sublist(2, 8);
    expect([for (final q in details) q.uri.queryParameters['idx']], _pickedIdx);
    for (final q in details) {
      expect(q.uri.query, contains('%2B%2F'));
      expect(q.uri.query, isNot(contains('+')));
      expect(q.uri.query, endsWith('%3D'));
    }
  });

  group('挑譜面', () {
    List<String> pick(List<_Chart> remaster, List<_Chart> master) => [
      for (final c in pickDumpCharts(
        parseDumpCharts(
          _list('remaster', 100, remaster),
          difficulty: 'remaster',
        ),
        parseDumpCharts(_list('master', 200, master), difficulty: 'master'),
      ))
        '${c.record.title} ${c.record.type} ${c.record.difficulty}',
    ];
    const r = <_Chart>[
      ('A', 'std', true),
      ('B', 'std', true),
      ('C', 'std', true),
    ];

    test('先挑 DX、STD 都有成績的一組，其餘照順序；沒成績的不挑', () {
      expect(pick(_remasterCharts, _masterCharts), [
        'R1 std remaster',
        'R2 dx remaster',
        'M4 std master',
        'M4 dx master',
        'M1 std master',
        'M2 dx master',
      ]);
    });

    test('Re:MASTER 挑過的同一種譜面不重複挑', () {
      expect(pick(r, const [('A', 'std', true), ('A', 'dx', true)]), [
        'A std remaster',
        'B std remaster',
        'A dx master',
        'C std remaster',
      ]);
    });

    test('MASTER 清單不能用：用 Re:MASTER 補，最多 6 個', () {
      expect(pick(r, const [('X', 'dx', false)]), hasLength(3));
      expect(
        pick(
          [for (var i = 0; i < 9; i++) ('S$i', 'std', true)],
          const [('X', 'dx', false)],
        ),
        hasLength(6),
      );
      expect(
        pick(const [('X', 'dx', false)], const [('Y', 'dx', false)]),
        <String>[],
      );
    });
  });

  test('索引檔：每個請求一行，有檔名、種類、難度、曲名、類型、大小', () async {
    final responses = _all();
    responses[3] = const FakeNetResponse(500);
    await dumper(responses).dump(_session());
    final rows = [for (final l in lines(intlIndex)) l.split('\t')];
    expect(rows, hasLength(10));
    expect({for (final row in rows) row.length}, {7});
    expect(rows[1], [
      'record_intl_remaster.html',
      'Re:MASTER 清單',
      'remaster',
      '-',
      '-',
      '${utf8.encode(_remaster().body).length}',
      'ok',
    ]);
    expect(rows[3], [
      'music_detail_intl_1.html',
      '單曲頁 1',
      'remaster',
      'R1',
      'std',
      '14',
      'ok',
    ]);
    expect(rows[4].sublist(3), ['R2', 'dx', '-', 'http 500']);
    expect(rows[9].first, 'playlog_intl.html');
  });

  test('雜湊檔：清單 1 前 20 個譜面；兩次存檔都留著，內容可以比對', () async {
    await dumper(_all()).dump(_session());
    now = now.add(const Duration(minutes: 3));
    await dumper(_all()).dump(_session());
    const second = 'idx_hash_intl_20261224_090807.txt';
    expect(files(), {
      ...netDumpFileNames(NetRegion.intl),
      intlIndex,
      intlHash,
      second,
    });
    expect(read(second), read(intlHash));
    final rows = lines(intlHash);
    expect(rows, hasLength(21));
    expect(rows[1], 'R0\tstd\t${shortIdxHash(_idx(100))}');
    expect(rows[3], 'R2\tdx\t${shortIdxHash(_idx(102))}');
    expect(shortIdxHash(_idx(100)), matches(RegExp(r'^[0-9a-f]{16}$')));
    expect(shortIdxHash(_idx(100)), isNot(shortIdxHash(_idx(101))));
    expect(shortIdxHash('abc'), 'ba7816bf8f01cfea');
  });

  test('idx 原值不寫進檔案、log、失敗訊息；短的遊玩紀錄 idx 留著', () async {
    final own = _pickedIdx.first;
    final other = _idx(999);
    final responses = _all();
    responses[2] = _ok(
      '<p>$own</p><a href="?idx=${Uri.encodeQueryComponent(own)}&amp;x=1">'
      '<a href="?idx=${Uri.encodeQueryComponent(other).toLowerCase()}">'
      "<input value='${htmlEscape.convert(other)}' name='idx'>"
      '<script>var a = "$other"; var b = "${own.replaceAll('/', r'\/')}";'
      '</script><img src="https://example.invalid/maimai-mobile/img/Music/0123456789abcdef.png">',
    );
    responses[3] = const FakeNetResponse(500);
    responses[4] = const FakeNetResponse(302, location: '/maimai-mobile/x/');
    final r = await dumper(responses).dump(_session());
    final detail = read('music_detail_intl_1.html');
    expect(detail, contains('<p>${shortIdxHash(own)}</p>'));
    expect(detail, contains('?idx=${shortIdxHash(own)}&amp;x=1'));
    expect(detail, contains('value="${shortIdxHash(other)}"'));
    expect(detail, contains('/img/Music/0123456789abcdef.png'));
    expect(
      read('record_intl_remaster.html'),
      contains('name="idx" value="${shortIdxHash(own)}"'),
    );
    expect(read('playlog_intl.html'), _playlogHtml);

    final everything = [
      for (final name in files()) read(name),
      ...logs,
      for (final f in r.failures) '${f.label} ${f.message}',
    ].join('\n');
    // 假 idx 的特徵片段，原本和編碼後的寫法都找不到。
    for (final part in ['Zq+', 'Zq%2', 'zq%2', 'Zq&#', r'Zq\']) {
      expect(everything, isNot(contains(part)), reason: part);
    }
  });

  test('單一頁失敗：記下來繼續抓其他頁', () async {
    final responses = _all();
    responses[2] = const FakeNetResponse(500);
    responses[8] = const FakeNetResponse(503);
    final r = await dumper(responses).dump(_session());
    expect(r.savedFiles, hasLength(7));
    expect([for (final f in r.failures) f.label], ['單曲頁 1', '最近遊玩紀錄']);
    expect(r.failures.last.message, contains('HTTP 503'));
    expect(r.stopped, isFalse);
    expect(adapter.requests, hasLength(9));
  });

  test('清單 1 失敗：從清單 2 挑，沒有雜湊檔', () async {
    final responses = _all()..[0] = const FakeNetResponse(500);
    // 清單 2 有成績的 5 個譜面都會挑到
    responses.removeAt(2);
    final r = await dumper(responses).dump(_session());
    expect([for (final f in r.failures) f.label], ['Re:MASTER 清單']);
    expect(r.savedFiles, hasLength(7));
    expect(files(), {...r.savedFiles, intlIndex});
  });

  for (final (name, response, saved) in [
    ('HTTP 錯誤', const FakeNetResponse(500), false),
    (
      '轉到錯誤頁',
      const FakeNetResponse(302, location: '/maimai-mobile/error/'),
      false,
    ),
    ('讀不出譜面', _ok('<p>empty</p>'), true),
  ]) {
    test('單一類別清單猜錯（$name）：記成失敗，繼續抓', () async {
      final r = await dumper([
        _remaster(),
        response,
        ..._all().skip(2).take(3),
        _ok(_playlogHtml),
      ]).dump(_session());
      expect(r.stopped, isFalse);
      expect(r.failures.single.label, 'MASTER 單一類別清單');
      expect(r.savedFiles.contains('record_intl_master_101.html'), saved);
      expect(r.savedFiles.last, 'playlog_intl.html');
      // Re:MASTER 有成績的 3 個都用上
      expect(adapter.requests, hasLength(6));
    });
  }

  test('單一類別清單有兩個類別：照存、照挑，記成失敗', () async {
    final responses = _all();
    responses[1] = _ok(
      _list('master', 200, _masterCharts) +
          _list('master', 300, const [('Z', 'dx', false)], category: 'maimai'),
    );
    final r = await dumper(responses).dump(_session());
    expect(r.savedFiles, hasLength(9));
    expect(r.failures.single.message, contains('不只一個類別'));
  });

  test('兩份清單都沒有成績：不抓單曲頁，遊玩紀錄照抓', () async {
    final r = await dumper([
      _ok(_list('remaster', 100, const [('A', 'std', false)])),
      _ok(_list('master', 200, const [('B', 'std', false)])),
      _ok(_playlogHtml),
    ]).dump(_session());
    expect(r.savedFiles, hasLength(3));
    expect(r.failures.single.label, '單曲頁');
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
      final r = await dumper([_remaster(), _master(), lost]).dump(_session());
      expect(r.stopped, isTrue);
      expect(r.savedFiles, [
        'record_intl_remaster.html',
        'record_intl_master_101.html',
      ]);
      expect(files(), {...r.savedFiles, intlIndex, intlHash});
      expect(r.failures.single.message, contains('登入已失效'));
      expect(lines(intlIndex).last, endsWith('\tsessionExpired'));
      expect(adapter.requests, hasLength(3));
      expect(adapter.closed, isTrue);
    });
  }

  test('第一頁就登入失效：只送一個請求', () async {
    final r = await dumper([
      const FakeNetResponse(302, location: '/maimai-mobile/error/'),
    ]).dump(_session());
    expect(r.stopped, isTrue);
    expect(r.savedFiles, isEmpty);
    expect(adapter.requests, hasLength(1));
  });

  test('每次先清掉自己上次存的檔案（兩區都清），雜湊檔和別的檔案不動', () async {
    dir.createSync();
    for (final name in [
      'music_detail_intl_6.html',
      'playlog_jp.html',
      'detail_index_jp.txt',
      'idx_hash_jp_20261201_000000.txt',
      'other.txt',
    ]) {
      File('${dir.path}/$name').writeAsStringSync('old');
    }
    final r = await dumper([const FakeNetResponse(302)]).dump(_session());
    expect(r.savedFiles, isEmpty);
    expect(files(), {
      intlIndex,
      'idx_hash_jp_20261201_000000.txt',
      'other.txt',
    });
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
      onPageStart: (i, _, _) => cancelled = i == 2,
      isCancelled: () => cancelled,
    );
    expect(r.savedFiles, hasLength(2));
    expect(files(), {...r.savedFiles, intlIndex, intlHash});
    expect(adapter.requests, hasLength(3));
  });

  test('檔案不含 cookie 值和表單 token；短的值不取代', () async {
    final responses = _all();
    responses[8] = _ok(
      '$_playlogHtml PAGE-CONTENT SECRETTOKEN123 SECRET%2BUSER== SECRET+USER== 1 '
      '<input type="hidden" name="token" value="ROTATED-TOKEN">'
      "<input value='ROTATED-2' name='token'>",
    );
    await dumper(responses).dump(_session());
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
    expect(all, contains('200 maimaidx-eng.com$netRecordListPath'));
    for (final secret in [
      'SECRET',
      '17000000',
      'idx=',
      '?',
      'PAGE-CONTENT',
      'detail2',
    ]) {
      expect(all, isNot(contains(secret)), reason: secret);
    }
  });

  test('日版：檔名帶 jp、只送到日版 host', () async {
    final r = await dumper(_all()).dump(_session(NetRegion.jp));
    expect(r.savedFiles, netDumpFileNames(NetRegion.jp));
    expect(files().every((f) => f.contains('_jp')), isTrue);
    expect({for (final q in adapter.requests) q.uri.host}, {'maimaidx.jp'});
  });

  test('讀真實結構的清單頁：每個譜面都有 idx', () {
    final charts = parseDumpCharts(
      File('test/fixtures/record_jp_remaster.html').readAsStringSync(),
      difficulty: 'remaster',
    );
    expect(charts, isNotEmpty);
    expect(charts.every((c) => c.idx != null), isTrue);
    expect({for (final c in charts) c.idx}, hasLength(charts.length));
  });
}
