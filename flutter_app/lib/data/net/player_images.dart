/// 玩家卡用的官方圖片：大頭貼、段位、階級、Rating 框、稱號底條、名牌、Frame。
///
/// 圖片網址由會員首頁（[NetPlayer]）和收藏品頁（`net_collection.dart`）讀出來，下載後存在
/// `<app 支援資料夾>/player_images/<區域>/`，離線也能顯示。每種圖只留目前這一張，
/// 檔名含官方檔名和版本，所以檔案在就是下載過了，不會重抓。
///
/// 這些圖不用登入就能下載，所以**不帶 cookie**。只連那一區的 maimai DX NET、
/// 只抓 `/maimai-mobile/img/` 底下的 PNG，一張一張抓、不重試。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'net_collection.dart';
import 'net_player_parser.dart';
import 'net_regions.dart';
import 'net_tls.dart';

/// 存在本機的圖（PNG）；沒有的是 null。
@immutable
class PlayerImages {
  const PlayerImages({
    this.icon,
    this.courseRank,
    this.classRank,
    this.ratingBase,
    this.titleBase,
    this.nameplate,
    this.frame,
  });

  static const none = PlayerImages();

  final Uint8List? icon;
  final Uint8List? courseRank;
  final Uint8List? classRank;
  final Uint8List? ratingBase;

  /// 稱號的底條，顏色照稀有度。
  final Uint8List? titleBase;
  final Uint8List? nameplate;
  final Uint8List? frame;
}

/// 圖片的儲存（測試時換成假的）。都不丟例外：少了圖片只是不顯示。
abstract interface class PlayerImageStore {
  Future<PlayerImages> load(NetRegion region);

  /// 把 [region] 的圖換成 [player] 這一份。下載失敗的留著舊圖，頁面上沒有的刪掉。
  /// 名牌和 Frame 不在首頁上，不會動到。
  Future<void> update(NetRegion region, NetPlayer player);

  /// 把 [region] 的名牌或 Frame 換成 [src]。下載失敗的留著舊圖。
  Future<void> updateCollection(
    NetRegion region,
    NetCollectionKind kind,
    String src,
  );
}

/// 下載一張圖；失敗就丟例外。
typedef PlayerImageDownload = Future<Uint8List> Function(NetRegion, Uri);

/// 一張圖最大多少。實際約 2～100 KB。
const int playerImageMaxBytes = 1024 * 1024;

/// 一張圖最多等多久。
const Duration playerImageTimeout = Duration(seconds: 8);

const _pathPrefix = '/maimai-mobile/img/';

/// 可以下載的網址才回傳，其他（別的主機、http、別的路徑）是 null。
Uri? playerImageUri(NetRegion region, String? src) {
  if (src == null) return null;
  final base = Uri.https(region.host, _pathPrefix);
  final parsed = Uri.tryParse(src);
  if (parsed == null) return null;
  final uri = base.resolveUri(parsed);
  final ok =
      uri.scheme == 'https' &&
      uri.host == region.host &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      uri.path.startsWith(_pathPrefix) &&
      uri.path.endsWith('.png');
  return ok ? uri : null;
}

const _titleRarities = {'normal', 'bronze', 'silver', 'gold', 'rainbow'};

/// 稱號底條的圖片（官方 CSS 的 `.trophy_<稀有度>` 用的那張）；沒看過的稀有度是 null。
String? titleBaseImagePath(String? rarity) {
  final name = rarity?.toLowerCase();
  return _titleRarities.contains(name)
      ? '${_pathPrefix}trophy_$name.png'
      : null;
}

/// 正式的實作。
class FilePlayerImageStore implements PlayerImageStore {
  FilePlayerImageStore({
    this._supportDirectory = getApplicationSupportDirectory,
    this._download = downloadPlayerImage,
  });

  static const directoryName = 'player_images';

  final Future<Directory> Function() _supportDirectory;
  final PlayerImageDownload _download;

  /// 前一次 [update]。排隊做，晚開始的才會是最後的結果。
  Future<void> _last = Future.value();

  Future<Directory> _directory(NetRegion region) async => Directory(
    '${(await _supportDirectory()).path}/$directoryName/${region.name}',
  );

