/// 診斷用：抓官方頁面並把 HTML 存到手機上，給開發時照真實頁面寫 parser（T18、T24b）。
///
/// 只有用 `--dart-define=MAI_DUMP=true` 建的版本會用到（[netDumpBuildFlag]），
/// 一般版本沒有按鈕，也不會執行這裡的程式。
///
/// 規則：
/// - 只發 GET，依序一頁一頁抓，不並行、不重試，兩個請求之間至少等
///   [netRecordPageInterval]。
/// - 單一頁失敗就記下來繼續；登入失效（被導到登入頁或錯誤頁）就停。
/// - 只存 HTML body，存之前先去掉跟 cookie 有關的值（[redactNetSecrets]），
///   長的 `idx` 換成短雜湊（[hashLongIdx]）。`idx` 原值不寫進檔案、log、錯誤訊息。
///   檔案還是有玩家名稱、成績等個資，做成 fixture 前要去個資。
/// - log 只印路徑、狀態碼、大小（[NetClient.getPage]），不印 query 和內容。
///
/// 目前抓的是查證單曲頁（T24b）要的頁面：
/// 1. Re:MASTER 成績清單（全部類別）。
/// 2. MASTER 成績清單（單一類別 [netDumpGenre]，代碼是推測的）。
/// 3. 從上面兩頁挑最多 [netDumpMaxDetails] 個有成績的譜面，抓單曲頁。
/// 4. 最近遊玩紀錄清單（對照日期的時區）。
///
/// 另外寫 `detail_index_<region>.txt`（每個請求一行）和
/// `idx_hash_<region>_<時間>.txt`（清單 1 前 [netDumpHashCount] 個譜面的 `idx`
/// 雜湊；下一次存檔不會刪，用來比對兩次登入的 `idx` 有沒有變）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:html/dom.dart' show Element;
import 'package:html/parser.dart' as html_parser;
import 'package:path_provider/path_provider.dart';

import '../songs/catalog.dart';
import 'net_client.dart';
import 'net_playlog_fetcher.dart';
import 'net_record_parser.dart';
import 'net_records_fetcher.dart';
import 'net_regions.dart';
import 'net_session.dart';
import 'net_tls.dart';

/// 建置時的診斷開關，預設關。
const bool netDumpBuildFlag = bool.fromEnvironment('MAI_DUMP');

/// 單曲頁，參數是成績清單頁表單裡的 `idx`。
const String netMusicDetailPath = '/maimai-mobile/record/musicDetail/';

/// 單一類別的清單用的 `genre`（推測的代碼，抓不到或內容不對就記成失敗）。
const String netDumpGenre = '101';

/// 最多抓幾個單曲頁，其中幾個從 Re:MASTER 清單挑。
const int netDumpMaxDetails = 6;
const int netDumpRemasterDetails = 2;

/// 雜湊檔記清單 1 的前幾個譜面。
const int netDumpHashCount = 20;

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

/// 要抓的一頁。[title]、[type] 只有單曲頁才有，寫進索引檔用。
class _DumpPage {
  const _DumpPage(
    this.label,
    this.file,
    this.path, {
    this.query = const {},
    this.difficulty,
    this.title,
    this.type,
  });

  final String label;
  final String file;
  final String path;

  /// 單曲頁的 `idx` 在這裡，不要印出來。
  final Map<String, String> query;
  final String? difficulty;
  final String? title;
  final String? type;
}

/// [region] 會存的全部頁面檔名（不含索引檔和雜湊檔），照抓的順序。
List<String> netDumpFileNames(NetRegion region) => [
  _remasterList(region).file,
  _genreList(region).file,
  for (var i = 1; i <= netDumpMaxDetails; i++) _detailFile(region, i),
  _playlog(region).file,
];

/// 索引檔的檔名。
String netDumpIndexFileName(NetRegion region) =>
    'detail_index_${region.name}.txt';

/// 雜湊檔的檔名，帶時間，每次都不一樣。
String netDumpHashFileName(NetRegion region, DateTime time) {
  String two(int n) => '$n'.padLeft(2, '0');
  return 'idx_hash_${region.name}_'
      '${time.year}${two(time.month)}${two(time.day)}_'
      '${two(time.hour)}${two(time.minute)}${two(time.second)}.txt';
}

String _detailFile(NetRegion region, int number) =>
    'music_detail_${region.name}_$number.html';

