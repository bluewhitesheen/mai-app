/// 用登入 session 抓最近遊玩紀錄（T18）。
///
/// 只抓清單頁 [netPlaylogPath] 一次，不重試。官方只留最近 50 筆，更早的抓不到，
/// 所以要定期同步才會完整。
///
/// 不抓明細頁（`playlogDetail`）：清單頁已經有畫面要的全部欄位，明細頁只多了
/// 各音符的判定數、FAST／LATE、最大連擊、當時的 Rating、旅行夥伴和對戰對手，
/// 而且一筆要一個請求（50 筆就是 50 個）。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'net_client.dart';
import 'net_playlog_parser.dart';
import 'net_records_fetcher.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 最近遊玩紀錄的清單頁。
const String netPlaylogPath = '/maimai-mobile/record/';

/// 官方最多留幾筆。
const int netPlaylogLimit = 50;

/// 抓最近遊玩紀錄的介面（測試時換成假的）。
abstract interface class NetPlaylogFetcher {
  /// 失敗丟 [NetFetchException]。這是接在成績清單頁後面抓的，所以送出請求前會先
  /// 等 [netRecordPageInterval]；等完 [isCancelled] 回 true 就不送，回 null。
  Future<List<NetPlay>?> fetchPlaylog(
    NetSession session, {
    bool Function()? isCancelled,
  });
}

/// 正式的實作：dio（[NetClient]）＋ [parseNetPlaylog]。
class HttpNetPlaylogFetcher implements NetPlaylogFetcher {
  HttpNetPlaylogFetcher({
    this.bundle,
    NetClient Function(NetSession session, List<int>? extraPem)? clientFor,
    Future<void> Function(Duration)? wait,
  }) : _clientFor = clientFor ?? _defaultClient,
       _wait = wait ?? Future<void>.delayed;

  /// 讀憑證 asset 用；null 用 [rootBundle]。
  final AssetBundle? bundle;
  final NetClient Function(NetSession, List<int>?) _clientFor;
  final Future<void> Function(Duration) _wait;

  static NetClient _defaultClient(NetSession session, List<int>? extraPem) =>
      NetClient.forSession(session, extraPem: extraPem);

  @override
  Future<List<NetPlay>?> fetchPlaylog(
    NetSession session, {
    bool Function()? isCancelled,
  }) async {
    await _wait(netRecordPageInterval);
    if (isCancelled?.call() ?? false) return null;

    final asset = netExtraTrustAsset(session.region);
    final extraPem = asset == null
        ? null
        : (await (bundle ?? rootBundle).load(asset)).buffer.asUint8List();
    final client = _clientFor(session, extraPem);
    try {
      final page = await client.getPage(netPlaylogPath);
      final (plays, error) = await compute(_parseInBackground, page.html);
      if (plays == null) {
        debugPrint('[sync] playlog: parse failed: $error');
        throw const NetFetchException(
          NetFetchErrorKind.parse,
          page: NetPageKind.playlog,
        );
      }
      debugPrint('[sync] playlog: ${plays.length} rows');
      return plays;
    } finally {
      client.close();
    }
  }
}

/// 背景 isolate 裡跑的解析。讀不懂回 null 和原因（固定的字串，不含頁面內容）。
(List<NetPlay>?, String?) _parseInBackground(String html) {
  try {
    return (parseNetPlaylog(html), null);
  } on FormatException catch (e) {
    return (null, e.message);
  }
}
