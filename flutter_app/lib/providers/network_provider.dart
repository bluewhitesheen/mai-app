import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const MethodChannel _channel = MethodChannel('dev.yajusenpai.maiapp/network');

/// 目前用哪種網路。[wifi] 含有線網路。
enum NetworkKind { wifi, mobile, none }

/// 查目前用哪種網路。原生端是 `NetworkChannel.kt`；查不到（iOS 還沒做）當成
/// [NetworkKind.mobile]，不會誤用行動數據。
final networkKindProvider = Provider<Future<NetworkKind> Function()>(
  (ref) => _networkKind,
);

Future<NetworkKind> _networkKind() async {
  try {
    final name = await _channel.invokeMethod<String>('kind');
    return NetworkKind.values.asNameMap()[name] ?? NetworkKind.mobile;
  } on MissingPluginException {
    return NetworkKind.mobile;
  } on PlatformException {
    return NetworkKind.mobile;
  }
}