_DumpPage _remasterList(NetRegion region) => _DumpPage(
  'Re:MASTER 清單',
  'record_${region.name}_remaster.html',
  netRecordListPath,
  query: _listQuery(netRecordAllGenres, DifficultyCode.remaster),
  difficulty: DifficultyCode.remaster,
);

_DumpPage _genreList(NetRegion region) => _DumpPage(
  'MASTER 單一類別清單',
  'record_${region.name}_master_$netDumpGenre.html',
  netRecordListPath,
  query: _listQuery(netDumpGenre, DifficultyCode.master),
  difficulty: DifficultyCode.master,
);

_DumpPage _playlog(NetRegion region) =>
    _DumpPage('最近遊玩紀錄', 'playlog_${region.name}.html', netPlaylogPath);

Map<String, String> _listQuery(String genre, String difficulty) => {
  'genre': genre,
  'diff': netRecordPages
      .firstWhere((p) => p.difficulty == difficulty)
      .diffParam,
};

/// 成績清單上的一個譜面和它的 `idx`（機密，不要印出來）。
typedef NetDumpChart = ({NetRecord record, String? idx});

/// 讀成績清單頁的譜面和各自表單裡的 `idx`。讀不懂丟 [FormatException]。
List<NetDumpChart> parseDumpCharts(String html, {required String difficulty}) {
  final records = parseNetRecordPage(html, difficulty: difficulty).records;
  // parseNetRecordPage 也是一個 .music_name_block 一筆，順序相同。
  final names = html_parser.parse(html).querySelectorAll('.music_name_block');
  if (names.length != records.length) {
    throw const FormatException('譜面數不一致');
  }
  return [
    for (final (i, record) in records.indexed)
      (record: record, idx: _formIdx(names[i])),
  ];
}

String? _formIdx(Element name) {
  for (Element? p = name.parent; p != null; p = p.parent) {
    if (p.localName != 'form') continue;
    final idx = p.querySelector('input[name="idx"]')?.attributes['value'];
    return idx == null || idx.isEmpty ? null : idx;
  }
  return null;
}

/// 挑要抓單曲頁的譜面，只挑有成績、有 `idx` 的，同一首歌的同一種譜面只挑一次
/// （單曲頁一頁就有全部難度）。
///
/// [remaster] 挑前 [netDumpRemasterDetails] 個；[master] 先挑一組 DX、STD 都有
/// 成績的歌，其餘取前面的。[master] 不夠時用 [remaster] 補到 [netDumpMaxDetails]。
List<NetDumpChart> pickDumpCharts(
  List<NetDumpChart> remaster,
  List<NetDumpChart> master,
) {
  final picked = <(String, String), NetDumpChart>{};
  void add(Iterable<NetDumpChart> charts, int limit) {
    for (final c in charts) {
      if (picked.length >= limit) return;
      picked.putIfAbsent((c.record.title, c.record.type), () => c);
    }
  }

  bool usable(NetDumpChart c) => c.record.played && c.idx != null;
  final fromRemaster = remaster.where(usable).toList();
  final fromMaster = master.where(usable).toList();

  add(fromRemaster, netDumpRemasterDetails);
  Set<String> titles(String type) => {
    for (final c in fromMaster)
      if (c.record.type == type) c.record.title,
  };
  final both = titles(ChartTypeCode.dx).intersection(titles(ChartTypeCode.std));
  if (both.isNotEmpty) {
    final title = both.first;
    add(fromMaster.where((c) => c.record.title == title), netDumpMaxDetails);
  }
  add(fromMaster, netDumpMaxDetails);
  add(fromRemaster, netDumpMaxDetails);
  return picked.values.toList();
}

/// `idx` 超過這個長度才當成機密；遊玩紀錄的 `編號,unix 秒` 比較短，要留著。
const int _maxPlainIdxLength = 40;

/// `idx` 的短雜湊：sha256 的前 16 碼。
String shortIdxHash(String idx) =>
    '${crypto.sha256.convert(utf8.encode(idx))}'.substring(0, 16);

final RegExp _idxInput = RegExp(
  r'''<input\b[^>]*\bname\s*=\s*["']?idx\b[^>]*>''',
  caseSensitive: false,
);

/// 網址裡的 `idx=…`。
final RegExp _idxInUrl = RegExp(
  r'''(\bidx=)((?:&#\w+;|[^"'&\s<>]){41,})''',
  caseSensitive: false,
);

