/// 抓單次遊玩的判定數（T39）：最近遊玩紀錄裡還沒有明細的，一筆開一頁，抓完就存。
///
/// - 官方只留最近 50 筆，所以每次同步都抓，抓不到的下次再試。
/// - 依序抓，不並行、不重試，每頁之前等 [playDetailPageInterval]。
/// - 登入失效、連不上、伺服器異常就停。單一筆讀不懂就跳過，連續
///   [playDetailMaxUnreadable] 筆讀不懂就停，當作官方改版。
/// - log 只印數量和錯誤種類，不印曲名、成績、`idx`。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/play_detail.dart';
import '../db/app_database.dart';
import '../net/net_client.dart';
import '../net/net_play_detail_parser.dart';
import '../net/net_playlog_parser.dart';
import '../net/net_regions.dart';
import '../net/net_session.dart';
import '../net/net_tls.dart';

const String netPlayDetailPath = '/maimai-mobile/record/playlogDetail/';

/// 一頁約 27 KB，跟單曲頁一樣隔 0.5 秒（使用者 2026-12-25 決定）。
const Duration playDetailPageInterval = Duration(milliseconds: 500);

const int playDetailMaxUnreadable = 3;

/// 一次抓取用的連線，用完要 [close]（測試時換成假的）。失敗都丟 [NetFetchException]。
abstract interface class NetPlayDetailSource {
  Future<PlayDetail> fetch(NetPlay play);
  void close();
}

typedef NetPlayDetailOpener = Future<NetPlayDetailSource> Function(
  NetSession session,
);

/// 正式的實作：dio（[NetClient]）＋ [parseNetPlayDetail]。
class HttpNetPlayDetailSource implements NetPlayDetailSource {
  HttpNetPlayDetailSource(this._client);

  final NetClient _client;

  static Future<NetPlayDetailSource> open(NetSession session) async {
    final asset = netExtraTrustAsset(session.region);
    final extraPem = asset == null
        ? null
        : (await rootBundle.load(asset)).buffer.asUint8List();
    return HttpNetPlayDetailSource(
      NetClient.forSession(session, extraPem: extraPem),
    );
  }

  @override
  Future<PlayDetail> fetch(NetPlay play) async {
    final page = await _client.getPage(
      netPlayDetailPath,
      query: {'idx': play.idx!},
    );
    try {
      return parseNetPlayDetail(page.html, play: play);
    } on FormatException catch (e) {
      if (netLooksLikeErrorPage(page.html)) {
        throw const NetFetchException(NetFetchErrorKind.sessionExpired);
      }
      debugPrint('[sync] play detail: parse failed: ${e.message}');
      throw const NetFetchException(
        NetFetchErrorKind.parse,
        page: NetPageKind.playDetail,
      );
    }
  }

  @override
  void close() => _client.close();
}

/// 抓取的進度和結果。
@immutable
class PlayDetailRun {
  const PlayDetailRun({
    required this.total,
    this.saved = 0,
    this.skipped = 0,
    this.error,
  });

  /// 這次要抓幾筆。
  final int total;
  final int saved;

  /// 讀不懂而跳過的筆數。
  final int skipped;

  /// 提早停下來的原因；抓完、或被取消是 null。
  final NetFetchException? error;

  int get finished => saved + skipped;
}

/// 抓 [plays]（這次同步的最近遊玩紀錄，已經寫進資料庫）裡還沒有明細的。
///
/// 抓取的錯誤放在結果裡，資料庫的錯誤照樣丟出來。
Future<PlayDetailRun> fetchPlayDetails(
  AppDatabase db, {
  required NetRegion region,
  required List<NetPlay> plays,
  required Future<NetPlayDetailSource> Function() open,
  required Future<void> Function(Duration) wait,
  required DateTime Function() now,
  bool Function()? isCancelled,
  void Function(PlayDetailRun progress)? onProgress,
}) async {
  bool cancelled() => isCancelled?.call() ?? false;

  final ids = await db.recordsDao.playIdsWithoutDetail(region);
  final pending = [
    for (final p in plays)
      if (p.idx != null)
        if (ids[(
              p.playedAt.millisecondsSinceEpoch ~/ 1000,
              p.track,
              p.title,
              p.type,
              p.difficulty,
            )]
            case final id?)
          (id, p),
  ];
  var run = PlayDetailRun(total: pending.length);
  if (pending.isEmpty || cancelled()) return run;
  onProgress?.call(run);

  final source = await open();
  try {
    var unreadable = 0;
    // 舊的先抓：下次同步前最先從官方清單上消失的是它們。
    for (final (id, play) in pending.reversed) {
      await wait(playDetailPageInterval);
      if (cancelled()) break;
      try {
        final detail = await source.fetch(play);
        if (cancelled()) break;
        await db.recordsDao.savePlayDetail(id, detail, fetchedAt: now());
        unreadable = 0;
        run = PlayDetailRun(
          total: run.total,
          saved: run.saved + 1,
          skipped: run.skipped,
        );
      } on NetFetchException catch (e) {
        final parse = e.kind == NetFetchErrorKind.parse;
        if (parse) unreadable++;
        final stop = !parse || unreadable >= playDetailMaxUnreadable;
        run = PlayDetailRun(
          total: run.total,
          saved: run.saved,
          skipped: run.skipped + (parse ? 1 : 0),
          error: stop ? e : null,
        );
        if (stop) break;
      }
      onProgress?.call(run);
    }
  } finally {
    source.close();
  }
  debugPrint(
    '[sync] play details: saved ${run.saved} of ${run.total}, '
    'skipped ${run.skipped}${run.error == null ? '' : ', ${run.error}'}',
  );
  return run;
}
