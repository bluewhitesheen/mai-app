import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_tls.dart';

/// WebView 用的那份（network_security_config.xml 引用）。
const _androidRawPem =
    'android/app/src/main/res/raw/globalsign_gcc_r46_ov_tls_ca_2025.pem';

/// PEM 裡第一張憑證的 DER。
List<int> _der(String pem) {
  final body = RegExp(
    r'-----BEGIN CERTIFICATE-----([\s\S]+?)-----END CERTIFICATE-----',
  ).firstMatch(pem)!.group(1)!;
  return base64.decode(body.replaceAll(RegExp(r'\s'), ''));
}

String _fingerprint(List<int> der) => sha256
    .convert(der)
    .bytes
    .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
    .join(':');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dio 用的憑證和 WebView 那份逐位元組相同', () {
    final asset = File(netJpIntermediateCertAsset).readAsBytesSync();
    final raw = File(_androidRawPem).readAsBytesSync();
    expect(asset, raw);
  });

  test('憑證的 SHA-256 指紋是驗證過的那張（GlobalSign GCC R46 OV TLS CA 2025）', () {
    final pem = File(netJpIntermediateCertAsset).readAsStringSync();
    expect(
      RegExp('BEGIN CERTIFICATE').allMatches(pem).length,
      1,
      reason: '只放一張憑證',
    );
    expect(_fingerprint(_der(pem)), netJpIntermediateCertSha256);
    // network_security_config.xml 註解寫的指紋也一樣
    final nsc = File('android/app/src/main/res/xml/network_security_config.xml')
        .readAsStringSync();
    expect(nsc, contains(netJpIntermediateCertSha256));
  });

  test('憑證有登記成 asset，app 讀得到', () async {
    final data = await rootBundle.load(netJpIntermediateCertAsset);
    expect(
      data.buffer.asUint8List(),
      File(netJpIntermediateCertAsset).readAsBytesSync(),
    );
  });

  test('只有日版要多信任憑證，國際版用預設', () {
    expect(netExtraTrustAsset(NetRegion.jp), netJpIntermediateCertAsset);
    expect(netExtraTrustAsset(NetRegion.intl), isNull);
  });

  test('用這張憑證建得出 SecurityContext／HttpClient', () {
    final pem = File(netJpIntermediateCertAsset).readAsBytesSync();
    expect(netSecurityContext(pem), isA<SecurityContext>());
    netHttpClient(NetRegion.jp, extraPem: pem).close(force: true);
    netHttpClient(NetRegion.intl).close(force: true);
  });

  test('日版沒給憑證就拒絕建 client（不會默默用預設）', () {
    expect(() => netHttpClient(NetRegion.jp), throwsArgumentError);
  });

  test('lib 底下沒有任何略過憑證驗證的寫法', () {
    final dir = Directory('lib');
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      // 註解裡可以提（說明不准用），程式碼不行。
      final src = f
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(src, isNot(contains('badCertificateCallback')), reason: f.path);
      expect(src, isNot(contains('validateCertificate')), reason: f.path);
    }
  });
}