/// 保險：別的地方（例如 script）出現的長 base64 字串。門檻比 `idx` 短一些，
/// 但比圖片路徑長，不會改到一般網址。
final RegExp _longToken = RegExp(r'[A-Za-z0-9+/_%-]{100,}={0,2}');

/// 把 [html] 裡超過 40 字元的 `idx` 換成 [shortIdxHash]。[known] 是已經知道的
/// `idx`，不管出現在哪裡都換掉。
String hashLongIdx(String html, {Iterable<String> known = const []}) {
  var out = html.replaceAllMapped(
    _idxInput,
    (m) => m[0]!.replaceAllMapped(_valueAttribute, (v) {
      final value = _unescapeHtml(
        v[2]!.replaceAll(RegExp('^["\']|["\']\$'), ''),
      );
      return value.length > _maxPlainIdxLength
          ? '${v[1]}"${shortIdxHash(value)}"'
          : v[0]!;
    }),
  );
  for (final idx in known) {
    if (idx.length <= _maxPlainIdxLength) continue;
    for (final form in {
      idx,
      Uri.encodeQueryComponent(idx),
      htmlEscape.convert(idx),
      idx.replaceAll('/', r'\/'),
    }) {
      out = out.replaceAll(form, shortIdxHash(idx));
    }
  }
  return out
      .replaceAllMapped(
        _idxInUrl,
        (m) => '${m[1]}${shortIdxHash(_decodeUrlValue(m[2]!))}',
      )
      .replaceAllMapped(
        _longToken,
        (m) => shortIdxHash(_decodeUrlValue(m[0]!)),
      );
}

String _unescapeHtml(String s) =>
    s.contains('&') ? html_parser.parseFragment(s).text ?? s : s;

