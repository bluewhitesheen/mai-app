/// 歌曲封面：用到才下載，之後一直存在手機裡（T17a）。
///
/// - 存在 `getApplicationSupportDirectory()/covers/<imageName>`（[coverDirectory]），
///   Android 的兩份備份規則都排除了。檔名不含網址，換 `baseUrl` 不會重抓。
/// - 有沒有這張圖看檔案在不在，所以存之前先確認圖檔完整（[isCompleteCover]），
///   先寫 `.tmp` 再改名。
/// - 404 記在 `<imageName>.404`，[coverMissingFor] 內不再問。其他失敗只記在記憶體。
/// - 還沒收到封面設定，或封面停用時，不連線。
/// - 輪到下載時已經沒有畫面要的（捲過去了、換分頁了）就跳過。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'ota_client.dart';
import 'ota_manifest.dart';

/// 封面的大小上限（目前最大約 91 KB）
const otaMaxCoverBytes = 1024 * 1024;

/// 404 之後多久再問一次（封面可能比歌曲資料晚到）
const coverMissingFor = Duration(days: 7);

/// 其他失敗之後，同一張圖多久內不再試
const coverRetryAfter = Duration(minutes: 10);

/// 連不上、伺服器拒絕（403、429、5xx…）或存不了檔時，換別張圖多半也一樣，
/// 全部先停這麼久
const coverPauseFor = Duration(minutes: 1);

/// 資料夾名稱。改名要一起改 `android/app/src/main/res/xml/` 的兩份備份規則。
const coverDirectoryName = 'covers';

/// 正式的存放位置，Android 上是 `/data/user/0/<applicationId>/files/covers`
Future<Directory> coverDirectory() async => Directory(
  '${(await getApplicationSupportDirectory()).path}/$coverDirectoryName',
);

class CoverStore {
  CoverStore({
    required this._client,
    this._openDirectory = coverDirectory,
    this._now = DateTime.now,
    this.maxConcurrent = 4,
  });

  final OtaClient _client;
  final Future<Directory> Function() _openDirectory;
  final DateTime Function() _now;

  /// 最多同時下載幾張
  final int maxConcurrent;

  OtaCovers? _covers;

  /// 還沒結束的要求，同一張圖共用一個。從這裡拿掉（停用、換網址、沒人要了）
  /// 就是取消：要求發現自己不在這裡就停手，不會再寫檔。
  final _requests = <String, _Request>{};

  /// 這次執行確認過已經在手機裡的
  final _stored = <String, File>{};

  final _failedAt = <String, DateTime>{};
  DateTime? _pausedAt;

  int _downloading = 0;
  final _waiting = <Completer<void>>[];

  /// null 表示拿不到存放位置，這次執行就不用封面
  late final Future<Directory?> _directory = _open();

  /// 最後一個動檔案的工作。寫入和刪除一個接一個做，刪除之後才不會又冒出檔案。
  late Future<void> _lastFileWork = _removeTempFiles();

  /// 套用版本檔的封面設定；null 是停用，會刪掉已下載的封面。沒收過版本檔時
  /// 不要呼叫。
  ///
  /// 立刻生效，停用或換網址時還沒結束的 [fileOf] 會回 null；回傳的 Future
  /// 等刪除（和啟動時清暫存檔）做完，不丟例外。
  Future<void> apply(OtaCovers? covers) {
    if (covers?.baseUrl != _covers?.baseUrl) {
      _requests.clear();
      _failedAt.clear();
      _pausedAt = null;
    }
    _covers = covers;
    if (covers != null) return _lastFileWork;
    _stored.clear();
    return _exclusive(_deleteAll);
  }

  /// 已經知道在手機裡的封面檔，不用等；不知道是 null，要用 [fileOf] 問。
  File? storedFile(String imageName) => _stored[imageName];

  /// [imageName] 的封面檔，手機裡沒有就下載。拿不到（停用、檔名不對、404、
  /// 失敗）是 null，不丟例外。
  ///
  /// 輪到下載時會問 [isWanted]（沒給就是一直要）；要這張圖的人都不要了就不下載，
  /// 回 null。之後又想要就再呼叫一次。
  Future<File?> fileOf(String imageName, {bool Function()? isWanted}) {
    if (_covers?.urlOf(imageName) == null) return Future.value();
    final request = _requests[imageName] ??= _Request();
    request.wanted.add(isWanted ?? () => true);
    return request.file ??= _find(imageName, request).whenComplete(() {
      if (identical(_requests[imageName], request)) _requests.remove(imageName);
    });
  }

  Future<File?> _find(String imageName, _Request request) async {
    bool stopped() => !identical(_requests[imageName], request);
    try {
      final directory = await _directory;
      if (directory == null) return null;
      await _lastFileWork;
      final file = File('${directory.path}/$imageName');
      if (!await file.exists()) {
        await _download(file, imageName, request, stopped);
      }
      if (!await file.exists() || stopped()) return null;
      return _stored[imageName] = file;
    } on FileSystemException catch (e) {
      _log(imageName, e);
      return null;
    }
  }

