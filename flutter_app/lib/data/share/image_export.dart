/// 把產生的圖片分享給別的 app，或存到相簿（T23）。
///
/// 原生端是 `android/app/src/main/kotlin/dev/yajusenpai/maiapp/ImageExportChannel.kt`，
/// 自己寫而不用套件：要做的事只有一個 ACTION_SEND 和一次 MediaStore 寫入。
/// 只有 Android 有做，其他平台 [ImageExporter.support] 兩個都是 false。
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 這台手機能做什麼
typedef ImageExportSupport = ({bool share, bool save});

abstract interface class ImageExporter {
  /// 不丟例外。
  Future<ImageExportSupport> support();

  /// 打開系統的分享選單。沒打開就回 false；打開後選了什麼、有沒有取消都不知道。
  /// 不丟例外。
  Future<bool> share(Uint8List png, String fileName);

  /// 存到相簿的 `Pictures/mai-app`，回傳有沒有存好。不丟例外。
  Future<bool> save(Uint8List png, String fileName);
}

/// 分享的暫存檔留多久。分享後對方 app 可能過一陣子才讀，不能馬上刪。
const sharedImageKeepFor = Duration(hours: 1);

/// 正式的實作。
class MethodChannelImageExporter implements ImageExporter {
  MethodChannelImageExporter({
    this._cacheDirectory = getTemporaryDirectory,
    this._now = DateTime.now,
  });

  static const MethodChannel channel = MethodChannel(
    'dev.yajusenpai.maiapp/image_export',
  );

  /// 快取資料夾裡放圖片的地方。原生端的 `res/xml/image_provider_paths.xml` 只開放
  /// 這一個，改名要一起改。快取不會被 Android 備份。
  static const directoryName = 'shared_images';

  final Future<Directory> Function() _cacheDirectory;
  final DateTime Function() _now;

  @override
  Future<ImageExportSupport> support() async {
    try {
      final result = await channel.invokeMapMethod<String, Object?>('support');
      return (share: result?['share'] == true, save: result?['save'] == true);
    } on MissingPluginException {
      return (share: false, save: false);
    } on PlatformException {
      return (share: false, save: false);
    }
  }

  @override
  Future<bool> share(Uint8List png, String fileName) =>
      _export('share', png, fileName);

  @override
  Future<bool> save(Uint8List png, String fileName) =>
      _export('save', png, fileName, deleteAfter: true);

  Future<bool> _export(
    String method,
    Uint8List png,
    String fileName, {
    bool deleteAfter = false,
  }) async {
    try {
      final directory = Directory(
        '${(await _cacheDirectory()).path}/$directoryName',
      );
      await directory.create(recursive: true);
      await _deleteOld(directory);
      // 存檔用的另外取名，刪除時才不會刪到分享中的那份
      final file = File(
        '${directory.path}/${deleteAfter ? 'save_' : ''}$fileName',
      );
      try {
        await file.writeAsBytes(png);
        return await channel.invokeMethod<bool>(method, {
              'path': file.path,
              'name': fileName,
            }) ??
            false;
      } finally {
        if (deleteAfter && await file.exists()) await file.delete();
      }
    } on Exception catch (e) {
      // 空間不夠、沒有原生端、原生端出錯。訊息可能有路徑，只記類別。
      debugPrint('[export] $method failed: ${e.runtimeType}');
      return false;
    }
  }

  /// 刪不掉沒關係，下次再刪；手機空間不夠時系統也會清快取
  Future<void> _deleteOld(Directory directory) async {
    try {
      await for (final entry in directory.list()) {
        if (entry is! File) continue;
        final age = _now().difference(await entry.lastModified());
        if (age > sharedImageKeepFor) await entry.delete();
      }
    } on FileSystemException catch (e) {
      debugPrint('[export] cleanup failed: ${e.runtimeType}');
    }
  }
}
