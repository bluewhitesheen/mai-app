import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/ota/ota_client.dart';

import 'catalog_fixture.dart';

/// 丟出（或 Future 失敗於）[kind] 的 [OtaException]
Matcher throwsOta(OtaErrorKind kind, {int? statusCode}) => throwsA(
  isA<OtaException>()
      .having((e) => e.kind, 'kind', kind)
      .having((e) => e.statusCode, 'statusCode', statusCode),
);

/// 版本檔的 JSON，內容和「架構說明」第 7 節的範例相同（專案 ID 換成假的）
Map<String, Object?> sampleManifestJson() => {
  'manifestVersion': 1,
  'publishedAt': '2026-12-24T04:32:36Z',
  'catalog': <String, Object?>{
    'formatVersion': 1,
    'dataVersion': '2026-12-19+05d16746ec66',
    'sourceDate': '2026-12-19',
    'url': 'https://p.example/v1/catalog/catalog-d229de03138c2dd0.json',
    'sha256':
        'd229de03138c2dd06809f480cfcd68961f60c3047cedd6463bcaa7433f6e8c70',
    'bytes': 1120566,
    'songCount': 1716,
    'chartCount': 7372,
  },
  'covers': <String, Object?>{'baseUrl': 'https://p.example/covers/'},
};

/// 1x1 的 PNG
Uint8List samplePng() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

/// 1x1 的 WebP
Uint8List sampleWebp() =>
    base64Decode('UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA');

/// 「發佈新版」：fixture 的歌曲資料換掉版本和日期，[edit] 再改內容。
Map<String, Object?> publishedCatalogJson({
  String dataVersion = 'new',
  String sourceDate = '2026-12-19',
  void Function(List<Map<String, Object?>> songs)? edit,
}) {
  final json = loadCatalogSampleJson()
    ..['dataVersion'] = dataVersion
    ..['sourceDate'] = sourceDate;
  final songs = (json['songs']! as List<Object?>).cast<Map<String, Object?>>();
  edit?.call(songs);
  return json..['songs'] = songs;
}

/// 本機的假發佈網站：`/v1/manifest.json` 和歌曲資料（gzip，跟 Hosting 一樣）。
class FakeOtaSite {
  FakeOtaSite._(this._server) {
    publish(publishedCatalogJson());
    _server.listen(_handle);
  }

  static Future<FakeOtaSite> start() async =>
      FakeOtaSite._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;

  /// 收到的請求路徑
  final hits = <String>[];

  /// 路徑 → 改成這樣回應（沒列的照常）
  final overrides = <String, Future<void> Function(HttpRequest)>{};

  late Map<String, Object?> manifest;
  late Uint8List _catalog;

  static const manifestPath = '/v1/manifest.json';
  static const catalogPath = '/v1/catalog/catalog.json';

  String get base => 'http://127.0.0.1:${_server.port}';
  Uri get manifestUrl => Uri.parse('$base$manifestPath');
  Map<String, Object?> get entry =>
      manifest['catalog']! as Map<String, Object?>;

  /// 換上 [json]，版本檔跟著算好；要測不一致就之後再改 [entry]
  void publish(Map<String, Object?> json) {
    _catalog = utf8.encode(jsonEncode(json));
    final songs = json['songs']! as List<Object?>;
    manifest = sampleManifestJson()
      ..['catalog'] = <String, Object?>{
        'formatVersion': json['formatVersion'],
        'dataVersion': json['dataVersion'],
        'sourceDate': json['sourceDate'],
        'url': '$base$catalogPath',
        'sha256': '${sha256.convert(_catalog)}',
        'bytes': _catalog.length,
        'songCount': songs.length,
        'chartCount': songs.fold<int>(
          0,
          (n, s) => n + ((s! as Map)['charts'] as List).length,
        ),
      }
      ..['covers'] = <String, Object?>{'baseUrl': '$base/covers/'};
  }

  /// [path] 一律回 [status]
  void failWith(String path, int status) => overrides[path] = (r) {
    r.response.statusCode = status;
    return r.response.close();
  };

  /// [path] 收到請求就斷線
  void disconnect(String path) =>
      overrides[path] = (r) async =>
          (await r.response.detachSocket(writeHeaders: false)).destroy();

  /// [path] 的內容（未壓縮）；沒有這個檔案是 null
  Uint8List? bodyOf(String path) => switch (path) {
    manifestPath => utf8.encode(jsonEncode(manifest)),
    catalogPath => _catalog,
    _ => null,
  };

  Future<void> _handle(HttpRequest r) async {
    hits.add(r.uri.path);
    try {
      if (overrides[r.uri.path] case final override?) return await override(r);
      final body = bodyOf(r.uri.path);
      if (body == null) {
        r.response.statusCode = HttpStatus.notFound;
      } else {
        r.response
          ..headers.set('content-encoding', 'gzip')
          ..add(gzip.encode(body));
      }
      await r.response.close();
    } on IOException {
      // client 中斷連線
    }
  }

  Future<void> close() => _server.close(force: true);
}
