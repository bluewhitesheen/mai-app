// 手動整合檢查：dio 用的 TLS 設定（lib/data/net/net_tls.dart）連得上日版 maimaidx.jp。
// 不放在 test/ 底下，`flutter test` 不會跑。要連網；每一組連 maimaidx.jp 一次，
// 不帶 cookie、不跟隨轉址、不讀內容，只看握手和 HTTP 狀態碼。
//
// 在 flutter_app/ 執行：
//   dart run tool/check_jp_tls.dart [--root <GlobalSign Root R46 的 PEM>]
//
// 1. app 實際用的 netHttpClient(NetRegion.jp)：握手要成功。
// 2. 對照組，Dart 預設的 HttpClient()：
//    - Linux／Android 上 Dart 自己用 BoringSSL 驗、不抓 AIA，要 HandshakeException。
//    - Windows／macOS 上 Dart 交給系統的驗證程式，系統會照 AIA 補抓中繼憑證，
//      所以對照組也會連上，只當參考，不算失敗。這時請加 --root 跑第 3 組。
// 3. 有 --root 時，只用 BoringSSL、不碰系統信任庫的一組（跟 Android 的行為一樣）：
//    - 只信任 Root R46：要 HandshakeException（證明伺服器沒送中繼憑證）。
//    - Root R46＋中繼憑證：握手要成功（證明多信任這張就補齊了鏈）。
//    Root R46 可以從實機拿：
//      adb shell cat /apex/com.android.conscrypt/cacerts/1b0f7e5c.0 > root.txt
//      openssl x509 -in root.txt -out root_r46.pem
//    SHA-256 4F:A3:12:6D:8D:3A:11:D1:C4:85:5A:4F:80:7C:BA:D6:CF:91:9D:3A:5A:88:B0:3B:EA:2C:63:72:D9:3C:40:C9
//
// 結果都符合預期 exit 0，否則 exit 1。
//
// 對照組在 Linux 上連上了，表示 SEGA 補上了中繼憑證，可以考慮移除額外的信任設定
// （見 android/app/src/main/res/xml/network_security_config.xml 的註解）。
import 'dart:io';

import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_tls.dart';

final _url = Uri.parse(NetRegion.jp.home);

/// 連一次，回傳 `ok HTTP <code>` 或 `HandshakeException: ...`。
Future<String> _probe(HttpClient client) async {
  client.connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(_url);
    request.followRedirects = false;
    final response = await request.close();
    await response.drain<void>();
    return 'ok HTTP ${response.statusCode}';
  } on HandshakeException catch (e) {
    return 'HandshakeException: ${e.osError?.message ?? e.message}';
  } finally {
    client.close(force: true);
  }
}

bool _ok(String r) => r.startsWith('ok');
bool _handshakeFailed(String r) => r.startsWith('HandshakeException');

Future<void> main(List<String> args) async {
  final rootIndex = args.indexOf('--root');
  final rootPath = rootIndex >= 0 && rootIndex + 1 < args.length
      ? args[rootIndex + 1]
      : null;
  final pem = File(netJpIntermediateCertAsset).readAsBytesSync();
  final results = <bool>[];

  final app = await _probe(netHttpClient(NetRegion.jp, extraPem: pem));
  stdout.writeln('1. app 用的設定（系統根憑證＋中繼憑證）：$app');
  results.add(_ok(app));

  final plain = await _probe(HttpClient());
  final osVerifier = Platform.isWindows || Platform.isMacOS;
  stdout.writeln(
    '2. 對照組 Dart 預設設定：$plain'
    '${osVerifier ? '（${Platform.operatingSystem} 交給系統驗證，只當參考）' : ''}',
  );
  if (!osVerifier) results.add(_handshakeFailed(plain));

  if (rootPath != null) {
    final root = File(rootPath).readAsBytesSync();
    final rootOnly = await _probe(
      HttpClient(
        context: SecurityContext(withTrustedRoots: false)
          ..setTrustedCertificatesBytes(root),
      ),
    );
    stdout.writeln('3a. 只用 BoringSSL、只信任 Root R46（對照組）：$rootOnly');
    final rootAndCert = await _probe(
      HttpClient(
        context: SecurityContext(withTrustedRoots: false)
          ..setTrustedCertificatesBytes(root)
          ..setTrustedCertificatesBytes(pem),
      ),
    );
    stdout.writeln('3b. 只用 BoringSSL、Root R46＋中繼憑證：$rootAndCert');
    results
      ..add(_handshakeFailed(rootOnly))
      ..add(_ok(rootAndCert));
  } else if (osVerifier) {
    stdout.writeln('（沒有 --root：這個平台上沒有會失敗的對照組）');
  }

  final ok = results.every((r) => r);
  stdout.writeln(ok ? '結果符合預期' : '結果不符合預期');
  exitCode = ok ? 0 : 1;
}
