/// 讀匯出書籤（`tool/bookmarklet/`）做出來的成績檔（T14c）。格式和規定見
/// `tool/bookmarklet/README.md` 的「檔案格式（版本 1）」。
///
/// 檔案是別的 app 分享進來的，內容不可信：先限制大小，再逐項檢查，有一項不對就
/// 整份拒絕（[ExportFileException]），不會只收一部分。不認得的欄位略過。
///
/// 只讀和解析，不寫資料庫（寫入在 `data/sync/sync_writer.dart`），也不刪檔案。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../net/net_client.dart';
import '../net/net_player_fetcher.dart';
import '../net/net_player_parser.dart';
import '../net/net_playlog_fetcher.dart';
import '../net/net_playlog_parser.dart';
import '../net/net_record_parser.dart';
import '../net/net_records_fetcher.dart';
import '../net/net_regions.dart';

/// `format` 欄位的值。
const String exportFileFormat = 'mai-app-export';

/// 這個 app 讀得懂的 `version`。
const int exportFileVersion = 1;

/// 檔案（壓縮後）的大小上限。推估正常的在 1 MB 以內。
const int exportFileMaxBytes = 8 * 1024 * 1024;

/// 解開後的大小上限。推估正常的約 9 MB。
const int exportFileMaxDecodedBytes = 32 * 1024 * 1024;

/// JSON 裡的物件、陣列、逗號最多幾個。正常的不到 50 個。
///
/// 只限制大小不夠：32 MB 的 `[` 壓縮後才 32 KB，解析時卻要約 2 GB 記憶體，
/// 手機上 app 會被系統關掉。
const int exportFileMaxJsonTokens = 1000;

/// 一頁 HTML 裡最多幾個 `<`，理由同 [exportFileMaxJsonTokens]。推估真實的一頁不到
/// 8 萬個（一個譜面約 46 個）。
const int exportFileMaxPageTags = 300 * 1000;

/// 檔案裡 8 個頁面的 `path`，順序也要一樣。
final List<String> exportFilePaths = List.unmodifiable([
  netHomePagePath,
  for (final spec in netAllRecordPages)
    '${Uri(path: netRecordListPath, queryParameters: spec.query)}',
  netPlaylogPath,
]);

enum ExportFileErrorKind {
  /// 不是 mai-app 的匯出檔。
  notExport,

  /// 讀不到檔案，或 gzip／JSON／欄位壞掉、不完整。
  damaged,

  /// 壓縮檔、解開後的內容，或一頁裡的標籤數超過上限。
  tooBig,

  /// `version` 不是 [exportFileVersion]。
  unsupportedVersion,

  /// `host` 不是 maimai DX NET。
  wrongSite,

  /// 頁面跟 [exportFilePaths] 不完全一樣（少頁、多頁、順序不對）。
  missingPages,

  /// 頁面讀不出要的資料。
  parse,
}

/// 檔案不能用。[toString] 和 [message] 都不含檔案內容。
class ExportFileException implements Exception {
  const ExportFileException(this.kind, {this.page});

  final ExportFileErrorKind kind;

  /// [ExportFileErrorKind.parse] 時，讀不懂的是哪一種頁面。
  final NetPageKind? page;

  /// 畫面上顯示的訊息。
  String get message => switch (kind) {
    ExportFileErrorKind.notExport =>
      '這不是 mai-app 的匯出檔。請在 Chrome 執行書籤，抓完後按「傳到 mai-app」。',
    ExportFileErrorKind.damaged =>
      '檔案讀不出來，可能壞掉或不完整。請回 Chrome 再按一次「傳到 mai-app」。',
    ExportFileErrorKind.tooBig => '檔案太大，不像是 mai-app 的匯出檔，已停止讀取。',
    ExportFileErrorKind.unsupportedVersion =>
      '這個 app 不支援這個匯出檔的版本。請更新 app，或重新複製書籤後再匯出一次。',
    ExportFileErrorKind.wrongSite => '這個檔案不是從 maimai DX NET 官網匯出的。',
    ExportFileErrorKind.missingPages =>
      '檔案裡的頁面不完整。請回 Chrome 重新執行書籤，等 8 頁都抓完再傳。',
    ExportFileErrorKind.parse => '讀不懂${page?.label ?? '官方網頁的內容'}，官方網頁可能改版了。',
  };

  @override
  String toString() =>
      'ExportFileException(${kind.name}'
      '${page == null ? '' : ' ${page!.name}'})';
}

