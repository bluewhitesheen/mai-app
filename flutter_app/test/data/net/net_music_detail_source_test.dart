// 抓單曲頁：網址、錯誤分類，idx 不出現在 log 和例外裡。
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_music_detail_source.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/fake_net_adapter.dart';

/// 跟真的一樣是 172 字元的 base64，內容是假的。
final _idx = '${'SECRETidx+/' * 15}ABCDE==';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final page = File('test/fixtures/music_detail_intl.html').readAsStringSync();

  late FakeNetAdapter adapter;
  late List<String> logs;
  setUp(() {
    logs = [];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add('$message');
    addTearDown(() => debugPrint = original);
  });

  HttpNetMusicDetailSource source(List<FakeNetResponse> responses) {
    adapter = FakeNetAdapter(responses);
    return HttpNetMusicDetailSource(
      NetClient(
        NetSession(
          region: NetRegion.intl,
          cookies: const [NetCookie(name: 'userId', value: 'COOKIE-SECRET')],
          loggedInAt: DateTime(2026, 12, 24),
        ),
        adapter: adapter,
      ),
    );
  }

  test('用 idx 開單曲頁；關掉會關連線', () async {
    expect(_idx, hasLength(172));
    final s = source([FakeNetResponse(200, body: page)]);
    expect((await s.fetchDetail(_idx)).title, 'Fraq');
    final uri = adapter.requests.single.uri;
    expect((uri.host, uri.path), ('maimaidx-eng.com', netMusicDetailPath));
    expect(uri.queryParameters, {'idx': _idx});
    s.close();
    expect(adapter.closed, isTrue);
  });

  test('錯誤分類；idx、cookie、頁面內容不出現在 log 和例外裡', () async {
    for (final (response, kind) in [
      (
        const FakeNetResponse(302, location: '/maimai-mobile/error/'),
        NetFetchErrorKind.sessionExpired,
      ),
      (
        const FakeNetResponse(200, body: '<p>ERROR CODE：200002</p>'),
        NetFetchErrorKind.sessionExpired,
      ),
      (const FakeNetResponse(503), NetFetchErrorKind.http),
      (
        FakeNetResponse(200, body: page.replaceAll('1,024', 'many')),
        NetFetchErrorKind.parse,
      ),
    ]) {
      final s = source([response]);
      final Object error = await s
          .fetchDetail(_idx)
          .then<Object>((_) => 'ok', onError: (Object e) => e);
      expect((error as NetFetchException).kind, kind);
      expect(adapter.requests, hasLength(1), reason: '不重試');
      logs.add('$error ${error.message}');
    }
    // 格式不對的 idx 會被白名單擋下來，例外也不能帶著它
    final bad = await source(const [])
        .fetchDetail('$_idx&x=<>')
        .then<Object>((_) => 'ok', onError: (Object e) => e);
    logs.add('$bad');
    expect(adapter.requests, isEmpty);

    final text = logs.join('\n');
    expect(text, contains(netMusicDetailPath));
    for (final secret in ['SECRET', 'Fraq', '1024']) {
      expect(text, isNot(contains(secret)));
    }
  });

  test('讀不懂的單曲頁講的是單曲頁', () async {
    final s = source([const FakeNetResponse(200, body: '<p>?</p>')]);
    await expectLater(
      s.fetchDetail(_idx),
      throwsA(
        isA<NetFetchException>()
            .having((e) => e.kind, 'kind', NetFetchErrorKind.parse)
            .having((e) => e.message, 'message', contains('單曲頁')),
      ),
    );
  });

  test('清單可以指定類別；帶得出 idx；錯誤頁算登入失效', () async {
    const spec = NetRecordPageSpec(
      difficulty: DifficultyCode.remaster,
      diffParam: '4',
      label: 'Re:MASTER',
      genre: '101',
    );
    final list = File('test/fixtures/record_intl_remaster.html')
        .readAsStringSync()
        .replaceAll(
          RegExp(r'name="idx" value="[^"]*"'),
          'name="idx" value="$_idx"',
        );
    final s = source([
      FakeNetResponse(200, body: list),
      const FakeNetResponse(200, body: 'ERROR CODE: 100001'),
    ]);
    final rows = await s.fetchList(spec);
    expect(adapter.requests.single.uri.queryParameters, {
      'genre': '101',
      'diff': '4',
    });
    expect(rows.map((r) => r.idx).toSet(), {_idx});
    expect('$rows ${logs.join()}', isNot(contains('SECRET')));
    await expectLater(
      s.fetchList(spec),
      throwsA(
        isA<NetFetchException>().having(
          (e) => e.kind,
          'kind',
          NetFetchErrorKind.sessionExpired,
        ),
      ),
    );
  });

  test('類別代碼：寫法不同也認得；認不得是 null', () {
    expect(netGenreCode('POPS＆アニメ'), '101');
    expect(netGenreCode('オンゲキ＆CHUNITHM'), '106');
    expect(netGenreCode('ゲーム&バラエティ'), '104');
    expect(netGenreCode('宴会場'), isNull);
    // 目錄裡的每個類別都有
    final all = parseCatalogCategories();
    expect(all.remove('宴会場'), isTrue);
    expect(all, hasLength(6));
    for (final c in all) {
      expect(netGenreCode(c), isNotNull, reason: c);
    }
  });
}

/// 內建歌曲資料的全部類別。
Set<String> parseCatalogCategories() => {
  for (final m in RegExp(
    r'"category":\s*"([^"]*)"',
  ).allMatches(File('assets/catalog.json').readAsStringSync()))
    m.group(1)!,
};
