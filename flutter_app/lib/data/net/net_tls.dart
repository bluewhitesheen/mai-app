/// dio（Dart `HttpClient`）連 maimai DX NET 用的 TLS 設定。
///
/// 日版 `maimaidx.jp` 的伺服器只送葉憑證，沒送中繼憑證 GlobalSign GCC R46 OV
/// TLS CA 2025；Dart 的 `HttpClient` 不會照 AIA 去抓，用預設設定連會
/// `HandshakeException`（T12b 發現）。WebView 端用 Android 的 network security
/// config 處理（`android/app/src/main/res/xml/network_security_config.xml`），
/// 這裡是 Dart 端的同一個做法：
///
/// - 系統信任的根憑證照常信任（`withTrustedRoots: true`），**另外**多信任那張
///   中繼憑證。葉憑證的簽章、有效期間、主機名稱照樣要驗。
/// - 只給 [NetRegion.jp] 用；國際版的鏈是完整的，用 Dart 預設的設定。
/// - **絕不**用 `badCertificateCallback` 放行，也沒有任何略過驗證的寫法。
///
/// 憑證檔 [netJpIntermediateCertAsset] 和 `res/raw/` 那份逐位元組相同
/// （`test/data/net/net_tls_test.dart` 會比對），SHA-256 指紋見
/// [netJpIntermediateCertSha256]。中繼憑證 2029-06-23 到期；SEGA 補上中繼憑證
/// 或換 CA 時，兩邊要一起移除或照 network_security_config.xml 的步驟重新驗證後替換。
///
/// 這個檔案只用 `dart:io`，`tool/check_jp_tls.dart` 也直接用它。
library;

import 'dart:io';

import 'net_regions.dart';

/// 日版要多信任的中繼憑證（PEM），在 `pubspec.yaml` 登記成 asset。
const String netJpIntermediateCertAsset =
    'assets/certs/globalsign_gcc_r46_ov_tls_ca_2025.pem';

/// [netJpIntermediateCertAsset] 的 SHA-256 指紋（DER），跟
/// network_security_config.xml 註解裡的相同。
const String netJpIntermediateCertSha256 =
    'D1:60:E2:DE:4E:56:CB:10:B6:6C:1C:B0:AD:CB:79:CF:'
    '93:C7:8D:CD:9D:B3:0C:20:18:22:02:62:C0:40:63:F9';

/// [region] 需要多信任的憑證 asset；null 表示用 Dart 預設的設定。
String? netExtraTrustAsset(NetRegion region) => switch (region) {
  NetRegion.jp => netJpIntermediateCertAsset,
  NetRegion.intl => null,
};

/// 系統根憑證加上 [extraPem]（PEM 格式的憑證）的 [SecurityContext]。
SecurityContext netSecurityContext(List<int> extraPem) =>
    SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(extraPem);

/// [region] 用的 [HttpClient]。[extraPem] 是 [netExtraTrustAsset] 讀出來的
/// 內容；null（國際版）就用預設的 `HttpClient()`。
HttpClient netHttpClient(NetRegion region, {List<int>? extraPem}) {
  final needsExtra = netExtraTrustAsset(region) != null;
  if (needsExtra && extraPem == null) {
    throw ArgumentError('${region.name} 需要額外的信任憑證');
  }
  if (!needsExtra) return HttpClient();
  return HttpClient(context: netSecurityContext(extraPem!));
}
