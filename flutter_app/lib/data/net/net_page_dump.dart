/// 診斷用：抓官方頁面並把 HTML 存到手機上，給開發時照真實頁面寫 parser（T18）。
///
/// 只有用 `--dart-define=MAI_DUMP=true` 建的版本會用到（[netDumpBuildFlag]），
/// 一般版本沒有按鈕，也不會執行這裡的程式。
///
/// 規則：
/// - 只發 GET，依序一頁一頁抓，不並行、不重試，兩個請求之間至少等
///   [netRecordPageInterval]。
/// - 單一頁失敗就記下來繼續；登入失效（被導到登入頁或錯誤頁）就停。
/// - 只存 HTML body，存之前先去掉跟 cookie 有關的值（[redactNetSecrets]）。
///   檔案還是有玩家名稱、成績等個資，做成 fixture 前要去個資。
/// - log 只印路徑、狀態碼、大小（[NetClient.getPage]），不印 query 和內容。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:path_provider/path_provider.dart';

import 'net_client.dart';
import 'net_player_fetcher.dart';
import 'net_playlog_fetcher.dart';
import 'net_records_fetcher.dart';
import 'net_regions.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 建置時的診斷開關，預設關。
const bool netDumpBuildFlag = bool.fromEnvironment('MAI_DUMP');

/// 單筆遊玩紀錄的明細頁，參數是清單頁表單裡的 `idx`。
const String netPlaylogDetailPath = '/maimai-mobile/record/playlogDetail/';

/// Rating 對象曲頁。
const String netRatingTargetPath = '/maimai-mobile/home/ratingTargetMusic/';

/// 最多抓幾個明細頁。
const int netDumpMaxDetails = 2;

/// 存檔的資料夾名稱（在 app 專屬外部目錄底下）。
const String netDumpDirName = 'debug_net';

/// 正式的存檔位置：`/sdcard/Android/data/<package>/files/debug_net`。
/// app 專屬外部目錄不用權限，release 版也能用 adb 取出。
Future<Directory> netDumpDirectory() async {
  final base = await getExternalStorageDirectory();
  if (base == null) throw const FileSystemException('沒有外部儲存空間');
  return Directory('${base.path}/$netDumpDirName');
}

/// 一頁沒存成功的原因。
@immutable
class NetDumpFailure {
  const NetDumpFailure(this.label, this.message);

  final String label;
  final String message;
}

/// 一次存檔的結果。
@immutable
class NetDumpResult {
  const NetDumpResult({
    this.savedFiles = const [],
    this.failures = const [],
    this.stopped = false,
    this.directory,
  });

  /// 存好的檔名，照抓的順序。
  final List<String> savedFiles;
  final List<NetDumpFailure> failures;

  /// 登入失效或沒辦法存檔，後面的頁沒有抓。
  final bool stopped;

  /// 存檔的資料夾；沒辦法存檔時是 null。
  final String? directory;
}

/// 存頁面的介面（測試時換成假的）。
abstract interface class NetPageDumper {
  /// 不丟例外，錯誤放在結果裡。[onPageStart] 在每一頁送出請求前呼叫
  /// （[index] 從 0 起算）；[isCancelled] 回 true 就不再送請求、也不再存檔。
  Future<NetDumpResult> dump(
    NetSession session, {
    void Function(int index, int total, String label)? onPageStart,
    bool Function()? isCancelled,
  });
}

/// 要抓的一頁。
class _DumpPage {
  const _DumpPage(this.label, this.file, this.path, {this.query = const {}});

  final String label;
  final String file;
  final String path;
  final Map<String, String> query;
}

/// [region] 會用到的全部檔名。
List<String> netDumpFileNames(NetRegion region) => [
  _playlogFile(region),
  for (var i = 1; i <= netDumpMaxDetails; i++) _detailFile(region, i),
  for (final p in _fixturePages(region)) p.file,
];

String _playlogFile(NetRegion region) => 'playlog_${region.name}.html';

String _detailFile(NetRegion region, int number) =>
    'playlog_detail_${region.name}_$number.html';

