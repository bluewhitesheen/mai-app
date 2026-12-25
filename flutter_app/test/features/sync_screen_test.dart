import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/data/net/net_collection.dart';
import 'package:mai_app/app/router.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/db/app_database.dart';
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_page_dump.dart';
import 'package:mai_app/data/net/net_player_fetcher.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';
import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/songs/catalog_import.dart';
import 'package:mai_app/features/sync/sync_screen.dart';
import 'package:mai_app/providers/import_provider.dart';
import 'package:mai_app/providers/net_dump_provider.dart';
import 'package:mai_app/providers/net_play_stats_provider.dart';
import 'package:mai_app/providers/net_player_provider.dart';
import 'package:mai_app/providers/net_records_provider.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/net_session_provider.dart';
import 'package:mai_app/providers/net_sync_provider.dart';
import 'package:mai_app/widgets/widgets.dart';

import '../support/app_overrides.dart';
import '../support/fake_music_detail.dart';
import '../support/fake_playlog_fetcher.dart';

/// 測試用路由：`/sync` 是真的 [SyncScreen]；`/sync/login` 換成假的頁面
/// （真的 WebView 在 widget 測試裡跑不起來），用跟 app 一樣的
/// [AppRoutes.regionOf] 讀出區域、顯示成 `login:<name>`。
GoRouter _router() => GoRouter(
  initialLocation: AppRoutes.sync,
  routes: [
    GoRoute(
      path: AppRoutes.sync,
      builder: (context, state) => const SyncScreen(),
      routes: [
        GoRoute(
          path: 'login',
          builder: (context, state) => Scaffold(
            body: Text('login:${AppRoutes.regionOf(state.uri).name}'),
          ),
        ),
      ],
    ),
  ],
);

/// 假的抓取：每次呼叫回一個還沒完成的 [Completer]，測試自己決定結果。
class _FakeFetcher implements NetPlayerFetcher {
  @override
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  ) async => throw const NetFetchException(NetFetchErrorKind.parse);

  final List<NetSession> calls = [];
  final List<Completer<NetPlayer>> pending = [];

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) {
    calls.add(session);
    final c = Completer<NetPlayer>();
    pending.add(c);
    return c.future;
  }
}

/// 馬上成功的玩家資料，給只看成績那段的測試用。
class _InstantFetcher implements NetPlayerFetcher {
  @override
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  ) async => throw const NetFetchException(NetFetchErrorKind.parse);

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) async =>
      const NetPlayer(name: 'P', rating: 283);
}

/// 一次假的抓成績呼叫：測試自己呼叫進度 callback、決定結果。
class _RecordsCall {
  _RecordsCall(
    this.session,
    this.onPageStart,
    this.onPageDone,
    this.isCancelled,
  );

  final NetSession session;
  final void Function(int, NetRecordPageSpec)? onPageStart;
  final void Function(NetRecordPageResult)? onPageDone;
  final bool Function()? isCancelled;
  final Completer<NetRecordsResult> completer = Completer();
}

class _FakeRecordsFetcher implements NetRecordsFetcher {
  final List<_RecordsCall> calls = [];

  @override
  Future<NetRecordsResult> fetchRecords(
    NetSession session, {
    void Function(int index, NetRecordPageSpec spec)? onPageStart,
    void Function(NetRecordPageResult page)? onPageDone,
    bool Function()? isCancelled,
  }) {
    final call = _RecordsCall(session, onPageStart, onPageDone, isCancelled);
    calls.add(call);
    return call.completer.future;
  }
}

/// 假的存頁面：測試自己呼叫進度 callback、決定結果。
class _FakeDumper implements NetPageDumper {
  final List<NetSession> calls = [];
  void Function(int, int, String)? onPageStart;
  bool Function()? isCancelled;
  late Completer<NetDumpResult> completer;

  @override
  Future<NetDumpResult> dump(
    NetSession session, {
    void Function(int index, int total, String label)? onPageStart,
    bool Function()? isCancelled,
  }) {
    calls.add(session);
    this.onPageStart = onPageStart;
    this.isCancelled = isCancelled;
    completer = Completer();
    return completer.future;
  }
}

/// [spec] 難度的假結果：[played] 首有成績、[unplayed] 首沒有。
NetRecordPageResult _recordPage(
  NetRecordPageSpec spec, {
  int played = 0,
  int unplayed = 0,
}) => NetRecordPageResult(
  spec: spec,
  records: [
    for (var i = 0; i < played + unplayed; i++)
      NetRecord(
        title: 'Song $i',
        difficulty: spec.difficulty,
        type: 'dx',
        level: '13',
        achievement: i < played ? 1000000 : null,
      ),
  ],
);

/// 匯入只有 Song 0～2（DX MASTER，定數 13.0）的歌曲資料。
Future<CatalogImportResult> _threeSongs(AppDatabase db) =>
    importCatalogIfChanged(
      db,
      loadBytes: () async => utf8.encode(
        jsonEncode({
          'formatVersion': catalogFormatVersion,
          'dataVersion': '2026-12-24+000000000000',
          'currentVersion': {'jp': 0, 'intl': 0},
          'versions': [
            {'name': 'maimai'},
          ],
          'songs': [
            for (var i = 0; i < 3; i++)
              {
                'id': 'Song $i',
                'title': 'Song $i',
                'artist': 'a',
                'category': 'maimai',
                'imageName': '$i.png',
                'charts': [
                  {
                    'type': 'dx',
                    'difficulty': 'master',
                    'jp': ['13', 13.0, 0, true],
                    'intl': ['13', 13.0, 0, true],
                  },
                ],
              },
          ],
        }),
      ),
      decode: decodeCatalogInline,
    );

/// 五個難度都抓完的假結果：MASTER 有 [masterPlayed] 首有成績。
NetRecordsResult _fullResult({int masterPlayed = 1}) => NetRecordsResult(
  pages: [
    for (final spec in netRecordPages)
      _recordPage(
        spec,
        played: spec.difficulty == 'master' ? masterPlayed : 0,
        unplayed: 1,
      ),
  ],
);

Widget _wrap({
  double textScale = 1.0,
  NetPlayerFetcher? fetcher,
  NetRecordsFetcher? recordsFetcher,
  AppDatabase? db,
  NetPageDumper? dumper,
  FakePlaylogFetcher? playlog,
  Future<void> Function(Duration)? wait,
  FakeMusicDetailSource? musicDetail,
}) => ProviderScope(
  overrides: [
    netMusicDetailOpenerProvider.overrideWithValue(
      (_) async => musicDetail ?? FakeMusicDetailSource(),
    ),
    // 有給 dumper 就是診斷版；沒給就用預設（關）。
    if (dumper != null) ...[
      netDumpEnabledProvider.overrideWithValue(true),
      netPageDumperProvider.overrideWithValue(dumper),
    ],
    // 歌曲資料只有 Song 0～2（DX MASTER）：其他的算對不到。
    ...testAppOverrides(db: db, importer: _threeSongs),
    netPlayerFetcherProvider.overrideWithValue(fetcher ?? _InstantFetcher()),
    netSyncWaitProvider.overrideWithValue(wait ?? (_) async {}),
    netRecordsFetcherProvider.overrideWithValue(
      recordsFetcher ?? _FakeRecordsFetcher(),
    ),
    netPlaylogFetcherProvider.overrideWithValue(
      playlog ?? FakePlaylogFetcher(),
    ),
  ],
  child: MaterialApp.router(
    theme: buildMaiTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    routerConfig: _router(),
  ),
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SyncScreen)));