/// 解析完的匯出檔。[toString] 不含玩家資料和成績。
class ExportFile {
  const ExportFile({
    required this.region,
    required this.exportedAt,
    required this.player,
    required this.pages,
    required this.plays,
    this.utageFailed = false,
  });

  final NetRegion region;

  /// 全部抓完的時間（UTC）。用玩家手機的時鐘，可能比現在晚。
  final DateTime exportedAt;

  final NetPlayer player;

  /// 一般難度和選填的宴，順序同 [netAllRecordPages]。
  final List<NetRecordPageResult> pages;

  /// 最近遊玩紀錄，新的在前；沒玩過是空的。
  final List<NetPlay> plays;
  final bool utageFailed;

  /// 有成績（玩過）的筆數。
  int get playedCount => pages.fold(0, (n, p) => n + p.playedCount);

  @override
  String toString() => 'ExportFile(${region.name})';
}

/// 讀並解析 [path] 的匯出檔，全部在背景 isolate 做。檔案不能用丟
/// [ExportFileException]。
Future<ExportFile> readExportFile(String path) => Isolate.run(() {
  final Uint8List bytes;
  try {
    final file = File(path);
    if (file.lengthSync() > exportFileMaxBytes) {
      throw const ExportFileException(ExportFileErrorKind.tooBig);
    }
    bytes = file.readAsBytesSync();
  } on FileSystemException {
    throw const ExportFileException(ExportFileErrorKind.damaged);
  }
  return _parse(bytes);
}, debugName: 'export file');

/// 跟 [readExportFile] 一樣，但檔案內容已經在記憶體裡。
Future<ExportFile> readExportBytes(Uint8List bytes) =>
    Isolate.run(() => _parse(bytes), debugName: 'export file');

ExportFile _parse(Uint8List bytes) {
  if (bytes.length > exportFileMaxBytes) {
    throw const ExportFileException(ExportFileErrorKind.tooBig);
  }
  final decoded = _gunzip(bytes);
  _checkJsonTokens(decoded);
  final data = _decodeJson(decoded);
  if (data is! Map<String, dynamic> || data['format'] != exportFileFormat) {
    throw const ExportFileException(ExportFileErrorKind.notExport);
  }
  // 版本要先看：別的版本，後面的欄位可能長得不一樣。
  if (_field<int>(data, 'version') != exportFileVersion) {
    throw const ExportFileException(ExportFileErrorKind.unsupportedVersion);
  }
  final host = _field<String>(data, 'host');
  final region = NetRegion.values.where((r) => r.host == host).firstOrNull;
  if (region == null) {
    throw const ExportFileException(ExportFileErrorKind.wrongSite);
  }
  final exportedAt = DateTime.tryParse(_field<String>(data, 'exportedAt'));
  // 沒寫時區的會被當成這支手機的時區，時間就錯了，所以不收。
  if (exportedAt == null || !exportedAt.isUtc) {
    throw const ExportFileException(ExportFileErrorKind.damaged);
  }

  final paths = <String>[];
  final html = <String>[];
  for (final page in _field<List<dynamic>>(data, 'pages')) {
    if (page is! Map<String, dynamic>) {
      throw const ExportFileException(ExportFileErrorKind.damaged);
    }
    paths.add(_field<String>(page, 'path'));
    html.add(_field<String>(page, 'html'));
  }
  final legacy = [...exportFilePaths]..removeAt(exportFilePaths.length - 2);
  if (!listEquals(paths, exportFilePaths) && !listEquals(paths, legacy)) {
    throw const ExportFileException(ExportFileErrorKind.missingPages);
  }
  html.forEach(_checkPageTags);

  NetRecordPageResult? utage;
  final hasUtage = paths.length == exportFilePaths.length;
  if (hasUtage) {
    try {
      utage = NetRecordPageResult(
        spec: netUtagePage,
        records: parseNetRecordPage(
          html[html.length - 2],
          difficulty: netUtagePage.difficulty,
        ).records,
      );
    } on FormatException {
      debugPrint('[import] $utagePageWarning');
    }
  }
  return ExportFile(
    utageFailed: hasUtage && utage == null,
    region: region,
    exportedAt: exportedAt,
    player: _parsePage(NetPageKind.player, () => parseNetPlayer(html.first)),
    pages: List.unmodifiable([
      for (final (i, spec) in netRecordPages.indexed)
        _parsePage(
          NetPageKind.records,
          () => NetRecordPageResult(
            spec: spec,
            records: parseNetRecordPage(
              html[i + 1],
              difficulty: spec.difficulty,
            ).records,
          ),
        ),
      ?utage,
    ]),
    plays: _parsePage(NetPageKind.playlog, () => parseNetPlaylog(html.last)),
  );
}

