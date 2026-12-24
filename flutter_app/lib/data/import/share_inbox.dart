/// 別的 app 分享給 mai-app 的檔案，和用 Chrome 打開官網（T14c）。
///
/// 原生端在 `android/app/src/main/kotlin/dev/yajusenpai/maiapp/`：
/// `ShareReceiverActivity` 收檔案，`ShareInbox` 存著等這裡來取，`ShareChannel`
/// 是另一頭的 MethodChannel。只有 Android 有做，其他平台一律當成沒有檔案。
library;

import 'dart:async';

import 'package:flutter/services.dart';

import '../net/net_regions.dart';

/// 從分享選單收到的東西
sealed class SharedItem {
  const SharedItem();
}

/// 收到一個檔案。內容還沒檢查過，不一定是匯出檔。
final class SharedFile extends SharedItem {
  const SharedFile(this.path);

  /// 在 app 的快取資料夾裡。讀完要刪掉，裡面有玩家名稱和成績。
  final String path;
}

/// 有人分享進來，但拿不到檔案
final class SharedError extends SharedItem {
  const SharedError(this.kind);

  final SharedErrorKind kind;
}

/// 名稱跟原生端的 `ShareInbox.Failure` 一致。
enum SharedErrorKind {
  /// 只有文字、沒有檔案，或不是 mai-app 能讀的來源
  notFile,

  /// 檔案超過 8 MB
  tooBig,

  /// 讀不到、讀太久，或手機空間不夠
  readFailed,
}

/// 用法：先聽 [arrivals]，再呼叫一次 [take]（app 可能就是被分享打開的），
/// 之後每次 [arrivals] 有事件就再 [take]。
abstract interface class ShareInbox {
  /// 取走新收到的，沒有就回 null。同一個只會拿到一次。不丟例外。
  Future<SharedItem?> take();

  /// app 開著時又收到新的。事件只是通知，[take] 仍然可能回 null（已經取走了）。
  Stream<void> get arrivals;

  /// 打開 [region] 的官網，優先用 Chrome，沒有就用預設瀏覽器。
  /// 沒有打開就回 false。不丟例外。
  Future<bool> openOfficialSite(NetRegion region);
}

/// 正式的實作，整個 app 只建一個。
class MethodChannelShareInbox implements ShareInbox {
  static const MethodChannel channel = MethodChannel(
    'dev.yajusenpai.maiapp/share',
  );

  /// 沒有人聽的時候不接通知，Flutter 會先留著最後一個，等有人聽再送來。
  late final StreamController<void> _arrivals = StreamController.broadcast(
    onListen: () => channel.setMethodCallHandler(_onCall),
    onCancel: () => channel.setMethodCallHandler(null),
  );

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'sharedArrived') throw MissingPluginException();
    _arrivals.add(null);
  }

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<SharedItem?> take() async {
    final Map<String, Object?>? result;
    try {
      result = await channel.invokeMapMethod<String, Object?>('takeShared');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return const SharedError(SharedErrorKind.readFailed);
    }
    if (result == null) return null;
    if (result['path'] case final String path) return SharedFile(path);
    return SharedError(
      SharedErrorKind.values.asNameMap()[result['error']] ??
          SharedErrorKind.readFailed,
    );
  }

  @override
  Future<bool> openOfficialSite(NetRegion region) async {
    try {
      final opened = await channel.invokeMethod<bool>('openOfficialSite', {
        'url': region.home,
      });
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