  /// 下載到 [file]。失敗只記下來，不丟例外。
  Future<void> _download(
    File file,
    String imageName,
    _Request request,
    bool Function() stopped,
  ) async {
    if (_resting(imageName) || await _isMissing(file)) return;
    if (_downloading < maxConcurrent) {
      _downloading++;
    } else {
      // 輪到時直接接手別人的名額，_downloading 不變
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      // 排隊時可能已經停用，或別張圖發現連不上
      final covers = _covers;
      if (stopped() || covers == null || _resting(imageName)) return;
      if (!request.wanted.any((isWanted) => isWanted())) {
        // 馬上拿掉，現在起再要的人才會是新的要求
        _requests.remove(imageName);
        return;
      }
      try {
        final bytes = await _client.getBytes(
          covers.urlOf(imageName)!,
          maxBytes: otaMaxCoverBytes,
        );
        if (!isCompleteCover(bytes)) {
          throw const OtaException(
            OtaErrorKind.invalidContent,
            '不是完整的 PNG 或 WebP',
          );
        }
        await _exclusive(() async {
          if (!stopped()) await _save(file, bytes);
        });
      } on OtaException catch (e) {
        // 換過網址或停用過的話，舊的失敗不算數
        if (stopped()) return;
        _failedAt[imageName] = _now();
        if (e.statusCode == HttpStatus.notFound) {
          await _exclusive(() async {
            if (!stopped()) await _markMissing(file, covers);
          });
          return;
        }
        _log(imageName, e);
        if (e.kind == OtaErrorKind.network || e.kind == OtaErrorKind.http) {
          _pausedAt = _now();
        }
      } on FileSystemException {
        // 多半是空間不夠，再抓也存不了
        _failedAt[imageName] = _pausedAt = _now();
        rethrow;
      }
    } finally {
      if (_waiting.isEmpty) {
        _downloading--;
      } else {
        // 最後要的先抓：捲動清單時，那才是現在畫面上的
        _waiting.removeLast().complete();
      }
    }
  }

  bool _resting(String imageName) =>
      _within(_pausedAt, coverPauseFor) ||
      _within(_failedAt[imageName], coverRetryAfter);

  /// [since] 到現在還沒滿 [duration]。比現在晚（時鐘被往回調）當作已經滿了。
  bool _within(DateTime? since, Duration duration) {
    if (since == null) return false;
    final age = _now().difference(since);
    return !age.isNegative && age < duration;
  }

  static File _missingMark(File file) => File('${file.path}.404');

  /// 記下 404 的時間和當時的 `baseUrl`；換了網址就不算數
  Future<void> _markMissing(File file, OtaCovers covers) async {
    await file.parent.create(recursive: true);
    await _missingMark(
      file,
    ).writeAsString('${_now().toUtc().toIso8601String()}\n${covers.baseUrl}');
  }

  Future<bool> _isMissing(File file) async {
    final mark = _missingMark(file);
    if (!await mark.exists()) return false;
    // 用 bytes 讀：內容壞掉時不會丟 FormatException
    final lines = String.fromCharCodes(await mark.readAsBytes()).split('\n');
    return lines.length == 2 &&
        lines[1] == '${_covers?.baseUrl}' &&
        _within(DateTime.tryParse(lines[0]), coverMissingFor);
  }

  Future<void> _save(File file, Uint8List bytes) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}$_tempSuffix');
    try {
      // flush：改名後就一直用這份，不能因為突然斷電留下空檔案
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
    final mark = _missingMark(file);
    if (await mark.exists()) await mark.delete();
  }

  Future<T> _exclusive<T>(Future<T> Function() work) {
    final result = _lastFileWork.then((_) => work());
    _lastFileWork = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Directory?> _open() async {
    try {
      return await _openDirectory();
    } catch (e) {
      debugPrint('[cover] no directory: ${e.runtimeType}');
      return null;
    }
  }

  /// 清掉上次寫到一半的暫存檔
  Future<void> _removeTempFiles() async {
    final directory = await _directory;
    try {
      if (directory == null || !await directory.exists()) return;
      await for (final entry in directory.list()) {
        if (entry is File && entry.path.endsWith(_tempSuffix)) {
          await entry.delete();
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('[cover] temp cleanup failed: ${e.runtimeType}');
    }
  }

  /// 沒刪乾淨的話，下次啟動套用同樣的設定時會再刪一次
  Future<void> _deleteAll() async {
    final directory = await _directory;
    try {
      if (directory == null || !await directory.exists()) return;
      await directory.delete(recursive: true);
      debugPrint('[cover] disabled, removed downloaded covers');
    } on FileSystemException catch (e) {
      debugPrint('[cover] delete failed: ${e.runtimeType}');
    }
  }

  static void _log(String imageName, Object error) => debugPrint(
    '[cover] $imageName: ${error is OtaException ? error : error.runtimeType}',
  );
}

const _tempSuffix = '.tmp';

class _Request {
  Future<File?>? file;

  /// 要這張圖的人，各自現在還要不要
  final wanted = <bool Function()>[];
}

/// 是不是完整的 PNG 或 WebP。只看檔頭和長度，不解碼。
///
/// 不能看副檔名或 Content-Type：檔名都是 `.png`，但大部分是 WebP。傳到一半被截斷
/// 的 gzip 解壓時不會報錯，所以要自己確認結尾還在。
bool isCompleteCover(Uint8List bytes) {
  bool has(List<int> expected, int offset) =>
      offset >= 0 &&
      offset + expected.length <= bytes.length &&
      listEquals(
        Uint8List.sublistView(bytes, offset, offset + expected.length),
        expected,
      );
  if (has(_pngSignature, 0)) return has(_pngEnd, bytes.length - _pngEnd.length);
  // RIFF 檔頭：'RIFF'、後面還有幾個 bytes（little endian）、'WEBP'
  return has(_riff, 0) &&
      has(_webp, 8) &&
      ByteData.sublistView(bytes).getUint32(4, Endian.little) + 8 <=
          bytes.length;
}

const _pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

/// 長度 0 的 IEND 區塊，含 CRC；每個 PNG 的結尾都一樣
const _pngEnd = [0, 0, 0, 0, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82];
const _riff = [0x52, 0x49, 0x46, 0x46];
const _webp = [0x57, 0x45, 0x42, 0x50];