/// 順便存的頁面（檔名跟 `test/fixtures/` 的命名一致）。
List<_DumpPage> _fixturePages(NetRegion region) {
  final remaster = netRecordPages.last;
  return [
    _DumpPage('玩家資料頁', 'player_${region.name}.html', netHomePagePath),
    _DumpPage(
      'Rating 對象曲頁',
      'rating_target_${region.name}.html',
      netRatingTargetPath,
    ),
    _DumpPage(
      '${remaster.label} 成績頁',
      'record_${region.name}_${remaster.difficulty}.html',
      netRecordListPath,
      query: remaster.query,
    ),
  ];
}

/// 清單頁裡各筆明細的 `idx`，照頁面順序、去重複。值是機密，不要印出來。
List<String> playlogDetailIds(String html) {
  final ids = <String>{};
  for (final form in html_parser.parse(html).querySelectorAll('form')) {
    if (!(form.attributes['action'] ?? '').contains('playlogDetail')) continue;
    final idx = form.querySelector('input[name="idx"]')?.attributes['value'];
    if (idx != null && idx.isNotEmpty) ids.add(idx);
  }
  return ids.toList();
}

final RegExp _tokenInput = RegExp(
  r'''<input\b[^>]*\bname\s*=\s*["']?token\b[^>]*>''',
  caseSensitive: false,
);
final RegExp _valueAttribute = RegExp(
  r'''(\bvalue\s*=\s*)("[^"]*"|'[^']*'|[^\s>]+)''',
  caseSensitive: false,
);

const String _redacted = 'REDACTED';

/// 太短的 cookie 值（例如 `1`）不取代，不然會把整頁內容改壞。
const int _minSecretLength = 6;

/// 去掉 [html] 裡的 cookie 值，和表單的 `token`（官方頁面會把跟 cookie 有關的
/// 防偽 token 放進表單）。
String redactNetSecrets(String html, Iterable<NetCookie> cookies) {
  final secrets = <String>{};
  for (final c in cookies) {
    if (c.value.length < _minSecretLength) continue;
    secrets
      ..add(c.value)
      ..add(Uri.encodeQueryComponent(c.value))
      ..add(htmlEscape.convert(c.value));
    try {
      final decoded = Uri.decodeComponent(c.value);
      if (decoded.length >= _minSecretLength) secrets.add(decoded);
    } on ArgumentError {
      // 不是 URL 編碼的值，用原本的就好。
    } on FormatException {
      // 同上（解出來不是 UTF-8）。
    }
  }
  // 長的先換，避免一個值是另一個的一部分時留下尾巴。
  final ordered = secrets.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  var out = html;
  for (final s in ordered) {
    out = out.replaceAll(s, _redacted);
  }
  return out.replaceAllMapped(
    _tokenInput,
    (m) =>
        m[0]!.replaceAllMapped(_valueAttribute, (v) => '${v[1]}"$_redacted"'),
  );
}

/// 回 200 但內容是官方的錯誤頁（`ERROR CODE：<數字>`）。
final RegExp _errorPage = RegExp(
  r'ERROR CODE\s*[:：]\s*\d',
  caseSensitive: false,
);

/// 正式的實作：dio（[NetClient]）＋寫檔。
class HttpNetPageDumper implements NetPageDumper {
  HttpNetPageDumper({
    this.bundle,
    NetClient Function(NetSession session, List<int>? extraPem)? clientFor,
    Future<void> Function(Duration)? wait,
    Future<Directory> Function()? directory,
  }) : _clientFor = clientFor ?? _defaultClient,
       _wait = wait ?? Future<void>.delayed,
       _directory = directory ?? netDumpDirectory;

  /// 讀憑證 asset 用；null 用 [rootBundle]。
  final AssetBundle? bundle;
  final NetClient Function(NetSession, List<int>?) _clientFor;
  final Future<void> Function(Duration) _wait;
  final Future<Directory> Function() _directory;

  static NetClient _defaultClient(NetSession session, List<int>? extraPem) =>
      NetClient.forSession(session, extraPem: extraPem);

