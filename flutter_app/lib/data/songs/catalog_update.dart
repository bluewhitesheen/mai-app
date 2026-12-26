/// 線上更新歌曲資料：從使用者的 mai-bot repo 拿 `data.json`，在手機上轉成我們的
/// 格式，比裝著的新才換掉。
///
/// 沒變就只有一個 304 回應。下載失敗、格式對不上、內容不合理都保留原本的資料。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';

import '../db/app_database.dart';
import 'catalog.dart';
import 'catalog_builder.dart';
import 'catalog_import.dart';

final Uri remoteCatalogUri = Uri.https(
  'raw.githubusercontent.com',
  '/bluewhitesheen/mai-bot/main/data.json',
);

/// 解壓後最大多少。2026-12 是 5.1 MB。
const int remoteCatalogMaxBytes = 20 * 1024 * 1024;

const Duration remoteCatalogTimeout = Duration(minutes: 1);

/// 一個版本要有幾首歌才算「目前版本」。手機上沒有人確認，不能讓一首標錯版本的歌
/// 換掉整個新曲枠。歷代新版本開版當天 9～44 首，近年都是 17 首以上。
const int remoteMinVersionSongs = 10;

/// 新資料的歌曲數少於裝著的這個比例就不換。
const double remoteMinSongRatio = 0.95;

/// 下載到的檔案。
typedef RemoteCatalog = ({Uint8List bytes, String? etag});

/// 下載；內容跟 [etag] 那一份一樣就回傳 null，失敗丟例外。
typedef RemoteCatalogFetch = Future<RemoteCatalog?> Function(String? etag);

/// data.json 轉成 [Catalog]；不用換掉 [installed] 時回傳 null。
typedef RemoteCatalogConverter = Future<Catalog?> Function(
  Uint8List bytes,
  InstalledCatalog? installed,
);

enum CatalogUpdateStatus { updated, upToDate, failed }

Future<RemoteCatalog?> fetchRemoteCatalog(String? etag, {Uri? uri}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    return await _fetch(
      client,
      uri ?? remoteCatalogUri,
      etag,
    ).timeout(remoteCatalogTimeout);
  } finally {
    client.close(force: true);
  }
}

Future<RemoteCatalog?> _fetch(HttpClient client, Uri uri, String? etag) async {
  final request = await client.getUrl(uri);
  request.followRedirects = false;
  if (etag != null) request.headers.set(HttpHeaders.ifNoneMatchHeader, etag);
  final response = await request.close();
  if (response.statusCode == HttpStatus.notModified) return null;
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('HTTP ${response.statusCode}');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response) {
    bytes.add(chunk);
    if (bytes.length > remoteCatalogMaxBytes) {
      throw const HttpException('歌曲資料太大');
    }
  }
  return (
    bytes: bytes.takeBytes(),
    etag: response.headers.value(HttpHeaders.etagHeader),
  );
}

/// 在呼叫端的 isolate 轉檔。格式錯誤丟 [FormatException]。
Catalog? convertRemoteCatalog(
  Uint8List bytes,
  InstalledCatalog? installed, {
  int minVersionSongs = remoteMinVersionSongs,
}) {
  final built = buildCatalog(
    jsonDecode(utf8.decode(bytes)),
    minVersionSongs: minVersionSongs,
  );
  final catalog = parseCatalog(jsonDecode(built.json));
  return shouldImportCatalog(
        dataVersion: catalog.dataVersion,
        sourceDate: catalog.sourceDate,
        installed: installed,
        bundled: false,
      )
      ? catalog
      : null;
}

/// [convertRemoteCatalog] 放在新的 isolate 跑（正式 app 用這個）。
Future<Catalog?> convertRemoteCatalogInBackground(
  Uint8List bytes,
  InstalledCatalog? installed,
) => Isolate.run(
  () => convertRemoteCatalog(bytes, installed),
  debugName: 'catalog update',
);

/// 檢查並更新，不丟例外。要在內建資料匯入完之後呼叫。
Future<CatalogUpdateStatus> updateCatalog(
  AppDatabase db, {
  RemoteCatalogFetch fetch = fetchRemoteCatalog,
  RemoteCatalogConverter convert = convertRemoteCatalogInBackground,
  DateTime? now,
}) async {
  var step = 'download';
  try {
    final meta = await db.catalogDao.currentMeta();
    final remote = await fetch(
      _etagFor(await db.userDao.savedCatalogCheck(), meta?.dataVersion),
    );
    if (remote == null) return CatalogUpdateStatus.upToDate;

    step = 'convert';
    final catalog = await convert(remote.bytes, installedCatalogOf(meta));
    if (catalog != null) {
      checkCatalogContent(catalog);
      if (meta != null &&
          catalog.songs.length < meta.songCount * remoteMinSongRatio) {
        throw CatalogRejectedException(
          '歌曲從 ${meta.songCount} 首變成 ${catalog.songs.length} 首',
        );
      }
      step = 'database write';
      final replaced = await db.catalogDao.replaceCatalog(
        catalog,
        source: CatalogSource.downloaded,
        now: now,
      );
      debugPrint(
        '[catalog] updated to ${catalog.dataVersion}: '
        '${replaced.songs} songs, ${replaced.charts} charts '
        '(was ${meta?.dataVersion ?? 'empty'})',
      );
    }
    step = 'save etag';
    await db.userDao.saveCatalogCheck(
      _encodeCheck(remote.etag, catalog?.dataVersion ?? meta?.dataVersion),
    );
    return catalog == null
        ? CatalogUpdateStatus.upToDate
        : CatalogUpdateStatus.updated;
  } catch (e) {
    // 資料庫例外可能帶著使用者的曲名，FormatException 會附上原始內容，都不整個印。
    final detail = switch (e) {
      FormatException(:final message) => message,
      CatalogRejectedException(:final message) => message,
      HttpException(:final message) => message,
      _ => '',
    };
    debugPrint('[catalog] update failed at $step (${e.runtimeType}) $detail');
    // 資料已經換掉，只是沒記到 ETag：下次會再下載一次，不算失敗。
    return step == 'save etag'
        ? CatalogUpdateStatus.updated
        : CatalogUpdateStatus.failed;
  }
}

/// ETag 要連同「當時檢查完裝著哪一份」和轉檔規則一起記：其中一個變了，就算檔案
/// 沒變也要重新比對。
String _encodeCheck(String? etag, String? dataVersion) => jsonEncode({
  'etag': etag,
  'dataVersion': dataVersion,
  'builder': catalogBuilderRevision,
});

String? _etagFor(String? saved, String? dataVersion) {
  if (saved == null || dataVersion == null) return null;
  try {
    final json = jsonDecode(saved);
    if (json is Map &&
        json['dataVersion'] == dataVersion &&
        json['builder'] == catalogBuilderRevision &&
        json['etag'] is String) {
      return json['etag'] as String;
    }
  } on FormatException {
    // 讀不懂就當作沒檢查過。
  }
  return null;
}
