import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const MethodChannel _channel = MethodChannel('dev.yajusenpai.maiapp/screen');

/// 讓螢幕保持開啟（true）或恢復原本的設定（false）。只有 Android 有做（`ScreenChannel.kt`）；
/// 做不到就算了，不丟例外，所以不用等它。
final keepScreenOnProvider = Provider<void Function(bool on)>(
  (ref) => _keepScreenOn,
);

Future<void> _keepScreenOn(bool on) async {
  try {
    await _channel.invokeMethod<void>('keepOn', on);
  } on MissingPluginException {
    // iOS、測試
  } on PlatformException {
    // 螢幕照系統設定關掉而已
  }
}
