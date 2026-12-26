/// 歌曲封面：畫面需要時（或在背景慢慢地）從官方網站下載，存在本機快取。封面不隨 app 發佈。
///
/// 規則：
/// - 只抓 maimai DX NET 的 `/maimai-mobile/img/Music/<檔名>.png`。不用登入，**不帶
///   cookie**、不跟轉址。
/// - 一次一張，每張之前等 [coverInterval]。等的時候畫面已經捲走就不抓了。
/// - 預設只用 Wi-Fi，每張下載前都會問 `allowed`。
/// - 失敗不自動重試；連續失敗 [_maxFailures] 張就停 [_cooldown]，不一直敲官網。
/// - 存在快取資料夾（不進備份，空間不夠時系統會清），下載過就不再抓。
///
/// app 裡用的 `imageName` 是官方檔名的雜湊（[catalogImageName]），要靠
/// [coverNamesAsset] 換回官方檔名。不在裡面的（多半是已刪除的歌）沒有封面。
library;

import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../songs/song_matcher.dart';
import 'net_regions.dart';
import 'net_tls.dart';
import 'player_images.dart';

/// 官方封面檔名清單（`tool/build_cover_names.dart` 產生）。
const String coverNamesAsset = 'assets/cover_names.txt';

const Duration coverInterval = Duration(milliseconds: 250);

const int _maxFailures = 3;
const Duration _cooldown = Duration(minutes: 1);

/// 封面在官方網站的位置。
typedef CoverSource = ({NetRegion region, String fileName});

/// 讀 [coverNamesAsset]：一行一個檔名（不含 `.png`），只有日版有的後面加 ` jp`。
/// 回傳 `imageName` → 來源。
Map<String, CoverSource> parseCoverNames(String text) => {
  for (final line in text.split('\n'))
    if (line.trim().split(' ') case [final name, ...final rest]
        when name.isNotEmpty)
      catalogImageName('$name.png')!: (
        region: rest.contains('jp') ? NetRegion.jp : NetRegion.intl,
        fileName: '$name.png',
      ),
};

/// 一次封面請求。
class CoverRequest {
  CoverRequest(this.file, [this._cancel]);

  /// 封面檔；沒有或抓不到是 null，不丟例外。
  final Future<File?> file;
  final VoidCallback? _cancel;

  /// 不需要了。還沒開始下載的就不抓，[file] 會是 null。
  void cancel() => _cancel?.call();
}

/// 封面的來源（測試時換成假的）。
abstract interface class CoverStore {
  /// 本機封面索引讀完後完成，可以用 [cached] 查詢。
  Future<void> get cacheReady;

  /// 已經下載過的封面；還沒有（或還沒準備好）是 null。
  File? cached(String imageName);

  /// 要一張封面，沒下載過就排隊下載。
  CoverRequest request(String imageName);

  /// 剛下載好的 `imageName`；null 是之前不能下載、現在可以了，缺的再要一次。
  Stream<String?> get changes;

  /// 連續失敗，暫時不下載。
  bool get paused;

  /// 現在可以下載了；之前有因為不能下載而沒抓的，就從 [changes] 通知。
  void resume();
}

class _Waiter {
  _Waiter(this.imageName);

  final String imageName;
  final completer = Completer<File?>();
  bool cancelled = false;

  void complete(File? file) {
    if (!completer.isCompleted) completer.complete(file);
  }
}

/// 正式的實作。
class FileCoverStore implements CoverStore {
  FileCoverStore({
    this._cacheDirectory = getApplicationCacheDirectory,
    this._loadNames = _loadBundledNames,
    PlayerImageDownload? download,
    this._wait = Future<void>.delayed,
    this._now = DateTime.now,
    this._allowed = _always,
  }) : _download = download ?? _CoverDownloader().call;

  static const directoryName = 'covers';

  final Future<Directory> Function() _cacheDirectory;
  final Future<String> Function() _loadNames;
  final PlayerImageDownload _download;
  final Future<void> Function(Duration) _wait;
  final DateTime Function() _now;
  final Future<bool> Function() _allowed;
  final _changes = StreamController<String?>.broadcast();

  static Future<bool> _always() async => true;

  /// 有因為 [_allowed] 不准而沒抓的。
  bool _blocked = false;

