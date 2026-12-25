/// 用登入 session 抓玩家資料（名稱、Rating 等）和使用中的名牌、Frame。
///
/// 玩家資料只抓會員首頁 `/maimai-mobile/home/` 一次，不重試。日版實機確認首頁就有
/// 玩家名稱和 Rating（2026-12-23）。
library;

import 'package:flutter/services.dart';

import 'net_client.dart';
import 'net_collection.dart';
import 'net_login.dart';
import 'net_player_parser.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 會員首頁（登入後落在這裡）。
const String netHomePagePath = '$netHomePath/';

/// 抓玩家資料的介面（測試時換成假的）。
abstract interface class NetPlayerFetcher {
  /// 失敗丟 [NetFetchException]。
  Future<NetPlayer> fetchPlayer(NetSession session);

  /// 使用中的名牌或 Frame 的圖片網址。抓一頁；失敗丟 [NetFetchException]。
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  );
}

/// 正式的實作：dio（[NetClient]）＋ [parseNetPlayer]。
class HttpNetPlayerFetcher implements NetPlayerFetcher {
  HttpNetPlayerFetcher({
    this.bundle,
    NetClient Function(NetSession session, List<int>? extraPem)? clientFor,
  }) : _clientFor = clientFor ?? _defaultClient;

  /// 讀憑證 asset 用；null 用 [rootBundle]。
  final AssetBundle? bundle;
  final NetClient Function(NetSession, List<int>?) _clientFor;

  static NetClient _defaultClient(NetSession session, List<int>? extraPem) =>
      NetClient.forSession(session, extraPem: extraPem);

  @override
  Future<NetPlayer> fetchPlayer(NetSession session) =>
      _fetch(session, netHomePagePath, NetPageKind.player, parseNetPlayer);

  @override
  Future<String> fetchCollectionImage(
    NetSession session,
    NetCollectionKind kind,
  ) => _fetch(
    session,
    kind.path,
    NetPageKind.collection,
    (html) => parseCollectionImage(html, kind),
  );

  Future<T> _fetch<T>(
    NetSession session,
    String path,
    NetPageKind page,
    T Function(String html) parse,
  ) async {
    final asset = netExtraTrustAsset(session.region);
    final extraPem = asset == null
        ? null
        : (await (bundle ?? rootBundle).load(asset)).buffer.asUint8List();
    final client = _clientFor(session, extraPem);
    try {
      final html = (await client.getPage(path)).html;
      try {
        return parse(html);
      } on FormatException {
        throw NetFetchException(NetFetchErrorKind.parse, page: page);
      }
    } finally {
      client.close();
    }
  }
}