String _decodeUrlValue(String s) {
  final value = _unescapeHtml(s);
  try {
    return Uri.decodeComponent(value);
  } on ArgumentError {
    return value;
  } on FormatException {
    return value;
  }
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
    DateTime Function()? now,
  }) : _clientFor = clientFor ?? _defaultClient,
       _wait = wait ?? Future<void>.delayed,
       _directory = directory ?? netDumpDirectory,
       _now = now ?? DateTime.now;

  /// 讀憑證 asset 用；null 用 [rootBundle]。
  final AssetBundle? bundle;
  final NetClient Function(NetSession, List<int>?) _clientFor;
  final Future<void> Function(Duration) _wait;
  final Future<Directory> Function() _directory;
  final DateTime Function() _now;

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

      final http = client;
      final index = <String>[_indexHeader];
      var stopped = false;
      var requests = 0;
      // 兩份清單抓完才知道有幾個單曲頁，先照最多的算。
      var total = netDumpFileNames(region).length;

      /// 抓一頁、存檔、寫索引，回傳原始 HTML；沒抓到是 null。登入失效時把
      /// [stopped] 設成 true，[tolerant] 的頁面除外。
      Future<String?> fetch(_DumpPage page, {bool tolerant = false}) async {
        if (requests > 0) await _wait(netRecordPageInterval);
        if (cancelled()) return null;
        onPageStart?.call(requests, total, page.label);
        requests++;
        String? html;
        var status = 'ok';
        try {
          final body = (await http.getPage(page.path, query: page.query)).html;
          if (_errorPage.hasMatch(body)) {
            throw const NetFetchException(NetFetchErrorKind.sessionExpired);
          }
          if (cancelled()) return null;
          html = body;
          final safe = redactNetSecrets(
            hashLongIdx(body, known: [?page.query['idx']]),
            session.cookies,
          );
          await File('${dir.path}/${page.file}')
              .writeAsString(safe, flush: true);
          saved.add(page.file);
          debugPrint('[dump] saved ${page.file}');
        } on NetFetchException catch (e) {
          debugPrint('[dump] ${page.file}: $e');
          status = e.statusCode == null
              ? e.kind.name
              : '${e.kind.name} ${e.statusCode}';
          failures.add(NetDumpFailure(page.label, e.message));
          if (e.kind == NetFetchErrorKind.sessionExpired && !tolerant) {
            stopped = true;
          }
        } on FileSystemException catch (e) {
          debugPrint('[dump] ${page.file}: ${e.runtimeType}');
          status = 'not saved';
          failures.add(NetDumpFailure(page.label, '抓到了，但存檔失敗。'));
        } catch (e) {
          // log 只印型別：例外訊息可能帶著網址的參數。
          debugPrint('[dump] ${page.file}: ${e.runtimeType}');
          status = 'error';
          failures.add(
            NetDumpFailure(
              page.label,
              const NetFetchException(NetFetchErrorKind.unexpected).message,
            ),
          );
        }
        if (cancelled()) return null;
        index.add(_indexLine(page, status, html));
        final error = await _writeLines(
          dir,
          netDumpIndexFileName(region),
          index,
        );
        if (error != null) failures.add(error);
        return html;
      }

      /// 抓成績清單並讀出譜面；沒抓到或讀不懂是空的（HTML 照樣會存）。
      Future<List<NetDumpChart>> fetchList(
        _DumpPage page, {
        bool tolerant = false,
      }) async {
        final html = await fetch(page, tolerant: tolerant);
        if (html == null) return const [];
        try {
          return parseDumpCharts(html, difficulty: page.difficulty!);
        } on FormatException {
          failures.add(NetDumpFailure(page.label, '頁面存了，但讀不出譜面。'));
          return const [];
        }
      }

      final remaster = await fetchList(_remasterList(region));
      if (stopped || cancelled()) return result(stopped: stopped);
      if (remaster.isNotEmpty) {
        final error = await _writeLines(
          dir,
          netDumpHashFileName(region, _now()),
          _hashLines(remaster),
        );
        if (error != null) failures.add(error);
      }

      // 類別代碼是推測的，猜錯也可能被導到錯誤頁，跟登入失效分不出來，所以這頁
      // 不停；真的失效的話下一頁就會停。
      final genrePage = _genreList(region);
      final master = await fetchList(genrePage, tolerant: true);
      if (cancelled()) return result();
      if ({for (final c in master) c.record.category}.length > 1) {
        failures.add(NetDumpFailure(genrePage.label, '頁面存了，但不只一個類別。'));
      }

      final picked = pickDumpCharts(remaster, master);
      total = 2 + picked.length + 1;
      if (picked.isEmpty) {
        failures.add(const NetDumpFailure('單曲頁', '清單裡找不到有成績的譜面，沒有抓。'));
      }
      final rest = [
        for (final (i, chart) in picked.indexed)
          _DumpPage(
            '單曲頁 ${i + 1}',
            _detailFile(region, i + 1),
            netMusicDetailPath,
            query: {'idx': chart.idx!},
            difficulty: chart.record.difficulty,
            title: chart.record.title,
            type: chart.record.type,
          ),
        _playlog(region),
      ];
      for (final page in rest) {
        await fetch(page);
        if (stopped || cancelled()) return result(stopped: stopped);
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

  static const String _indexHeader = '檔名\t頁面\t難度\t曲名\t類型\t回應大小（bytes）\t結果';

  static String _indexLine(_DumpPage page, String status, String? html) => [
    page.file,
    page.label,
    page.difficulty ?? '-',
    _cell(page.title),
    page.type ?? '-',
    html == null ? '-' : '${utf8.encode(html).length}',
    status,
  ].join('\t');

  static List<String> _hashLines(List<NetDumpChart> charts) => [
    '曲名\t類型\tsha256(idx) 前 16 碼',
    for (final (:record, :idx) in charts.take(netDumpHashCount))
      '${_cell(record.title)}\t${record.type}\t'
          '${idx == null ? '-' : shortIdxHash(idx)}',
  ];

  /// 曲名裡的 tab、換行會弄亂欄位，換成空白。
  static String _cell(String? s) =>
      s?.replaceAll(RegExp(r'[\t\r\n]'), ' ') ?? '-';

  /// 寫一個文字檔，失敗時回傳原因。
  static Future<NetDumpFailure?> _writeLines(
    Directory dir,
    String name,
    List<String> lines,
  ) async {
    try {
      await File('${dir.path}/$name')
          .writeAsString('${lines.join('\n')}\n', flush: true);
      return null;
    } on FileSystemException catch (e) {
      debugPrint('[dump] $name: ${e.runtimeType}');
      return NetDumpFailure(name, '存檔失敗。');
    }
  }

  /// 建資料夾，刪掉上次存的檔案（只刪自己的檔名，兩區都刪）。
  /// 雜湊檔要留著跟下一次登入比對，不刪。
  static Future<void> _prepare(Directory dir) async {
    await dir.create(recursive: true);
    for (final region in NetRegion.values) {
      for (final name in [
        ...netDumpFileNames(region),
        netDumpIndexFileName(region),
      ]) {
        final file = File('${dir.path}/$name');
        if (await file.exists()) await file.delete();
      }
    }
  }
}