  @override
  Future<PlayerImages> load(NetRegion region) async {
    try {
      final directory = await _directory(region);
      if (!await directory.exists()) return PlayerImages.none;
      final files = await _files(directory);
      Future<Uint8List?> read(_Kind kind) async {
        final file = files.where((f) => kind.owns(_nameOf(f))).firstOrNull;
        return file?.readAsBytes();
      }

      return PlayerImages(
        icon: await read(_Kind.icon),
        courseRank: await read(_Kind.course),
        classRank: await read(_Kind.classRank),
        ratingBase: await read(_Kind.rating),
        titleBase: await read(_Kind.title),
        nameplate: await read(_Kind.nameplate),
        frame: await read(_Kind.frame),
      );
    } catch (e) {
      debugPrint('[images] cannot load: ${e.runtimeType}');
      return PlayerImages.none;
    }
  }

  @override
  Future<void> update(NetRegion region, NetPlayer player) => _enqueue(region, [
    (_Kind.icon, player.iconUrl),
    (_Kind.course, player.courseRankImageUrl),
    (_Kind.classRank, player.classRankImageUrl),
    (_Kind.rating, player.ratingBaseImageUrl),
    (_Kind.title, titleBaseImagePath(player.titleRarity)),
  ]);

  @override
  Future<void> updateCollection(
    NetRegion region,
    NetCollectionKind kind,
    String src,
  ) => _enqueue(region, [
    (
      switch (kind) {
        NetCollectionKind.nameplate => _Kind.nameplate,
        NetCollectionKind.frame => _Kind.frame,
      },
      src,
    ),
  ]);

  Future<void> _enqueue(NetRegion region, List<(_Kind, String?)> images) =>
      _last = _last.then((_) => _update(region, images));

  Future<void> _update(NetRegion region, List<(_Kind, String?)> images) async {
    for (final (kind, src) in images) {
      try {
        await _updateOne(await _directory(region), region, kind, src);
      } catch (e) {
        // 例外可能帶網址，log 只印型別。
        debugPrint('[images] ${kind.name} not updated: ${e.runtimeType}');
      }
    }
  }

  Future<void> _updateOne(
    Directory directory,
    NetRegion region,
    _Kind kind,
    String? src,
  ) async {
    final uri = playerImageUri(region, src);
    // 有網址但不能用，可能是官方改版：留著舊圖。
    if (uri == null && src != null) {
      debugPrint('[images] ${kind.name} skipped: unexpected url');
      return;
    }
    final name = uri == null ? null : kind.fileName(uri);
    if (name != null) {
      final file = File('${directory.path}/$name');
      if (!await file.exists()) {
        final bytes = await _download(region, uri!);
        await directory.create(recursive: true);
        // 先寫到別的名字再改名，中途被關掉才不會留下半張圖。
        final part = File('${directory.path}/part_$name');
        await part.writeAsBytes(bytes, flush: true);
        await part.rename(file.path);
      }
    }
    if (!await directory.exists()) return;
    for (final f in await _files(directory)) {
      final old = _nameOf(f);
      if (old != name && kind.owns(old)) await f.delete();
    }
  }

  static Future<List<File>> _files(Directory directory) async => [
    await for (final e in directory.list())
      if (e is File) e,
  ];

  static String _nameOf(File file) => file.uri.pathSegments.last;
}

enum _Kind {
  icon,
  course,
  classRank,
  rating,
  title,
  nameplate,
  frame;

  bool owns(String fileName) => fileName.startsWith('${name}_');

  /// 官方檔名加上版本（`?ver=1.65`），只留安全的字元。
  String fileName(Uri uri) {
    final raw = '${uri.query}_${uri.pathSegments.last}';
    return '${name}_${raw.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}';
  }
}

/// 下載 [uri]（要先過 [playerImageUri]）。不帶 cookie、不跟轉址。
Future<Uint8List> downloadPlayerImage(NetRegion region, Uri uri) async {
  final asset = netExtraTrustAsset(region);
  final extraPem = asset == null
      ? null
      : (await rootBundle.load(asset)).buffer.asUint8List();
  final client = netHttpClient(region, extraPem: extraPem);
  try {
    return await fetchPlayerImage(client, uri).timeout(playerImageTimeout);
  } finally {
    client.close(force: true);
  }
}

/// 用 [client] 抓 [uri]，確認是 PNG、沒有超過 [playerImageMaxBytes]。
@visibleForTesting
Future<Uint8List> fetchPlayerImage(HttpClient client, Uri uri) async {
  final request = await client.getUrl(uri);
  request.followRedirects = false;
  final response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('status ${response.statusCode}');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response) {
    bytes.add(chunk);
    if (bytes.length > playerImageMaxBytes) {
      throw const HttpException('too big');
    }
  }
  final png = bytes.takeBytes();
  const magic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (png.length < magic.length ||
      !listEquals(png.sublist(0, magic.length), magic)) {
    throw const FormatException('not a PNG');
  }
  return png;
}