  @override
  Future<NetDumpResult> dump(
    NetSession session, {
    void Function(int index, int total, String label)? onPageStart,
    bool Function()? isCancelled,
  }) async {
    final region = session.region;
    final saved = <String>[];
    final failures = <NetDumpFailure>[];
    bool cancelled() => isCancelled?.call() ?? false;

    // 先確定存得了檔再送請求。
    final Directory dir;
    try {
      dir = await _directory();
      await _prepare(dir);
    } catch (e) {
      debugPrint('[dump] storage unavailable: ${e.runtimeType}');
      return const NetDumpResult(
        failures: [NetDumpFailure('存檔', '沒辦法使用手機的儲存空間。')],
        stopped: true,
      );
    }
    NetDumpResult result({bool stopped = false}) => NetDumpResult(
      savedFiles: List.unmodifiable(saved),
      failures: List.unmodifiable(failures),
      stopped: stopped,
      directory: dir.path,
    );

    NetClient? client;
    try {
      final asset = netExtraTrustAsset(region);
      final extraPem = asset == null
          ? null
          : (await (bundle ?? rootBundle).load(asset)).buffer.asUint8List();
      client = _clientFor(session, extraPem);

      final pages = [
        _DumpPage('最近遊玩紀錄', _playlogFile(region), netPlaylogPath),
        ..._fixturePages(region),
      ];
      for (var i = 0; i < pages.length; i++) {
        if (i > 0) await _wait(netRecordPageInterval);
        if (cancelled()) return result();
        final page = pages[i];
        // 明細頁要看完清單頁才知道有幾個，先照最多的算。
        final total = i == 0 ? pages.length + netDumpMaxDetails : pages.length;
        onPageStart?.call(i, total, page.label);
        final isList = page.path == netPlaylogPath;
        try {
          final html = (await client.getPage(
            page.path,
            query: page.query,
          )).html;
          if (_errorPage.hasMatch(html)) {
            throw const NetFetchException(NetFetchErrorKind.sessionExpired);
          }
          if (cancelled()) return result();
          if (isList) {
            // 插在清單頁後面，其他頁往後排。
            final details = _detailPages(region, html);
            pages.insertAll(i + 1, details);
            if (details.isEmpty) {
              failures.add(const NetDumpFailure('明細頁', '清單頁裡找不到明細的連結，沒有抓。'));
            }
          }
          await File(
            '${dir.path}/${page.file}',
          ).writeAsString(redactNetSecrets(html, session.cookies), flush: true);
          saved.add(page.file);
          debugPrint('[dump] saved ${page.file}');
        } on NetFetchException catch (e) {
          debugPrint('[dump] ${page.file}: $e');
          failures.add(NetDumpFailure(page.label, e.message));
          if (e.kind == NetFetchErrorKind.sessionExpired) {
            return result(stopped: true);
          }
          if (isList) {
            failures.add(const NetDumpFailure('明細頁', '清單頁沒抓到，沒有抓。'));
          }
        } on FileSystemException catch (e) {
          debugPrint('[dump] ${page.file}: ${e.runtimeType}');
          failures.add(NetDumpFailure(page.label, '抓到了，但存檔失敗。'));
        } catch (e) {
          // log 只印型別：例外訊息可能帶著網址的參數。
          debugPrint('[dump] ${page.file}: ${e.runtimeType}');
          failures.add(
            NetDumpFailure(
              page.label,
              const NetFetchException(NetFetchErrorKind.unexpected).message,
            ),
          );
        }
      }
      return result();
    } catch (e) {
      debugPrint('[dump] stopped: ${e.runtimeType}');
      failures.add(
        NetDumpFailure(
          '準備連線',
          const NetFetchException(NetFetchErrorKind.unexpected).message,
        ),
      );
      return result(stopped: true);
    } finally {
      client?.close();
    }
  }

  static List<_DumpPage> _detailPages(NetRegion region, String listHtml) => [
    for (final (i, id) in playlogDetailIds(
      listHtml,
    ).take(netDumpMaxDetails).indexed)
      _DumpPage(
        '明細頁 ${i + 1}',
        _detailFile(region, i + 1),
        netPlaylogDetailPath,
        query: {'idx': id},
      ),
  ];

  /// 建資料夾，刪掉上次存的檔案（只刪自己的檔名，兩區都刪）。
  static Future<void> _prepare(Directory dir) async {
    await dir.create(recursive: true);
    for (final region in NetRegion.values) {
      for (final name in netDumpFileNames(region)) {
        final file = File('${dir.path}/$name');
        if (await file.exists()) await file.delete();
      }
    }
  }
}
