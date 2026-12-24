// 檢查 test/fixtures/ 的 HTML 沒有殘留真實帳號的資料（規則見
// support/fixture_privacy.dart）。壓縮過的匯出檔在 tool/bookmarklet_test.dart
// 解開後用同一套規則檢查。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_privacy.dart';

void main() {
  final files = Directory('test/fixtures')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.html'))
      .toList();

  test('有 fixture 可以檢查', () => expect(files.length, greaterThan(7)));

  for (final file in files) {
    final name = file.uri.pathSegments.last;
    test(name, () {
      expectNoPersonalData(name, file.readAsStringSync());
    });
  }
}
