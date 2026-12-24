/// OTA 的版本檔（`/v1/manifest.json`，T17a）：型別與解析。純資料，不連網路。
///
/// 不認得的欄位一律忽略。`manifestVersion` 不是 [otaManifestVersion] 就整份不處理。
library;

import 'dart:convert';

import 'ota_client.dart';

/// 這個 app 看得懂的版本檔版本。
const otaManifestVersion = 1;

class OtaManifest {
  const OtaManifest({required this.catalog, required this.covers});

  final OtaCatalogEntry catalog;

  /// null 表示封面停用
  final OtaCovers? covers;
}

/// 版本檔裡的 `catalog`：目前發佈的歌曲資料。
///
/// 格式版本支不支援、大小有沒有超過上限，下載時才檢查，這樣歌曲資料不能用時
/// 封面設定還是能套用。
class OtaCatalogEntry {
  const OtaCatalogEntry({
    required this.formatVersion,
    required this.dataVersion,
    required this.sourceDate,
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.songCount,
    required this.chartCount,
  });

  final int formatVersion;
  final String dataVersion;

  /// `YYYY-MM-DD`
  final String sourceDate;
  final Uri url;

  /// 解壓後內容的 sha256（小寫 16 進位）
  final String sha256;

  /// 解壓後的大小
  final int bytes;
  final int songCount;
  final int chartCount;
}

/// 版本檔裡的 `covers`。
class OtaCovers {
  const OtaCovers({required this.baseUrl});

  /// 一定以 `/` 結尾，沒有 query 和 fragment（[parseOtaCoversBaseUrl]）
  final Uri baseUrl;

  /// 封面 [imageName] 的網址。檔名不是 64 碼小寫 16 進位加 `.png` 就回 null。
  Uri? urlOf(String imageName) =>
      _imageNamePattern.hasMatch(imageName) ? baseUrl.resolve(imageName) : null;
}

final _imageNamePattern = RegExp(r'^[0-9a-f]{64}\.png$');
final _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// 解析版本檔的內容（UTF-8 的 JSON）。
///
/// `manifestVersion` 不支援丟 [OtaErrorKind.unsupportedVersion]，網址不符合
/// [allowUrl] 丟 [OtaErrorKind.badUrl]，其他問題丟 [OtaErrorKind.invalidContent]。
OtaManifest parseOtaManifest(
  List<int> bytes, {
  OtaUrlPolicy allowUrl = isHttpsUrl,
}) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } on FormatException catch (e) {
    throw _invalid('不是 JSON（${e.message}）');
  }
  if (json is! Map) throw _invalid('最上層不是物件');
  final version = json['manifestVersion'];
  if (version is! int) throw _invalid('缺少 manifestVersion');
  if (version != otaManifestVersion) {
    throw OtaException(
      OtaErrorKind.unsupportedVersion,
      '版本檔的版本是 $version，這個 app 只支援 $otaManifestVersion',
    );
  }

  final c = json['catalog'];
  if (c is! Map) throw _invalid('catalog 不是物件');
  // null 會讓 app 刪掉已下載的封面，所以少了欄位不能當成 null
  if (!json.containsKey('covers')) throw _invalid('缺少 covers');
  final covers = json['covers'];
  if (covers is! Map?) throw _invalid('covers 不是物件或 null');

  return OtaManifest(
    catalog: OtaCatalogEntry(
      formatVersion: _positive(c, 'formatVersion'),
      dataVersion: _string(c, 'dataVersion'),
      sourceDate: _string(c, 'sourceDate', _datePattern),
      url: _url(c['url'], 'catalog.url', allowUrl),
      sha256: _string(c, 'sha256', _sha256Pattern),
      bytes: _positive(c, 'bytes'),
      songCount: _positive(c, 'songCount'),
      chartCount: _positive(c, 'chartCount'),
    ),
    covers: covers == null
        ? null
        : OtaCovers(
            baseUrl: parseOtaCoversBaseUrl(
              covers['baseUrl'],
              allowUrl: allowUrl,
            ),
          ),
  );
}

/// 檢查封面的 `baseUrl`，整理成可以直接接檔名的樣子：結尾沒有 `/` 就補上，
/// 帶 query 或 fragment 的拒絕（接上檔名會變成別的意思）。
Uri parseOtaCoversBaseUrl(
  Object? value, {
  OtaUrlPolicy allowUrl = isHttpsUrl,
}) {
  final url = _url(value, 'covers.baseUrl', allowUrl);
  if (url.hasQuery || url.hasFragment) {
    throw const OtaException(
      OtaErrorKind.badUrl,
      '版本檔：covers.baseUrl 不能有 query 或 fragment',
    );
  }
  return url.path.endsWith('/') ? url : url.replace(path: '${url.path}/');
}

OtaException _invalid(String what) =>
    OtaException(OtaErrorKind.invalidContent, '版本檔：$what');

Uri _url(Object? value, String where, OtaUrlPolicy allowUrl) {
  if (value is! String) throw _invalid('$where 不是字串');
  final url = Uri.tryParse(value);
  if (url == null || !allowUrl(url)) {
    throw OtaException(OtaErrorKind.badUrl, '版本檔：$where 不是 https 網址');
  }
  return url;
}

String _string(Map<Object?, Object?> m, String key, [RegExp? pattern]) {
  final v = m[key];
  if (v is String && v.isNotEmpty && (pattern?.hasMatch(v) ?? true)) return v;
  throw _invalid('catalog.$key 不是有效的字串');
}

int _positive(Map<Object?, Object?> m, String key) {
  final v = m[key];
  if (v is int && v > 0) return v;
  throw _invalid('catalog.$key 不是正整數');
}
