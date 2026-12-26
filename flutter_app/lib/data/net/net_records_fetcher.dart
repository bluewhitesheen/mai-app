/// 用登入 session 抓各難度的最佳成績（T14）。
///
/// 抓的頁面：成績清單「依類別」的全部類別（`genre=99`），每個難度一頁，
/// BASIC～Re:MASTER 共 5 頁，最後抓宴（`diff=10`）。
///
/// 規則：
/// - 依序一頁一頁抓，**不並行、不重試**；兩個請求之間至少等
///   [netRecordPageInterval]（上一頁的回應收完才開始算）。
/// - 宴解析失敗就略過，其他錯誤或登入失效就停，回傳已抓到的頁面和錯誤
///   （[NetRecordsResult.error]），不丟例外。
/// - [NetRecordsFetcher.fetchRecords] 的 `isCancelled` 回 true（例如使用者清除
///   登入）就不再送下一個請求。
/// - 只抓和解析，不寫資料庫（寫入在 `data/sync/sync_writer.dart`）。
/// - 網址已用日版實機確認（2026-12-23）：每頁約 1.4 MB，BASIC～MASTER 各列出
///   1597 個譜面（曲 × 類型），Re:MASTER 152 個。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../songs/catalog.dart';
import '../songs/song_matcher.dart';
import 'net_client.dart';
import 'net_record_parser.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 兩個請求之間最少的間隔。
const Duration netRecordPageInterval = Duration(seconds: 2);

/// 成績清單頁的路徑（query 見 [NetRecordPageSpec.query]）。
const String netRecordListPath = '/maimai-mobile/record/musicGenre/search/';

/// 全部類別。
const String netRecordAllGenres = '99';

/// 一個難度的成績清單頁。
class NetRecordPageSpec {
  const NetRecordPageSpec({
    required this.difficulty,
    required this.diffParam,
    required this.label,
    this.genre = netRecordAllGenres,
  });

  /// `DifficultyCode`（`basic`…`remaster`）。
  final String difficulty;

  /// 網址的 `diff` 參數。
  final String diffParam;

  /// 畫面上顯示的名稱。
  final String label;

  /// 網址的 `genre` 參數。
  final String genre;

  Map<String, String> get query => {'genre': genre, 'diff': diffParam};

  @override
  String toString() => 'NetRecordPageSpec($difficulty)';
}

/// 宴放在五個必要難度之後，解析失敗時保留原有成績。
const netUtagePage = NetRecordPageSpec(
  difficulty: DifficultyCode.utage,
  diffParam: '10',
  label: '宴',
);
const netAllRecordPages = [...netRecordPages, netUtagePage];
const utagePageWarning = '宴的成績頁讀不懂，這次沒有更新';

const List<NetRecordPageSpec> netRecordPages = [
  NetRecordPageSpec(
    difficulty: DifficultyCode.basic,
    diffParam: '0',
    label: 'BASIC',
  ),
  NetRecordPageSpec(
    difficulty: DifficultyCode.advanced,
    diffParam: '1',
    label: 'ADVANCED',
  ),
  NetRecordPageSpec(
    difficulty: DifficultyCode.expert,
    diffParam: '2',
    label: 'EXPERT',
  ),
  NetRecordPageSpec(
    difficulty: DifficultyCode.master,
    diffParam: '3',
    label: 'MASTER',
  ),
  NetRecordPageSpec(
    difficulty: DifficultyCode.remaster,
    diffParam: '4',
    label: 'Re:MASTER',
  ),
];

/// 一個難度抓到的結果。
class NetRecordPageResult {
  const NetRecordPageResult({required this.spec, required this.records});

  final NetRecordPageSpec spec;

  /// 頁面上列出的每一首（含沒玩過的）。
  final List<NetRecord> records;

  /// 有成績（玩過）的筆數。
  int get playedCount => records.where((r) => r.played).length;

  @override
  String toString() =>
      'NetRecordPageResult(${spec.difficulty}, ${records.length})';
}

/// 一次「抓取成績」的結果。中途出錯時 [pages] 是出錯前抓完的頁面。
class NetRecordsResult {
  const NetRecordsResult({required this.pages, this.error});

  final List<NetRecordPageResult> pages;

  /// null 表示沒有出錯（但被取消時也是 null，[pages] 可能不完整）。
  final NetFetchException? error;

  int get recordCount => pages.fold(0, (n, p) => n + p.records.length);
  int get playedCount => pages.fold(0, (n, p) => n + p.playedCount);

  @override
  String toString() =>
      'NetRecordsResult(${pages.length} pages'
      '${error == null ? '' : ', $error'})';
}

/// 抓成績的介面（測試時換成假的）。
abstract interface class NetRecordsFetcher {
  /// 依序抓 [netRecordPages]。不丟 [NetFetchException]，錯誤放在
  /// [NetRecordsResult.error]。
  ///
  /// [onPageStart] 在每一頁送出請求前呼叫（第幾頁從 0 起算）；[onPageDone]
  /// 在每一頁解析完呼叫。[isCancelled] 回 true 就不再送下一個請求。
  Future<NetRecordsResult> fetchRecords(
    NetSession session, {
    void Function(int index, NetRecordPageSpec spec)? onPageStart,
    void Function(NetRecordPageResult page)? onPageDone,
    bool Function()? isCancelled,
  });
}