  @override
  Stream<String?> get changes => _changes.stream;

  @override
  void resume() {
    if (!_blocked) return;
    _blocked = false;
    if (!_changes.isClosed) _changes.add(null);
  }

  void close() => _changes.close();

  static Future<String> _loadBundledNames() =>
      rootBundle.loadString(coverNamesAsset);

  Directory? _directory;
  Map<String, CoverSource> _names = const {};
  final Set<String> _downloaded = {};

  /// 這次開 app 期間官網說沒有的，不再問。
  final Set<String> _missing = {};
  final Queue<_Waiter> _queue = Queue();
  bool _running = false;
  int _failures = 0;
  DateTime? _pausedUntil;

  late final Future<bool> _ready = _prepare();

  @override
  Future<void> get cacheReady async {
    await _ready;
  }

  Future<bool> _prepare() async {
    try {
      final directory = Directory(
        '${(await _cacheDirectory()).path}/$directoryName',
      );
      await directory.create(recursive: true);
      final names = parseCoverNames(await _loadNames());
      await for (final entry in directory.list()) {
        if (entry is File) _downloaded.add(entry.uri.pathSegments.last);
      }
      _names = names;
      _directory = directory;
      return true;
    } catch (e) {
      debugPrint('[covers] not available: ${e.runtimeType}');
      return false;
    }
  }

  @override
  File? cached(String imageName) {
    final source = _names[imageName];
    return source != null && _downloaded.contains(source.fileName)
        ? File('${_directory!.path}/${source.fileName}')
        : null;
  }

  @override
  CoverRequest request(String imageName) {
    final waiter = _Waiter(imageName);
    _queue.add(waiter);
    unawaited(_run());
    return CoverRequest(waiter.completer.future, () {
      waiter.cancelled = true;
      waiter.complete(null);
    });
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    try {
      final ready = await _ready;
      while (_queue.isNotEmpty) {
        final waiter = _queue.removeFirst();
        if (waiter.cancelled) continue;
        waiter.complete(ready ? await _get(waiter) : null);
      }
    } finally {
      _running = false;
    }
  }

  Future<File?> _get(_Waiter waiter) async {
    final name = waiter.imageName;
    if (cached(name) case final file?) return file;
    final source = _names[name];
    if (source == null || _missing.contains(name) || paused) return null;
    if (!await _allowed()) {
      _blocked = true;
      return null;
    }
    await _wait(coverInterval);
    if (waiter.cancelled) return null;
    try {
      final bytes = await _download(
        source.region,
        Uri.https(
          source.region.host,
          '/maimai-mobile/img/Music/${source.fileName}',
        ),
      );
      // 先寫到別的名字再改名，中途被關掉才不會留下半張圖。
      final part = File('${_directory!.path}/part_${source.fileName}');
      // 執行期間系統可能清掉快取資料夾。
      await part.parent.create(recursive: true);
      await part.writeAsBytes(bytes, flush: true);
      await part.rename('${_directory!.path}/${source.fileName}');
      _downloaded.add(source.fileName);
      _failures = 0;
      if (!_changes.isClosed) _changes.add(name);
      return cached(name);
    } catch (e) {
      debugPrint('[covers] not downloaded: ${e.runtimeType}');
      if (e is HttpException || e is FormatException) _missing.add(name);
      if (++_failures >= _maxFailures) {
        _failures = 0;
        _pausedUntil = _now().add(_cooldown);
      }
      return null;
    }
  }

  @override
  bool get paused => _pausedUntil?.isAfter(_now()) ?? false;
}

/// 下載封面，同一區共用一個 [HttpClient]（連線可以重用）。
class _CoverDownloader {
  final Map<NetRegion, HttpClient> _clients = {};

  Future<Uint8List> call(NetRegion region, Uri uri) async {
    final client = _clients[region] ??= await _open(region);
    return fetchPlayerImage(client, uri).timeout(playerImageTimeout);
  }

  Future<HttpClient> _open(NetRegion region) async {
    final asset = netExtraTrustAsset(region);
    return netHttpClient(
      region,
      extraPem: asset == null
          ? null
          : (await rootBundle.load(asset)).buffer.asUint8List(),
    )..connectionTimeout = playerImageTimeout;
  }
}