/// 必要欄位；沒有或型別不對就是檔案壞掉。
T _field<T>(Map<String, dynamic> data, String name) {
  final value = data[name];
  if (value is T) return value;
  throw const ExportFileException(ExportFileErrorKind.damaged);
}

T _parsePage<T>(NetPageKind page, T Function() parse) {
  try {
    return parse();
  } catch (e) {
    // 內容不可信，所以不只接 FormatException。parser 的 message 是固定的字串，
    // 不含頁面內容；其他錯誤只印型別。
    final reason = e is FormatException ? e.message : '${e.runtimeType}';
    debugPrint('[import] ${page.name}: parse failed: $reason');
    throw ExportFileException(ExportFileErrorKind.parse, page: page);
  }
}

/// 最短的 gzip：10 bytes 開頭加 8 bytes 結尾。
const int _gzipMinBytes = 18;

/// 解開 gzip。邊解邊算大小，超過 [exportFileMaxDecodedBytes] 就停，不會先把
/// 整份放進記憶體。
Uint8List _gunzip(Uint8List bytes) {
  if (bytes.length < 2 || bytes[0] != 0x1f || bytes[1] != 0x8b) {
    throw const ExportFileException(ExportFileErrorKind.notExport);
  }
  final out = _LimitedSink(exportFileMaxDecodedBytes);
  try {
    gzip.decoder.startChunkedConversion(out)
      ..add(bytes)
      ..close();
  } on ExportFileException {
    rethrow;
  } catch (_) {
    throw const ExportFileException(ExportFileErrorKind.damaged);
  }
  // 檔案被截斷時 dart:io 不會丟錯，只會少給內容；gzip 最後 4 bytes 是原始長度，
  // 拿來核對。
  final decoded = out.takeBytes();
  if (bytes.length < _gzipMinBytes ||
      ByteData.sublistView(bytes).getUint32(bytes.length - 4, Endian.little) !=
          decoded.length) {
    throw const ExportFileException(ExportFileErrorKind.damaged);
  }
  return decoded;
}

/// 超過 [exportFileMaxJsonTokens] 就不是書籤做的檔案，不要解析。
void _checkJsonTokens(Uint8List json) {
  var tokens = 0;
  var inString = false;
  for (var i = 0; i < json.length; i++) {
    final byte = json[i];
    if (inString) {
      if (byte == 0x5c /* \ */ ) {
        i++;
      } else if (byte == 0x22 /* " */ ) {
        inString = false;
      }
      continue;
    }
    switch (byte) {
      case 0x22:
        inString = true;
      case 0x5b /* [ */ || 0x7b /* { */ || 0x2c /* , */ :
        if (++tokens > exportFileMaxJsonTokens) {
          throw const ExportFileException(ExportFileErrorKind.notExport);
        }
    }
  }
}

void _checkPageTags(String html) {
  var tags = 0;
  for (var i = 0; i < html.length; i++) {
    if (html.codeUnitAt(i) == 0x3c /* < */ && ++tags > exportFileMaxPageTags) {
      throw const ExportFileException(ExportFileErrorKind.tooBig);
    }
  }
}

Object? _decodeJson(Uint8List bytes) {
  try {
    // 接起來用可以直接從 bytes 解析，不用先做出一份幾 MB 的字串。
    return const Utf8Decoder().fuse(const JsonDecoder()).convert(bytes);
  } on FormatException {
    throw const ExportFileException(ExportFileErrorKind.damaged);
  }
}

/// 收集解開的內容，超過 [limit] 就丟 [ExportFileErrorKind.tooBig]。
class _LimitedSink extends ByteConversionSink {
  _LimitedSink(this.limit);

  final int limit;
  final BytesBuilder _bytes = BytesBuilder(copy: false);

  @override
  void add(List<int> chunk) {
    if (_bytes.length + chunk.length > limit) {
      throw const ExportFileException(ExportFileErrorKind.tooBig);
    }
    _bytes.add(chunk);
  }

  @override
  void close() {}

  Uint8List takeBytes() => _bytes.takeBytes();
}
