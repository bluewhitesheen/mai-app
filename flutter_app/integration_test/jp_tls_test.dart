// 在 Android 實機上確認 dio 用的 TLS 設定（lib/data/net/net_tls.dart）連得上日版。
// 手動執行，`flutter test`（只跑 test/）不會跑；要連網，每組連 maimaidx.jp 一次，
// 不帶 cookie、不跟隨轉址、不讀內容：
//   flutter test integration_test/jp_tls_test.dart -d <裝置>
//
// Android 上 Dart 用 BoringSSL 自己驗、不抓 AIA，所以：
// - app 的設定（系統根憑證＋從 asset 讀的中繼憑證）：握手成功。
// - 對照組，Dart 預設的 HttpClient()：HandshakeException。
//   對照組連上了表示 SEGA 補上了中繼憑證，見 network_security_config.xml 的註解。
// 桌機上的同一個檢查見 tool/check_jp_tls.dart。
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_tls.dart';

Future<Object> _probe(HttpClient client) async {
  client.connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(Uri.parse(NetRegion.jp.home));
    request.followRedirects = false;
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  } on HandshakeException catch (e) {
    return e;
  } finally {
    client.close(force: true);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('日版：app 的設定握手成功，預設設定 HandshakeException', (tester) async {
    final pem = (await rootBundle.load(
      netExtraTrustAsset(NetRegion.jp)!,
    )).buffer.asUint8List();

    final app = await _probe(netHttpClient(NetRegion.jp, extraPem: pem));
    // ignore: avoid_print
    print('[tls-check] app context: $app');
    final plain = await _probe(HttpClient());
    // ignore: avoid_print
    print('[tls-check] default context: $plain');

    expect(app, isA<int>());
    expect(plain, isA<HandshakeException>());
  });
}