/// 正式的實作：dio（[NetClient]）＋ [parseNetRecordPage]。
class HttpNetRecordsFetcher implements NetRecordsFetcher {
  HttpNetRecordsFetcher({
    this.bundle,
    NetClient Function(NetSession session, List<int>? extraPem)? clientFor,
    Future<void> Function(Duration)? wait,
    this.pages = netAllRecordPages,
  }) : _clientFor = clientFor ?? _defaultClient,
       _wait = wait ?? Future<void>.delayed;

  /// 讀憑證 asset 用；null 用 [rootBundle]。
  final AssetBundle? bundle;

  /// 要抓的頁面（測試可以換）。
  final List<NetRecordPageSpec> pages;

  final NetClient Function(NetSession, List<int>?) _clientFor;

  /// 等待用（測試換成假的，記下等了多久、不真的等）。
  final Future<void> Function(Duration) _wait;

  static NetClient _defaultClient(NetSession session, List<int>? extraPem) =>
      NetClient.forSession(session, extraPem: extraPem);

  @override
  Future<NetRecordsResult> fetchRecords(
    NetSession session, {
    void Function(int index, NetRecordPageSpec spec)? onPageStart,
    void Function(NetRecordPageResult page)? onPageDone,
    bool Function()? isCancelled,
  }) async {
    final done = <NetRecordPageResult>[];
    NetRecordsResult result([NetFetchException? error]) =>
        NetRecordsResult(pages: List.unmodifiable(done), error: error);

    NetClient? client;
    try {
      final asset = netExtraTrustAsset(session.region);
      final extraPem = asset == null
          ? null
          : (await (bundle ?? rootBundle).load(asset)).buffer.asUint8List();
      client = _clientFor(session, extraPem);

      for (var i = 0; i < pages.length; i++) {
        if (i > 0) await _wait(netRecordPageInterval);
        if (isCancelled?.call() ?? false) {
          debugPrint('[sync] records: cancelled before page ${i + 1}');
          return result();
        }
        final spec = pages[i];
        onPageStart?.call(i, spec);
        debugPrint(
          '[sync] records: page ${i + 1}/${pages.length} ${spec.difficulty}',
        );
        final NetRecordPageResult pageResult;
        try {
          pageResult = await fetchNetRecordPage(client, spec);
        } on NetFetchException catch (e) {
          if (spec.difficulty == DifficultyCode.utage &&
              e.kind == NetFetchErrorKind.parse) {
            debugPrint('[sync] $utagePageWarning');
            continue;
          }
          rethrow;
        }
        done.add(pageResult);
        onPageDone?.call(pageResult);
      }
      return result();
    } on NetFetchException catch (e) {
      debugPrint('[sync] records: stopped after ${done.length} pages: $e');
      return result(e);
    } catch (e) {
      // 不讓沒料到的錯誤往外丟；log 只印型別。
      debugPrint(
        '[sync] records: stopped after ${done.length} pages: '
        '${e.runtimeType}',
      );
      return result(const NetFetchException(NetFetchErrorKind.unexpected));
    } finally {
      client?.close();
    }
  }
}

/// 用 [client] 抓一頁成績清單並解析。失敗丟 [NetFetchException]。
Future<NetRecordPageResult> fetchNetRecordPage(
  NetClient client,
  NetRecordPageSpec spec,
) async {
  final page = await client.getPage(netRecordListPath, query: spec.query);
  // 一頁可能有上千首（約 1.4 MB），解析放到背景 isolate，不卡畫面。
  // 用 top-level 函式，避免把 client、callback 一起送進 isolate；
  // 解析失敗在 isolate 裡就轉成 null，不靠例外跨 isolate 傳回來。
  final parsed = await compute(_parseInBackground, (
    page.html,
    spec.difficulty,
  ));
  if (parsed == null) {
    if (netLooksLikeErrorPage(page.html)) {
      throw const NetFetchException(NetFetchErrorKind.sessionExpired);
    }
    throw const NetFetchException(
      NetFetchErrorKind.parse,
      page: NetPageKind.records,
    );
  }
  final records = parsed.records;
  if (parsed.listedTotal != null && parsed.listedTotal != records.length) {
    // 不擋：只記下來，之後對官方頁面時參考。
    debugPrint(
      '[sync] records: ${spec.difficulty} listed ${parsed.listedTotal}'
      ' but parsed ${records.length}',
    );
  }
  debugPrint('[sync] records: ${spec.difficulty} ${records.length} rows');
  return NetRecordPageResult(spec: spec, records: records);
}

/// 背景 isolate 裡跑的解析。讀不懂（[FormatException]）回 null。
NetRecordPageParse? _parseInBackground((String, String) args) {
  try {
    return parseNetRecordPage(args.$1, difficulty: args.$2);
  } on FormatException {
    return null;
  }
}

/// [pages] 裡對不到歌曲資料（[SongMatcher.match] 回 null）的譜面，照頁面順序。
///
/// 用頁面上的原始曲名、類型、難度和類別對（同名歌 `Link` 靠類別區分）。
List<NetRecord> unmatchedNetRecords(
  Iterable<NetRecordPageResult> pages,
  SongMatcher matcher,
) => [
  for (final page in pages)
    for (final r in page.records)
      if (matcher.match(
            rawTitle: r.title,
            rawLevel: r.level,
            type: r.type,
            difficulty: r.difficulty,
            rawCategory: r.category,
          ) ==
          null)
        r,
];