/// 「同步」按鈕（跑的時候文字會變成「同步中…」）。
Finder get _syncButton =>
    find.ancestor(of: _text('同步'), matching: find.byType(FilledButton));

/// 按「同步」，並讓馬上成功的玩家資料寫完、走到抓成績那段。
Future<void> _pressSync(WidgetTester tester) async {
  await tester.ensureVisible(_syncButton);
  await tester.tap(_syncButton);
  await _settleRunning(tester);
}

/// 進度圈會一直動，不能 pumpAndSettle：固定推進一小段時間。
Future<void> _settleRunning(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// 兩區的卡片都在（左右滑切換），所以只找正在看的那一張，和卡片以外的東西。
Finder _shown(Finder finder) => _ShownFinder(finder);

class _ShownFinder extends ChainedFinder {
  _ShownFinder(super.parent);

  @override
  String get description => '${parent.describeMatch(Plurality.many)}（正在看的卡片）';

  @override
  Iterable<Element> filter(Iterable<Element> parentCandidates) =>
      parentCandidates.where((element) {
        NetRegion? card;
        NetRegion? viewed;
        element.visitAncestorElements((ancestor) {
          final widget = ancestor.widget;
          if (widget.key case final ValueKey<NetRegion> key) card = key.value;
          if (widget is RegionPager) viewed = widget.region;
          return viewed == null;
        });
        return card == null || card == viewed;
      });
}

Finder _text(String text) => _shown(find.text(text));
Finder _containing(Pattern text) => _shown(find.textContaining(text));
Finder _key(Key key) => _shown(find.byKey(key));

/// 最上面的區域切換。
Finder get _regionPicker => find.byType(Segmented<NetRegion>);

Future<void> _pickRegion(WidgetTester tester, NetRegion region) async {
  await tester.tap(
    find.descendant(of: _regionPicker, matching: _text(region.label)),
  );
  await tester.pump();
}

/// 按登入（或重新登入），回傳假登入頁顯示的區域名稱，再關掉回同步頁。
Future<String> _openLogin(WidgetTester tester, String button) async {
  await tester.tap(_text(button));
  await tester.pumpAndSettle();
  final label = tester
      .widget<Text>(_containing('login:'))
      .data!
      .substring('login:'.length);
  GoRouter.of(tester.element(_containing('login:'))).pop();
  await tester.pumpAndSettle();
  expect(find.byType(SyncScreen), findsOneWidget);
  return label;
}

/// 同 [_openLogin]，但同步正在跑，進度圈不會停。
Future<String> _openLoginRunning(WidgetTester tester) async {
  await tester.tap(_text('登入 maimai DX NET'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  final login = _containing('login:');
  final label = tester.widget<Text>(login).data!.substring('login:'.length);
  GoRouter.of(tester.element(login)).pop();
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return label;
}

final _session = NetSession(
  region: NetRegion.intl,
  cookies: const [
    NetCookie(name: 'userId', value: 'SECRET-VALUE-1'),
    NetCookie(name: 'clal', value: 'SECRET-VALUE-2'),
    NetCookie(name: 'a_very_long_cookie_name_for_wrapping_test', value: 'x'),
  ],
  loggedInAt: DateTime(2026, 12, 22, 21, 5),
);

/// 跟真的一樣：切到那一區，開它的登入頁，登入完存到那一區。沒給是國際版。
void _login(WidgetTester tester, [NetSession? session]) {
  final s = session ?? _session;
  _container(tester).read(netRegionProvider.notifier).select(s.region);
  _loginOnly(tester, s);
}

/// 只登入，不切換正在看的區域。
void _loginOnly(WidgetTester tester, NetSession session) =>
    _container(tester)
        .read(netSessionProvider(session.region).notifier)
        .loggedIn(session);

final _jpSession = NetSession(
  region: NetRegion.jp,
  cookies: const [NetCookie(name: 'userId', value: 'SECRET-VALUE-3')],
  loggedInAt: DateTime(2026, 12, 23, 9, 30),
);

/// 日版重新登入：同一區，新的 session。
NetSession _jpAgain() => NetSession(
  region: NetRegion.jp,
  cookies: _jpSession.cookies,
  loggedInAt: DateTime(2026, 12, 23, 10),
);

void main() {
  testWidgets('沒登入：顯示「尚未登入」和登入按鈕', (tester) async {
    await tester.pumpWidget(_wrap());
    expect(_text('尚未登入'), findsOneWidget);
    expect(_text('登入 maimai DX NET'), findsOneWidget);
    expect(_text('已登入'), findsNothing);
  });

  testWidgets('區域預設是國際版，按登入開國際版的登入頁', (tester) async {
    await tester.pumpWidget(_wrap());
    expect(defaultNetRegion, NetRegion.intl);
    final picker = tester.widget<Segmented<NetRegion>>(_regionPicker);
    expect(picker.value, NetRegion.intl);
    expect([for (final o in picker.options) o.label], ['國際版', '日版']);
    expect(_containing('（國際版）後'), findsOneWidget);

    expect(await _openLogin(tester, '登入 maimai DX NET'), 'intl');
  });

  testWidgets('切到日版開日版登入頁；切回國際版開國際版；選擇會記住', (tester) async {
    await tester.pumpWidget(_wrap());
    await _pickRegion(tester, NetRegion.jp);
    expect(
      tester.widget<Segmented<NetRegion>>(_regionPicker).value,
      NetRegion.jp,
    );
    expect(_containing('（日版）後'), findsOneWidget);
    expect(_container(tester).read(netRegionProvider), NetRegion.jp);

    expect(await _openLogin(tester, '登入 maimai DX NET'), 'jp');
    // 從登入頁回來，選的還是日版
    expect(
      tester.widget<Segmented<NetRegion>>(_regionPicker).value,
      NetRegion.jp,
    );

    await _pickRegion(tester, NetRegion.intl);
    expect(await _openLogin(tester, '登入 maimai DX NET'), 'intl');
  });

  testWidgets('左右滑「尚未登入」的卡片換伺服器，登入開那一區；切換鈕照樣能點', (tester) async {
    await tester.pumpWidget(_wrap());
    NetRegion viewed() => _container(tester).read(netRegionProvider);
    Future<void> swipe(double dx) async {
      await tester.fling(_text('尚未登入'), Offset(dx, 0), 1000);
      await tester.pumpAndSettle();
    }

    await swipe(-300);
    expect(viewed(), NetRegion.jp);
    expect(_containing('（日版）後').hitTestable(), findsOneWidget);
    expect(await _openLogin(tester, '登入 maimai DX NET'), 'jp');

    await swipe(300);
    expect(viewed(), NetRegion.intl);
    expect(_containing('（國際版）後').hitTestable(), findsOneWidget);

    await _pickRegion(tester, NetRegion.jp);
    expect(viewed(), NetRegion.jp);
    expect(_containing('（日版）後').hitTestable(), findsOneWidget);
  });

  testWidgets('登入、清除都不會改變正在看的區域；兩區各自登入，清除只清這一區', (tester) async {
    await tester.pumpWidget(_wrap());
    NetRegion shown() =>
        tester.widget<Segmented<NetRegion>>(_regionPicker).value;
    // 正在看國際版，日版登入了：畫面還是國際版、還沒登入
    _loginOnly(tester, _jpSession);
    await tester.pump();
    expect(shown(), NetRegion.intl);
    expect(_text('尚未登入'), findsOneWidget);
    expect(await _openLogin(tester, '登入 maimai DX NET'), 'intl');

    // 切到日版：已登入，可以再切換，重新登入也是日版
    await _pickRegion(tester, NetRegion.jp);
    expect(_text('已登入'), findsOneWidget);
    expect(await _openLogin(tester, '重新登入'), 'jp');

    _loginOnly(tester, _session);
    await _pickRegion(tester, NetRegion.intl);
    expect(_text('已登入'), findsOneWidget);
    await tester.tap(_text('清除'));
    await tester.pump();
    expect(shown(), NetRegion.intl);
    expect(_text('尚未登入'), findsOneWidget);
    final c = _container(tester);
    expect(c.read(netSessionProvider(NetRegion.intl)), isNull);
    expect(c.read(netSessionProvider(NetRegion.jp)), same(_jpSession));
    await _pickRegion(tester, NetRegion.jp);
    expect(_text('已登入'), findsOneWidget);
  });

  testWidgets('登入後：顯示「已登入」和時間，不顯示 cookie 和網址', (tester) async {
    await tester.pumpWidget(_wrap());
    _login(tester);
    await tester.pump();

    expect(_text('已登入'), findsOneWidget);
    expect(_text('尚未登入'), findsNothing);
    // 切換鈕和「已登入」右邊的標籤
    expect(_text('國際版'), findsNWidgets(2));
    expect(_text('登入時間 21:05'), findsOneWidget);
    for (final internal in ['Cookie', 'userId', 'clal', 'SECRET', 'maimaidx']) {
      expect(_containing(internal), findsNothing, reason: internal);
    }
    expect(tester.takeException(), isNull);

    // 清除後回到未登入
    await tester.tap(_text('清除'));
    await tester.pump();
    expect(_text('尚未登入'), findsOneWidget);
  });

  for (final finished in [true, false]) {
    testWidgets(finished ? '登入完成回來就自動同步' : '取消登入：不會開始同步', (tester) async {
      final fetcher = _FakeFetcher();
      await tester.pumpWidget(_wrap(fetcher: fetcher));
      // 開了登入頁之後同步頁被蓋住，先拿好。
      final container = _container(tester);
      // 重新登入取消時，原本的登入還在，也不能同步。
      if (!finished) {
        _login(tester);
        await tester.pump();
      }
      await tester.tap(_text(finished ? '登入 maimai DX NET' : '重新登入'));
      await tester.pumpAndSettle();
      if (finished) {
        container
            .read(netSessionProvider(NetRegion.intl).notifier)
            .loggedIn(_session);
      }
      GoRouter.of(tester.element(_containing('login:')))
          .pop(finished ? true : null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(fetcher.calls, finished ? [same(_session)] : isEmpty);
      expect(_text('同步中…'), finished ? findsOneWidget : findsNothing);
      if (finished) {
        fetcher.pending.single.completeError(
          const NetFetchException(NetFetchErrorKind.sessionExpired),
        );
        await tester.pumpAndSettle();
      }
    });
  }

  group('同步：玩家資料', () {
    Finder fetchButton() => _syncButton;

    testWidgets('沒登入時沒有按鈕', (tester) async {
      await tester.pumpWidget(_wrap());
      expect(fetchButton(), findsNothing);
    });

    testWidgets('按下去：loading → 顯示玩家名稱和 Rating', (tester) async {
      final fetcher = _FakeFetcher();
      await tester.pumpWidget(_wrap(fetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();

      await tester.tap(fetchButton());
      await tester.pump();
      expect(fetcher.calls, [same(_jpSession)]);
      expect(_text('同步中…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_text('第 1／8 頁'), findsOneWidget);

      // loading 時再按不會重複送
      await tester.tap(_text('同步中…'), warnIfMissed: false);
      await tester.pump();
      expect(fetcher.calls, hasLength(1));

      fetcher.pending.single.complete(
        const NetPlayer(name: 'テストプレイヤー', rating: 15234, title: 'テストの称号'),
      );
      await tester.pump();
      expect(_text('テストプレイヤー'), findsOneWidget);
      expect(_text('テストの称号'), findsOneWidget);
      expect(_text('Rating 15234'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final (kind, text) in [
      (NetFetchErrorKind.sessionExpired, '登入已失效'),
      (NetFetchErrorKind.network, '連不上 maimai DX NET'),
      (NetFetchErrorKind.certificate, '安全憑證'),
      (NetFetchErrorKind.parse, '讀不懂玩家資料頁'),
    ]) {
      testWidgets('錯誤（${kind.name}）顯示清楚的訊息，可以再按', (tester) async {
        final fetcher = _FakeFetcher();
        final records = _FakeRecordsFetcher();
        await tester.pumpWidget(
          _wrap(fetcher: fetcher, recordsFetcher: records),
        );
        _login(tester, _jpSession);
        await tester.pump();

        await tester.tap(fetchButton());
        await tester.pump();
        fetcher.pending.single.completeError(
          NetFetchException(kind, page: NetPageKind.player),
        );
        await tester.pump();
        expect(_key(const Key('sync-player-error')), findsOneWidget);
        expect(_containing(text), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _settleRunning(tester);
        if (kind == NetFetchErrorKind.parse) {
          // 玩家資料頁讀不懂：照樣抓成績
          expect(records.calls, hasLength(1));
          records.calls.single.completer.complete(_fullResult());
          await tester.pumpAndSettle();
          expect(_key(const Key('sync-player-error')), findsOneWidget);
          expect(_key(const Key('sync-records-saved')), findsOneWidget);
          await tester.ensureVisible(fetchButton());
        } else {
          expect(records.calls, isEmpty);
          expect(_text('成績還沒抓，app 裡原本的成績沒有變。'), findsOneWidget);
        }

        await tester.tap(fetchButton());
        await tester.pump();
        expect(fetcher.calls, hasLength(2));
      });
    }

    testWidgets('HTTP 錯誤顯示狀態碼', (tester) async {
      final fetcher = _FakeFetcher();
      await tester.pumpWidget(_wrap(fetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await tester.tap(fetchButton());
      await tester.pump();
      fetcher.pending.single.completeError(
        const NetFetchException(NetFetchErrorKind.http, statusCode: 503),
      );
      await tester.pump();
      expect(_containing('HTTP 503'), findsOneWidget);
    });

    testWidgets('沒料到的例外也不會當掉，顯示未預期的錯誤', (tester) async {
      final fetcher = _FakeFetcher();
      await tester.pumpWidget(_wrap(fetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await tester.tap(fetchButton());
      await tester.pump();
      fetcher.pending.single.completeError(StateError('boom'));
      await tester.pump();
      expect(_containing('未預期的錯誤'), findsOneWidget);
      expect(_containing('boom'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('清除後結果跟著清掉；抓到一半清除，結果丟掉', (tester) async {
      final fetcher = _FakeFetcher();
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(fetcher: fetcher, recordsFetcher: records));
      _login(tester, _jpSession);
      await tester.pump();
      await tester.tap(fetchButton());
      await tester.pump();
      fetcher.pending.single.complete(const NetPlayer(name: 'P1', rating: 1));
      await _settleRunning(tester);
      expect(_text('P1'), findsOneWidget);

      await tester.ensureVisible(_text('清除'));
      await tester.tap(_text('清除'));
      await tester.pump();
      _login(tester, _jpSession);
      await tester.pump();
      expect(_text('P1'), findsNothing);
      // 清除前送出的請求還沒回來：不能並行，等它回來才能再同步
      expect(tester.widget<ButtonStyleButton>(fetchButton()).onPressed, isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pump();
      expect(_containing('日版上一次的工作正在停止'), findsOneWidget);
      records.calls.single.completer.complete(
        const NetRecordsResult(pages: []),
      );
      await tester.pump();
      expect(_key(const Key('sync-other-job')), findsNothing);

      // 抓到一半這一區換 session
      await tester.ensureVisible(fetchButton());
      await tester.tap(fetchButton());
      await tester.pump();
      _login(tester, _jpAgain());
      await tester.pump();
      fetcher.pending.last.complete(const NetPlayer(name: 'OLD', rating: 2));
      await tester.pump();
      expect(_text('OLD'), findsNothing);
      expect(_container(tester).read(netPlayerProvider(NetRegion.jp)), isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('同步：成績', () {
    Finder recordsButton() => _syncButton;
    final specs = netRecordPages;

    bool enabled(WidgetTester tester, Finder f) =>
        tester.widget<ButtonStyleButton>(f).onPressed != null;

    testWidgets('沒登入時沒有按鈕', (tester) async {
      await tester.pumpWidget(_wrap());
      expect(recordsButton(), findsNothing);
    });

    testWidgets('按下去：顯示第幾頁／共幾頁，完成後只顯示更新幾筆', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();

      await _pressSync(tester);
      expect(fetcher.calls, hasLength(1));
      final call = fetcher.calls.single;
      expect(call.session, same(_jpSession));
      expect(_text('同步中…'), findsOneWidget);
      // 玩家資料抓完了，成績第一頁還沒回報進度
      expect(_text('Rating 283'), findsOneWidget);
      expect(_text('第 2／8 頁'), findsOneWidget);

      // 抓成績中再按不會重複送
      await tester.tap(_text('同步中…'), warnIfMissed: false);
      await tester.pump();
      expect(fetcher.calls, hasLength(1));

      call.onPageStart!(0, specs[0]);
      await tester.pump();
      expect(_text('第 2／8 頁'), findsOneWidget);
      call.onPageDone!(_recordPage(specs[0], played: 3, unplayed: 2));
      call.onPageStart!(1, specs[1]);
      await tester.pump();
      expect(_text('第 3／8 頁'), findsOneWidget);

      final pages = [
        _recordPage(specs[0], played: 3, unplayed: 2),
        _recordPage(specs[1], played: 4),
        _recordPage(specs[2], played: 2, unplayed: 1),
        _recordPage(specs[3], played: 1, unplayed: 1),
        _recordPage(specs[4], unplayed: 1),
      ];
      call.completer.complete(NetRecordsResult(pages: pages));
      await tester.pumpAndSettle();

      expect(_key(const Key('sync-records-result')), findsOneWidget);
      expect(_containing('BASIC'), findsNothing);
      expect(_text('宴的成績頁讀不懂，這次沒有更新'), findsOneWidget);
      // 對曲名：只有 MASTER 的 Song 0～2 對得到
      expect(_key(const Key('sync-records-unmatched')), findsOneWidget);
      expect(_text('有 9 筆成績還沒有歌曲資料，暫時不算進 Rating。'), findsOneWidget);
      expect(_containing('Song'), findsNothing);
      expect(_text('已更新 10 筆成績'), findsOneWidget);
      expect(_key(const Key('sync-progress')), findsNothing);
      expect(_key(const Key('sync-records-error')), findsNothing);
      expect(enabled(tester, recordsButton()), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('對不到的譜面都沒有成績：不影響 Rating，不用說', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      fetcher.calls.single.completer.complete(
        NetRecordsResult(
          pages: [
            for (final spec in netRecordPages)
              NetRecordPageResult(
                spec: spec,
                records: [
                  for (final category in ['NEW & GENRE™', 'maimai'])
                    NetRecord(
                      title: 'Link',
                      difficulty: spec.difficulty,
                      type: 'std',
                      level: '12',
                      category: category,
                    ),
                ],
              ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(_text('已更新 0 筆成績'), findsOneWidget);
      expect(_key(const Key('sync-records-unmatched')), findsNothing);
      expect(_containing('Link'), findsNothing);
    });

    testWidgets('中途登入失效：顯示錯誤和已抓到的部分，可以再按', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);

      fetcher.calls.single.completer.complete(
        NetRecordsResult(
          pages: [
            _recordPage(specs[0], played: 2),
            _recordPage(specs[1], played: 1),
          ],
          error: const NetFetchException(NetFetchErrorKind.sessionExpired),
        ),
      );
      await tester.pump();
      expect(_key(const Key('sync-records-error')), findsOneWidget);
      expect(_containing('登入已失效'), findsOneWidget);
      expect(_containing('成績抓到 2／6 頁'), findsOneWidget);
      expect(_text('這次的成績沒有存進 app，原本的資料沒有變。'), findsOneWidget);
      expect(_key(const Key('sync-records-result')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pump();
      await _pressSync(tester);
      expect(fetcher.calls, hasLength(2));
      // 重新開始時舊的結果清掉
      expect(_key(const Key('sync-records-error')), findsNothing);
    });

    testWidgets('解析失敗講的是成績清單頁；第一頁就失敗不顯示頁數', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      fetcher.calls.single.completer.complete(
        const NetRecordsResult(
          pages: [],
          error: NetFetchException(
            NetFetchErrorKind.parse,
            page: NetPageKind.records,
          ),
        ),
      );
      await tester.pump();
      expect(_text('讀不懂成績清單頁，官方網頁可能改版了。'), findsOneWidget);
      expect(_key(const Key('sync-records-result')), findsNothing);
    });

    testWidgets('fetcher 丟出沒料到的例外也不會當掉', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      fetcher.calls.single.completer.completeError(StateError('boom'));
      await tester.pump();
      expect(_containing('未預期的錯誤'), findsOneWidget);
      expect(_containing('boom'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('玩家資料抓完、等 2 秒才抓成績；全程只有一個請求在跑', (tester) async {
      final playerFetcher = _FakeFetcher();
      final fetcher = _FakeRecordsFetcher();
      final waits = <Duration>[];
      final gate = Completer<void>();
      await tester.pumpWidget(
        _wrap(
          fetcher: playerFetcher,
          recordsFetcher: fetcher,
          wait: (d) {
            waits.add(d);
            return gate.future;
          },
        ),
      );
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      final c = _container(tester);
      // 直接呼叫 notifier 也不會並行
      await c.read(netRecordsProvider(NetRegion.jp).notifier).fetch();
      expect(fetcher.calls, isEmpty);
      expect(waits, isEmpty);

      playerFetcher.pending.single.complete(
        const NetPlayer(name: 'P', rating: 1),
      );
      await _settleRunning(tester);
      // 中間等待時還是「同步中」：不能再按、不能匯入
      expect(waits, [netRecordPageInterval]);
      expect(fetcher.calls, isEmpty);
      expect(_text('同步中…'), findsOneWidget);
      expect(c.read(syncBusyProvider), isTrue);
      await c.read(netSyncProvider(NetRegion.jp).notifier).sync();
      expect(playerFetcher.calls, hasLength(1));

      gate.complete();
      await _settleRunning(tester);
      expect(fetcher.calls, hasLength(1));
      fetcher.calls.single.completer.complete(_fullResult());
      await tester.pumpAndSettle();
      expect(enabled(tester, recordsButton()), isTrue);
      expect(c.read(syncBusyProvider), isFalse);
    });

    testWidgets('等待的時候清除登入：不再抓成績', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      final gate = Completer<void>();
      await tester.pumpWidget(
        _wrap(recordsFetcher: fetcher, wait: (_) => gate.future),
      );
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      await tester.ensureVisible(_text('清除'));
      await tester.tap(_text('清除'));
      await tester.pump();
      _login(tester, _jpAgain());
      gate.complete();
      await tester.pumpAndSettle();
      expect(fetcher.calls, isEmpty);
      expect(_container(tester).read(netSyncProvider(NetRegion.jp)), isFalse);
      expect(enabled(tester, recordsButton()), isTrue);
    });

    testWidgets('抓到一半清除：取消後面的請求、結果丟掉', (tester) async {
      final fetcher = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: fetcher));
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      final call = fetcher.calls.single;
      expect(call.isCancelled!(), isFalse);

      await tester.ensureVisible(_text('清除'));
      await tester.tap(_text('清除'));
      await tester.pump();
      expect(call.isCancelled!(), isTrue);

      // 重新登入（新的 session 物件）
      _login(tester, _jpAgain());
      await tester.pump();
      // 舊的呼叫還在跑：進度與結果都不能寫到新的 session
      call.onPageStart!(1, specs[1]);
      call.onPageDone!(_recordPage(specs[0], played: 1));
      call.completer.complete(
        NetRecordsResult(pages: [_recordPage(specs[0], played: 1)]),
      );
      await tester.pump();
      expect(_container(tester).read(netRecordsProvider(NetRegion.jp)), isNull);
      expect(_key(const Key('sync-records-result')), findsNothing);
      expect(_text('同步中…'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('兩區同時登入', () {
    final notice = _key(const Key('sync-other-job'));
    bool canSync(WidgetTester tester) =>
        tester.widget<ButtonStyleButton>(_syncButton).onPressed != null;

    Future<void> show(WidgetTester tester, NetRegion region) async {
      await _pickRegion(tester, region);
      await _settleRunning(tester);
    }

    void tall(WidgetTester tester) {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('同步日版途中切到國際版、登入國際版：日版跑完寫進日版，國際版不顯示日版的東西', (tester) async {
      tall(tester);
      final db = openTestDatabase();
      addTearDown(db.close);
      final player = _FakeFetcher();
      final records = _FakeRecordsFetcher();
      final playlog = FakePlaylogFetcher();
      await tester.pumpWidget(
        _wrap(
          db: db,
          fetcher: player,
          recordsFetcher: records,
          playlog: playlog,
        ),
      );
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);

      // 玩家資料還在抓就切走：國際版還沒登入，也看得到正在同步日版
      await show(tester, NetRegion.intl);
      expect(_text('正在同步日版，完成後才能同步國際版。'), findsOneWidget);
      expect(_text('尚未登入'), findsOneWidget);
      expect(_key(const Key('sync-progress')), findsNothing);

      // 登入國際版不會打斷日版
      expect(await _openLoginRunning(tester), 'intl');
      _loginOnly(tester, _session);
      player.pending.single.complete(
        const NetPlayer(name: 'JPNAME', rating: 283),
      );
      await _settleRunning(tester);
      expect(records.calls.single.session, same(_jpSession));
      expect(records.calls.single.isCancelled!(), isFalse);
      expect(_text('已登入'), findsOneWidget);
      expect(notice, findsOneWidget);
      expect(_text('同步中…'), findsNothing);
      expect(canSync(tester), isFalse);
      for (final key in ['sync-progress', 'sync-player-result']) {
        expect(_key(Key(key)), findsNothing);
      }
      // 直接呼叫也不會並行
      final c = _container(tester);
      await c.read(netSyncProvider(NetRegion.intl).notifier).sync();
      await c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
      await c.read(netRecordsProvider(NetRegion.intl).notifier).fetch();
      expect(player.calls, hasLength(1));
      expect(records.calls, hasLength(1));

      // 切回日版看得到進度，再切走
      await show(tester, NetRegion.jp);
      expect(notice, findsNothing);
      expect(_text('第 2／8 頁'), findsOneWidget);
      await show(tester, NetRegion.intl);

      records.calls.single.completer.complete(_fullResult());
      await tester.pumpAndSettle();
      expect(playlog.calls, 1);
      expect(notice, findsNothing);
      expect(canSync(tester), isTrue);
      for (final key in [
        'sync-player-result',
        'sync-records-result',
        'sync-plays-result',
        'sync-rating-compare',
      ]) {
        expect(_key(Key(key)), findsNothing, reason: key);
      }
      expect(_text('JPNAME'), findsNothing);
      expect(await db.recordsDao.hasBestRecords(NetRegion.jp), isTrue);
      expect(await db.recordsDao.hasBestRecords(NetRegion.intl), isFalse);
      expect(await db.userDao.playerProfile(NetRegion.intl), isNull);

      // 日版的結果還在，寫進去的資料也重讀了
      await show(tester, NetRegion.jp);
      expect(_key(const Key('sync-records-saved')), findsOneWidget);
      expect(_text('Rating 核對（日版）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('兩區都登入：各自同步寫進各自那一區；清除只清一區', (tester) async {
      tall(tester);
      final db = openTestDatabase();
      addTearDown(db.close);
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(db: db, recordsFetcher: records));
      _login(tester);
      _login(tester, _jpSession);
      await tester.pump();
      for (final (region, played) in [(NetRegion.jp, 1), (NetRegion.intl, 2)]) {
        await show(tester, region);
        await _pressSync(tester);
        expect(records.calls.last.session.region, region);
        records.calls.last.completer.complete(
          _fullResult(masterPlayed: played),
        );
        await tester.pumpAndSettle();
        expect(_text('已更新 $played 筆成績'), findsOneWidget);
      }
      for (final (region, played) in [(NetRegion.jp, 1), (NetRegion.intl, 2)]) {
        final rows = await db.recordsDao.bestRecordsWithCharts(region);
        expect(rows, hasLength(played));
      }

      // 正在看國際版：清除國際版，日版的登入和結果都還在
      await tester.tap(_text('清除'));
      await tester.pumpAndSettle();
      expect(_text('尚未登入'), findsOneWidget);
      await show(tester, NetRegion.jp);
      expect(_text('已登入'), findsOneWidget);
      expect(_text('已更新 1 筆成績'), findsOneWidget);
      expect(canSync(tester), isTrue);
    });

    testWidgets('日版同步途中清除日版、切到國際版：等日版的請求回來才能同步', (tester) async {
      tall(tester);
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(recordsFetcher: records));
      _login(tester);
      _login(tester, _jpSession);
      await tester.pump();
      await _pressSync(tester);
      await tester.tap(_text('清除'));
      await show(tester, NetRegion.intl);
      expect(_text('日版上一次的工作正在停止，停下來才能再同步。'), findsOneWidget);
      expect(canSync(tester), isFalse);
      expect(_container(tester).read(syncBusyProvider), isTrue);

      records.calls.single.completer.complete(_fullResult());
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(canSync(tester), isTrue);
    });

    testWidgets('診斷版正在存日版的頁面：國際版不能同步也不能存，不顯示日版的進度', (tester) async {
      tall(tester);
      final dumper = _FakeDumper();
      await tester.pumpWidget(_wrap(dumper: dumper));
      _login(tester);
      _login(tester, _jpSession);
      await tester.pump();
      final button = _shown(find.widgetWithText(FilledButton, '存下單曲頁'));
      await tester.tap(button);
      await show(tester, NetRegion.intl);
      expect(_text('正在存下日版的頁面，完成後才能同步國際版。'), findsOneWidget);
      expect(_key(const Key('sync-dump-progress')), findsNothing);
      expect(canSync(tester), isFalse);
      expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);
      expect(_container(tester).read(syncBusyProvider), isTrue);
      expect(dumper.isCancelled!(), isFalse);

      dumper.completer.complete(const NetDumpResult(savedFiles: ['a.html']));
      await tester.pumpAndSettle();
      expect(_key(const Key('sync-dump-saved')), findsNothing);
      expect(canSync(tester), isTrue);
    });
  });

  group('存下單曲頁（診斷版）', () {
    final button = find.widgetWithText(FilledButton, '存下單曲頁');

    bool enabled(WidgetTester tester, String label) =>
        tester
            .widget<ButtonStyleButton>(find.widgetWithText(FilledButton, label))
            .onPressed !=
        null;

    Future<void> press(WidgetTester tester, _FakeDumper dumper) async {
      tester.view.physicalSize = const Size(400, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(dumper: dumper));
      _login(tester);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
    }

    testWidgets('預設關閉：沒有按鈕，直接呼叫 notifier 也不會執行', (tester) async {
      final dumper = _FakeDumper();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...testAppOverrides(importer: _threeSongs),
            netPageDumperProvider.overrideWithValue(dumper),
          ],
          child: MaterialApp.router(
            theme: buildMaiTheme(),
            routerConfig: _router(),
          ),
        ),
      );
      _login(tester);
      await tester.pump();
      expect(netDumpBuildFlag, isFalse);
      expect(_syncButton, findsOneWidget);
      expect(_containing('存下'), findsNothing);
      await _container(tester)
          .read(netDumpProvider(NetRegion.intl).notifier)
          .dump();
      expect(dumper.calls, isEmpty);
      expect(_container(tester).read(netDumpProvider(NetRegion.intl)), isNull);
    });

    testWidgets('開啟：進度 → 寫出存了幾頁；抓的時候別的按鈕不能按', (tester) async {
      final dumper = _FakeDumper();
      await press(tester, dumper);
      expect(dumper.calls, [same(_session)]);
      expect(_text('準備中…'), findsOneWidget);
      expect(enabled(tester, '同步'), isFalse);
      // 直接呼叫也不會並行
      final c = _container(tester);
      await c.read(netSyncProvider(NetRegion.intl).notifier).sync();
      await c.read(netPlayerProvider(NetRegion.intl).notifier).fetch();
      await c.read(netRecordsProvider(NetRegion.intl).notifier).fetch();
      await c.read(netDumpProvider(NetRegion.intl).notifier).dump();
      expect(c.read(netPlayerProvider(NetRegion.intl)), isNull);
      expect(c.read(netRecordsProvider(NetRegion.intl)), isNull);
      expect(dumper.calls, hasLength(1));

      dumper.onPageStart!(2, 9, '單曲頁 1');
      await tester.pump();
      expect(_text('第 3／9 頁（單曲頁 1），每頁間隔 2 秒'), findsOneWidget);

      dumper.completer.complete(
        NetDumpResult(savedFiles: netDumpFileNames(NetRegion.intl)),
      );
      await tester.pump();
      expect(_text('已存下 9 頁，全部完成。'), findsOneWidget);
      expect(_key(const Key('sync-dump-progress')), findsNothing);
      expect(enabled(tester, '存下單曲頁'), isTrue);
      expect(enabled(tester, '同步'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('部分失敗：寫出存了幾頁和哪一頁失敗', (tester) async {
      final dumper = _FakeDumper();
      await press(tester, dumper);
      dumper.completer.complete(
        const NetDumpResult(
          savedFiles: ['a.html', 'b.html'],
          failures: [NetDumpFailure('Rating 對象曲頁', '官方伺服器回應異常')],
        ),
      );
      await tester.pump();
      expect(_text('已存下 2 頁，有些頁沒存到：'), findsOneWidget);
      expect(_text('Rating 對象曲頁：官方伺服器回應異常'), findsOneWidget);
      expect(_containing('已停止'), findsNothing);
    });

    testWidgets('登入失效：寫出原因和已停止；例外也不會當掉', (tester) async {
      final dumper = _FakeDumper();
      await press(tester, dumper);
      dumper.completer.complete(
        const NetDumpResult(
          failures: [NetDumpFailure('最近遊玩紀錄', '登入已失效')],
          stopped: true,
        ),
      );
      await tester.pump();
      expect(_text('一頁都沒有存下來。'), findsOneWidget);
      expect(_text('最近遊玩紀錄：登入已失效'), findsOneWidget);
      expect(_text('已停止，後面的頁沒有抓。'), findsOneWidget);

      await tester.tap(button);
      await tester.pump();
      dumper.completer.completeError(StateError('boom'));
      await tester.pump();
      expect(_containing('未預期的錯誤'), findsOneWidget);
      expect(_containing('boom'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('抓到一半清除登入：取消，結果丟掉', (tester) async {
      final dumper = _FakeDumper();
      await press(tester, dumper);
      expect(dumper.isCancelled!(), isFalse);
      await tester.tap(_text('清除'));
      await tester.pump();
      expect(dumper.isCancelled!(), isTrue);
      dumper.completer.complete(const NetDumpResult(savedFiles: ['a.html']));
      await tester.pump();
      expect(_container(tester).read(netDumpProvider(NetRegion.intl)), isNull);
    });
  });

  group('最近遊玩紀錄', () {
    final button = _syncButton;
    final played = DateTime.utc(2026, 12, 20, 12);

    Future<void> sync(WidgetTester tester, FakePlaylogFetcher playlog) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(
        _wrap(textScale: 1.3, recordsFetcher: records, playlog: playlog),
      );
      _login(tester);
      await tester.pumpAndSettle();
      expect(_containing('官方只提供最近 50 筆'), findsOneWidget);
      await _pressSync(tester);
      records.calls.single.completer.complete(_fullResult());
    }

    testWidgets('成績先顯示，遊玩紀錄抓完再顯示筆數', (tester) async {
      final gate = Completer<List<NetPlay>?>();
      await sync(tester, FakePlaylogFetcher(() => gate.future));
      // 還在跑，進度圈會一直動，不能 pumpAndSettle
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(_key(const Key('sync-records-saved')), findsOneWidget);
      expect(_text('第 8／8 頁'), findsOneWidget);
      expect(_key(const Key('sync-plays-result')), findsNothing);
      expect(button, findsNothing);

      gate.complete([
        netPlay('Song 0', playedAt: played),
        netPlay('ない曲', track: 2, playedAt: played),
      ]);
      await tester.pumpAndSettle();
      expect(_text('新增 2 筆遊玩紀錄'), findsOneWidget);
      expect(button, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('遊玩紀錄失敗：成績照樣顯示已存', (tester) async {
      await sync(
        tester,
        FakePlaylogFetcher(
          () => Future.error(
            const NetFetchException(
              NetFetchErrorKind.parse,
              page: NetPageKind.playlog,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_key(const Key('sync-records-saved')), findsOneWidget);
      expect(_key(const Key('sync-records-error')), findsNothing);
      expect(_key(const Key('sync-plays-error')), findsOneWidget);
      expect(_text('遊玩紀錄：讀不懂最近遊玩紀錄頁，官方網頁可能改版了。'), findsOneWidget);
      expect(_text('成績已經存好了，只有這次的遊玩紀錄沒有存。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('遊玩次數（同步的最後一段）', () {
    final progress = _key(const Key('play-stats-progress'));
    final result = _key(const Key('play-stats-result'));

    /// 三首有成績的 MASTER，都有 idx。
    NetRecordsResult listed() => NetRecordsResult(
      pages: [
        for (final spec in netRecordPages)
          NetRecordPageResult(
            spec: spec,
            records: [
              if (spec.difficulty == 'master')
                for (var i = 0; i < 3; i++)
                  listRow('Song $i', achievement: 1000000 - i),
            ],
          ),
      ],
    );

    /// 同步到開始抓第一首的單曲頁。每一首都要等 [gates] 裡自己的那個。
    Future<FakeMusicDetailSource> start(
      WidgetTester tester,
      List<Completer<void>> gates, {
      Size size = const Size(400, 3000),
      double textScale = 1.0,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final site = FakeMusicDetailSource();
      site.detail = (_) async {
        final gate = Completer<void>();
        gates.add(gate);
        await gate.future;
        return null;
      };
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(
        _wrap(recordsFetcher: records, musicDetail: site, textScale: textScale),
      );
      _login(tester);
      await tester.pump();
      unawaited(
        _container(tester)
            .read(netSyncProvider(NetRegion.intl).notifier)
            .sync(),
      );
      await _settleRunning(tester);
      records.calls.single.completer.complete(listed());
      await _settleRunning(tester);
      return site;
    }

    testWidgets('成績先顯示完成，再顯示第幾首；停止後顯示剩幾首', (tester) async {
      final gates = <Completer<void>>[];
      final site = await start(tester, gates);
      expect(_text('成績已經存好了，正在補遊玩次數。'), findsOneWidget);
      expect(_key(const Key('sync-records-saved')), findsOneWidget);
      expect(_key(const Key('sync-plays-result')), findsOneWidget);
      expect(_key(const Key('sync-progress')), findsNothing);
      expect(_text('遊玩次數：已抓 0／3 首'), findsOneWidget);
      expect(_containing('最多抓 3 分鐘'), findsOneWidget);
      expect(_text('同步中…'), findsOneWidget);

      gates.last.complete();
      await _settleRunning(tester);
      expect(_text('遊玩次數：已抓 1／3 首'), findsOneWidget);

      await tester.tap(_text('停止'));
      await tester.pump();
      expect(_text('停止中…'), findsOneWidget);
      gates.last.complete();
      await tester.pumpAndSettle();
      expect(site.details, hasLength(2));
      expect(progress, findsNothing);
      expect(result, findsOneWidget);
      expect(_text('遊玩次數：抓了 2 首'), findsOneWidget);
      expect(_text('已停止，還剩 1 首，下次同步接著抓。'), findsOneWidget);
      expect(_key(const Key('play-stats-error')), findsNothing);
      expect(_syncButton, findsOneWidget);
    });

    testWidgets('失敗：寫明成績不受影響，成績那段沒有錯誤', (tester) async {
      final gates = <Completer<void>>[];
      await start(tester, gates);
      gates.last.completeError(
        const NetFetchException(NetFetchErrorKind.sessionExpired),
      );
      await tester.pumpAndSettle();
      expect(_containing('遊玩次數：登入已失效'), findsOneWidget);
      expect(_text('成績已經存好了，不受影響。'), findsOneWidget);
      expect(_text('還剩 3 首，下次同步接著抓。'), findsOneWidget);
      expect(_key(const Key('sync-records-error')), findsNothing);
      expect(_key(const Key('sync-records-saved')), findsOneWidget);
    });

    testWidgets('清除登入：進度收掉，請求回來後就沒有工作了', (tester) async {
      final gates = <Completer<void>>[];
      await start(tester, gates);
      await tester.tap(_text('清除'));
      await _settleRunning(tester);
      expect(progress, findsNothing);
      expect(_text('國際版上一次的工作正在停止，停下來才能再同步。'), findsOneWidget);
      gates.last.complete();
      await tester.pumpAndSettle();
      expect(_key(const Key('sync-other-job')), findsNothing);
      expect(result, findsNothing);
    });

    testWidgets('「補抓遊玩次數」正在跑：同步頁說明不能同步，不顯示它的進度和結果', (tester) async {
      final gates = <Completer<void>>[];
      final site = await start(tester, gates);
      gates.last.completeError(
        const NetFetchException(NetFetchErrorKind.network),
      );
      await tester.pumpAndSettle();
      expect(result, findsOneWidget);
      site.list = (_) => listed().pages[3].records;
      unawaited(
        _container(tester)
            .read(netPlayStatsProvider(NetRegion.intl).notifier)
            .fetchAll(),
      );
      await _settleRunning(tester);
      expect(_text('正在抓國際版的遊玩次數，完成或停止後才能同步。'), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(_syncButton).onPressed, isNull);
      expect(progress, findsNothing);
      gates.last.completeError(
        const NetFetchException(NetFetchErrorKind.network),
      );
      await tester.pumpAndSettle();
      expect(result, findsNothing);
      expect(_key(const Key('sync-other-job')), findsNothing);
    });

    testWidgets('360x640、字級 1.3 倍不溢出（抓的時候和失敗後）', (tester) async {
      final gates = <Completer<void>>[];
      await start(tester, gates, size: const Size(360, 640), textScale: 1.3);
      Future<void> scroll() async {
        for (final dy in [-300.0, -300.0, -300.0, 900.0]) {
          await tester.drag(find.byType(Scrollable).first, Offset(0, dy));
          await _settleRunning(tester);
          expect(tester.takeException(), isNull);
        }
      }

      expect(progress, findsOneWidget);
      await scroll();
      gates.last.completeError(
        const NetFetchException(NetFetchErrorKind.http, statusCode: 503),
      );
      await _settleRunning(tester);
      await scroll();
    });
  });

  group('Rating 核對', () {
    final card = _key(const Key('sync-rating-compare'));

    testWidgets('同步完：並列兩個 Rating 和差值；清除登入後還在', (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final player = _FakeFetcher();
      final records = _FakeRecordsFetcher();
      await tester.pumpWidget(_wrap(fetcher: player, recordsFetcher: records));
      _login(tester, _jpSession);
      await tester.pumpAndSettle();
      expect(card, findsNothing);

      // 玩家資料頁讀不懂：成績照樣存，官方 Rating 先空著
      await _pressSync(tester);
      player.pending.single.completeError(
        const NetFetchException(
          NetFetchErrorKind.parse,
          page: NetPageKind.player,
        ),
      );
      await _settleRunning(tester);
      records.calls.single.completer.complete(_fullResult());
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      expect(_text('Rating 核對（日版）'), findsOneWidget);
      // 13.0 × 100% × 21.6 = 280
      expect(_text('280'), findsOneWidget);
      expect(_text('還沒抓'), findsOneWidget);

      await _pressSync(tester);
      player.pending.last.complete(const NetPlayer(name: 'P', rating: 283));
      await _settleRunning(tester);
      records.calls.last.completer.complete(_fullResult());
      await tester.pumpAndSettle();
      expect(_text('283'), findsOneWidget);
      expect(_text('-3'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 清除後還是看日版；切到國際版沒有成績，不能顯示日版的
      await tester.tap(_text('清除'));
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      await _pickRegion(tester, NetRegion.intl);
      expect(card, findsNothing);
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    });
  });

  testWidgets('同步完在 360x640、字級 1.3 倍不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final player = _FakeFetcher();
    final records = _FakeRecordsFetcher();
    await tester.pumpWidget(
      _wrap(textScale: 1.3, fetcher: player, recordsFetcher: records),
    );
    _login(tester);
    await tester.pumpAndSettle();
    final c = _container(tester);
    unawaited(c.read(netSyncProvider(NetRegion.intl).notifier).sync());
    await tester.pump();
    player.pending.single.complete(
      const NetPlayer(name: 'ＡＢＣＤＥＦＧＨ', rating: 15234),
    );
    await _settleRunning(tester);
    records.calls.single.completer.complete(_fullResult());
    await tester.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(_key(const Key('sync-rating-compare')), findsOneWidget);
  });

  testWidgets('抓完但沒有歌曲資料：顯示沒存進去的原因', (tester) async {
    final fetcher = _FakeRecordsFetcher();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testAppOverrides(
            importer: (_) async => const CatalogImportResult(
              status: CatalogImportStatus.failed,
              dataVersion: null,
            ),
          ),
          netPlayerFetcherProvider.overrideWithValue(_InstantFetcher()),
          netSyncWaitProvider.overrideWithValue((_) async {}),
          netRecordsFetcherProvider.overrideWithValue(fetcher),
        ],
        child: MaterialApp.router(
          theme: buildMaiTheme(),
          routerConfig: _router(),
        ),
      ),
    );
    _login(tester, _jpSession);
    await tester.pump();
    await _pressSync(tester);
    fetcher.calls.single.completer.complete(_fullResult());
    await tester.pumpAndSettle();
    expect(_key(const Key('sync-records-save-error')), findsOneWidget);
    expect(_containing('沒有歌曲資料'), findsOneWidget);
    expect(_text('這次的成績沒有存進 app，原本的資料沒有變。'), findsOneWidget);
    expect(_key(const Key('sync-records-saved')), findsNothing);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('360x640、字級 $scale 倍兩種狀態都不溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(textScale: scale));
      expect(tester.takeException(), isNull);
      _login(tester);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_text('重新登入'), findsOneWidget);
    });
  }
}
