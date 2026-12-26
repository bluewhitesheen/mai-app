// 分享、存到相簿的 Dart 端：暫存檔、失敗處理、其他平台；另外比對原生端要一致的字串。
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/share/image_export.dart';

const _main = 'android/app/src/main';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannelImageExporter.channel;
  final png = Uint8List.fromList([1, 2, 3]);

  late Directory cache;
  late MethodChannelImageExporter exporter;
  final calls = <MethodCall>[];
  final log = debugPrint;

  Future<bool> share(String name) => exporter.share([(png: png, name: name)]);

  Directory shared() =>
      Directory('${cache.path}/${MethodChannelImageExporter.directoryName}');
  List<String> files() => [
    for (final f in shared().listSync()) f.uri.pathSegments.last,
  ];
  void native(Object? Function(MethodCall call) respond) =>
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return respond(call);
      });

  setUp(() {
    debugPrint = (_, {wrapWidth}) {};
    calls.clear();
    cache = Directory.systemTemp.createTempSync('mai_export_test');
    exporter = MethodChannelImageExporter(cacheDirectory: () async => cache);
  });
  tearDown(() {
    debugPrint = log;
    messenger.setMockMethodCallHandler(channel, null);
    cache.deleteSync(recursive: true);
  });

  test('分享：先寫好檔案再叫原生端，之後留著給對方讀', () async {
    native((call) {
      final path = (call.arguments as Map)['path'] as String;
      expect(File(path).readAsBytesSync(), png);
      return true;
    });
    expect(await share('a.png'), isTrue);
    expect(calls.single.method, 'share');
    expect(files(), ['a.png']);
  });

  test('多張分享：先寫完整，再按順序一次交給原生端', () async {
    final second = Uint8List.fromList([3, 2, 1]);
    native((call) {
      final paths = (call.arguments as Map)['paths'] as List;
      expect(paths.map((path) => File(path as String).uri.pathSegments.last), [
        'a.png',
        'b.png',
      ]);
      expect(File(paths[0] as String).readAsBytesSync(), png);
      expect(File(paths[1] as String).readAsBytesSync(), second);
      return true;
    });
    expect(await exporter.share([]), isFalse);
    expect(
      await exporter.share([
        (png: png, name: 'a.png'),
        (png: second, name: 'b.png'),
      ]),
      isTrue,
    );
    expect(calls.single.method, 'share');
    expect(files(), unorderedEquals(['a.png', 'b.png']));
  });

  test('存檔：存完或失敗都刪掉暫存檔，不動分享中的那份', () async {
    native((_) => true);
    await share('a.png');
    expect(await exporter.save(png, 'a.png'), isTrue);
    expect(calls.last.method, 'save');
    expect((calls.last.arguments as Map)['name'], 'a.png');
    expect(files(), ['a.png']);

    native((_) => throw PlatformException(code: 'error'));
    expect(await exporter.save(png, 'b.png'), isFalse);
    expect(files(), ['a.png']);
  });

  test('超過保留時間的暫存檔會清掉', () async {
    native((_) => true);
    await share('old.png');
    File('${shared().path}/old.png').setLastModifiedSync(
      DateTime.now().subtract(sharedImageKeepFor + const Duration(minutes: 1)),
    );
    await share('new.png');
    expect(files(), ['new.png']);
  });

  test('失敗都回 false，不丟例外', () async {
    for (final Object? Function(MethodCall) respond in [
      (_) => false,
      (_) => null,
      (_) => throw PlatformException(code: 'error'),
    ]) {
      native(respond);
      expect(await share('a.png'), isFalse);
      expect(await exporter.save(png, 'a.png'), isFalse);
    }
    // 寫不進去
    native((_) => true);
    final broken = MethodChannelImageExporter(
      cacheDirectory: () async => throw const FileSystemException('full'),
    );
    expect(await broken.share([(png: png, name: 'a.png')]), isFalse);
  });

  test('支援的功能照原生端說的；沒有原生端就都不支援', () async {
    expect(await exporter.support(), (share: false, save: false));
    expect(await share('a.png'), isFalse);
    // Android 9 以下
    native((_) => {'share': true, 'save': false});
    expect(await exporter.support(), (share: true, save: false));
    native((_) => throw PlatformException(code: 'error'));
    expect(await exporter.support(), (share: false, save: false));
  });

  // 只比對原始碼的文字，不能代替實機測試；目的是有人改掉時會發現。
  test('跟原生端一致：channel、資料夾、權限', () {
    final kotlin = File(
      '$_main/kotlin/dev/yajusenpai/maiapp/ImageExportChannel.kt',
    ).readAsStringSync();
    for (final text in [
      channel.name,
      'support',
      'share',
      'save',
      'path',
      'paths',
    ]) {
      expect(kotlin, contains('"$text"'));
    }
    expect(kotlin, contains('Intent.ACTION_SEND_MULTIPLE'));
    expect(
      kotlin,
      contains('putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)'),
    );
    expect(
      kotlin,
      contains('uris.drop(1).forEach { addItem(ClipData.Item(it)) }'),
    );
    expect(kotlin, contains('Intent.FLAG_GRANT_READ_URI_PERMISSION'));
    final paths = File('$_main/res/xml/image_provider_paths.xml')
        .readAsStringSync();
    expect(RegExp(r'<[a-z-]*path .*/>').allMatches(paths).map((m) => m[0]), [
      '<cache-path name="images" '
          'path="${MethodChannelImageExporter.directoryName}/" />',
    ]);
    final manifest = File('$_main/AndroidManifest.xml').readAsStringSync();
    final provider = RegExp(r'<provider\s+android:name="\.ImageProvider"[^>]*>')
        .stringMatch(manifest)!;
    expect(provider, contains('android:exported="false"'));
    expect(
      provider,
      contains(r'android:authorities="${applicationId}.images"'),
    );
    // App 只宣告連線和附近機廳所需的權限。
    expect(
      RegExp(r'<uses-permission android:name="([^"]+)"')
          .allMatches(manifest)
          .map((m) => m[1]),
      [
        'android.permission.INTERNET',
        'android.permission.ACCESS_NETWORK_STATE',
        'android.permission.ACCESS_COARSE_LOCATION',
        'android.permission.ACCESS_FINE_LOCATION',
      ],
    );
  });
}
