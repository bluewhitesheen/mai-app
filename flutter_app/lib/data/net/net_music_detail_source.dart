/// 抓單曲頁（`record/musicDetail/`），和開單曲頁要用的成績清單（T24c）。
///
/// 這裡一次只做一個請求，不重試；間隔、順序、什麼時候停由呼叫端
/// （`data/sync/play_stats_sync.dart`）決定。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../songs/song_matcher.dart';
import 'net_client.dart';
import 'net_music_detail_parser.dart';
import 'net_record_parser.dart';
import 'net_records_fetcher.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 單曲頁，參數是成績清單頁表單裡的 `idx`（[NetRecord.idx]）。
const String netMusicDetailPath = '/maimai-mobile/record/musicDetail/';

/// 目錄的類別 → 成績清單的 `genre` 參數。
///
/// 只有 101 在國際版實機確認過，其他是照社群資料。用錯了只會多抓一頁：清單裡找不到
/// 要的歌就改抓全部類別（[netRecordAllGenres]）。
const Map<String, String> _genreCodes = {
  'POPS＆アニメ': '101',
  'niconico＆ボーカロイド': '102',
  '東方Project': '103',
  'ゲーム＆バラエティ': '104',
  'maimai': '105',
  'オンゲキ＆CHUNITHM': '106',
};

/// [category]（目錄的日文類別名稱）的 `genre` 代碼；認不得是 null。
String? netGenreCode(String category) {
  final key = normalizeCategory(category);
  for (final MapEntry(key: name, value: code) in _genreCodes.entries) {
    if (normalizeCategory(name) == key) return code;
  }
  return null;
}

/// 一次抓取用的連線，用完要 [close]（測試時換成假的）。失敗都丟 [NetFetchException]。
abstract interface class NetMusicDetailSource {
  /// 抓一頁成績清單。
  Future<List<NetRecord>> fetchList(NetRecordPageSpec spec);

  /// 抓一首歌的單曲頁。[idx] 是機密，不可以出現在 log 和例外裡。讀不懂是
  /// [NetFetchErrorKind.parse]。
  Future<NetMusicDetail> fetchDetail(String idx);

  void close();
}

/// 開一個 [NetMusicDetailSource]。
typedef NetMusicDetailOpener = Future<NetMusicDetailSource> Function(
  NetSession session,
);

/// 正式的實作：dio（[NetClient]）＋ parser。
class HttpNetMusicDetailSource implements NetMusicDetailSource {
  HttpNetMusicDetailSource(this._client);

  final NetClient _client;

  static Future<NetMusicDetailSource> open(NetSession session) async {
    final asset = netExtraTrustAsset(session.region);
    final extraPem = asset == null
        ? null
        : (await rootBundle.load(asset)).buffer.asUint8List();
    return HttpNetMusicDetailSource(
      NetClient.forSession(session, extraPem: extraPem),
    );
  }

  @override
  Future<List<NetRecord>> fetchList(NetRecordPageSpec spec) async =>
      (await fetchNetRecordPage(_client, spec)).records;

  @override
  Future<NetMusicDetail> fetchDetail(String idx) async {
    final page = await _client.getPage(netMusicDetailPath, query: {'idx': idx});
    try {
      // 一頁約 25 KB，不用開 isolate。
      return parseNetMusicDetail(page.html);
    } on FormatException catch (e) {
      if (netLooksLikeErrorPage(page.html)) {
        throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      }
      debugPrint('[stats] detail: parse failed: ${e.message}');
      throw const NetFetchException(
        NetFetchErrorKind.parse,
        page: NetPageKind.musicDetail,
      );
    }
  }

  @override
  void close() => _client.close();
}
