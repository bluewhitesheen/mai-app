import 'dart:io';

import 'package:flutter/services.dart';

/// 載入 Flutter SDK 附的 Roboto（Android 預設字型）給測試用。
///
/// 測試預設的 FlutterTest 字型每個字都是 1em 寬，比真的字寬很多，量不出
/// 「預設字級下文字會不會被截斷」。載入後 theme 裡沒指定字型的文字都改用
/// Roboto 排版（中日文字 Roboto 沒有，寬度不準，只能看英數字）。
///
/// 字型是整個 test isolate 共用的，所以只在獨立的測試檔的 `setUpAll` 呼叫。
Future<void> loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    throw StateError('找不到 FLUTTER_ROOT，請用 flutter test 執行');
  }
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final name in ['regular', 'medium', 'bold', 'black']) {
    final bytes = File('$dir/roboto-$name.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
