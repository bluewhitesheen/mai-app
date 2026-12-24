// 分享收件匣的 Dart 端：回傳格式、通知、其他平台。原生端用假的 channel 代替，
// 另外比對 Kotlin 和 manifest 裡要一致的字串。
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/import/share_inbox.dart';
import 'package:mai_app/data/net/net_regions.dart';

const _kotlin = 'android/app/src/main/kotlin/dev/yajusenpai/maiapp';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannelShareInbox.channel;

  late MethodChannelShareInbox inbox;
  final calls = <MethodCall>[];

  /// 原生端對每個呼叫都回 [respond] 的結果
  void native(Object? Function(MethodCall call) respond) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return respond(call);
    });
  }

  /// 原生端呼叫 Dart
  Future<ByteData?> fromNative(String method) async {
    ByteData? reply;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method)),
      (data) => reply = data,
    );
    return reply;
  }

  setUp(() {
    calls.clear();
    inbox = MethodChannelShareInbox();
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('take', () {
    test('沒有新檔案', () async {
      native((_) => null);
      expect(await inbox.take(), isNull);
      expect(calls.single.method, 'takeShared');
    });

    test('有檔案', () async {
      native((_) => {'path': '/cache/share_inbox/taken-1.bin'});
      final item = await inbox.take();
      expect((item! as SharedFile).path, '/cache/share_inbox/taken-1.bin');
    });

    for (final kind in SharedErrorKind.values) {
      test('錯誤 ${kind.name}', () async {
        native((_) => {'error': kind.name});
        expect((await inbox.take())! as SharedError, _hasKind(kind));
      });
    }

    test('認不得的回傳當成讀取失敗', () async {
      for (final Object result in [
        {'error': 'somethingNew'},
        {'path': 3},
        <String, Object?>{},
      ]) {
        native((_) => result);
        expect(await inbox.take(), _hasKind(SharedErrorKind.readFailed));
      }
    });

    test('原生端出錯當成讀取失敗', () async {
      native((_) => throw PlatformException(code: 'error'));
      expect(await inbox.take(), _hasKind(SharedErrorKind.readFailed));
    });
  });

  group('arrivals', () {
    test('原生通知就有事件，取消後不再收', () async {
      var count = 0;
      final subscription = inbox.arrivals.listen((_) => count++);
      await fromNative('sharedArrived');
      await fromNative('sharedArrived');
      expect(count, 2);

      await subscription.cancel();
      await fromNative('sharedArrived');
      expect(count, 2);
    });

    test('還沒有人聽時的通知會留到開始聽', () async {
      // 不能用 handlePlatformMessage：測試的 messenger 會繞過 Flutter 的暫存
      ServicesBinding.instance.channelBuffers.push(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('sharedArrived')),
        (_) {},
      );
      await expectLater(inbox.arrivals, emits(null));
    });

    test('不認得的通知不當成新檔案', () async {
      var count = 0;
      final subscription = inbox.arrivals.listen((_) => count++);
      addTearDown(subscription.cancel);
      expect(await fromNative('other'), isNull);
      expect(count, 0);
    });
  });

  group('openOfficialSite', () {
    test('傳那一區的網址，回傳有沒有打開', () async {
      for (final region in NetRegion.values) {
        for (final opened in [true, false]) {
          calls.clear();
          native((_) => opened);
          expect(await inbox.openOfficialSite(region), opened);
          expect(calls.single.method, 'openOfficialSite');
          expect(calls.single.arguments, {'url': region.home});
        }
      }
    });

    test('原生端出錯或沒回結果就是沒打開', () async {
      native((_) => null);
      expect(await inbox.openOfficialSite(NetRegion.intl), isFalse);
      native((_) => throw PlatformException(code: 'error'));
      expect(await inbox.openOfficialSite(NetRegion.intl), isFalse);
    });
  });

  test('沒有原生端的平台不丟例外', () async {
    expect(await inbox.take(), isNull);
    expect(await inbox.openOfficialSite(NetRegion.jp), isFalse);
    final subscription = inbox.arrivals.listen((_) {});
    await subscription.cancel();
  });

  group('跟原生端一致', () {
    test('channel、方法、允許的網址', () {
      final source = File('$_kotlin/ShareChannel.kt').readAsStringSync();
      for (final text in [
        channel.name,
        'takeShared',
        'sharedArrived',
        'openOfficialSite',
        for (final region in NetRegion.values) region.home,
      ]) {
        expect(source, contains('"$text"'));
      }
    });

    test('錯誤代碼', () {
      final source = File('$_kotlin/ShareInbox.kt').readAsStringSync();
      final codes = RegExp(
        r'^\s+[A-Z_]+\("(\w+)"\),$',
        multiLine: true,
      ).allMatches(source).map((m) => m[1]);
      expect(codes, SharedErrorKind.values.map((k) => k.name));
    });

    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    /// manifest 裡第一個符合 [tag] 的開始標籤。
    String startTag(String tag) => RegExp('<$tag[^>]*>').stringMatch(manifest)!;
    final receiver = startTag(
      r'activity\s+android:name="\.ShareReceiverActivity"',
    );

    test('分享選單的名稱跟書籤面板說的一樣', () {
      // 主要名稱用 application 的，activity 的是副標題
      for (final tag in [startTag('application'), receiver]) {
        expect(tag, contains('android:label="mai-app"'));
      }
      expect(
        File('tool/bookmarklet/src/main.js').readAsStringSync(),
        contains('傳到 mai-app'),
      );
    });

    // 下面兩個只比對原始碼的文字，不能代替實機測試；目的是有人改掉時會發現。
    test('只開一份 MainActivity、最近使用清單沒有空白項目的設定', () {
      final main = startTag(r'activity\s+android:name="\.MainActivity"');
      expect(main, contains('android:launchMode="singleTop"'));
      expect(main, contains('android:taskAffinity=""'));
      for (final attribute in [
        'android:documentLaunchMode="always"',
        'android:taskAffinity=""',
        'android:excludeFromRecents="true"',
        'android:autoRemoveFromRecents="true"',
      ]) {
        expect(receiver, contains(attribute));
      }
      final source = File('$_kotlin/ShareReceiverActivity.kt')
          .readAsStringSync();
      expect(
        RegExp(r'Intent\.FLAG_ACTIVITY_\w+')
            .allMatches(source)
            .map((m) => m[0]),
        ['Intent.FLAG_ACTIVITY_NEW_TASK', 'Intent.FLAG_ACTIVITY_CLEAR_TOP'],
      );
    });

    test('分享來的 Uri 的檢查、大小上限', () {
      final receiverSource = File('$_kotlin/ShareReceiverActivity.kt')
          .readAsStringSync();
      for (final check in [
        'if (intent?.action != Intent.ACTION_SEND) return null',
        'if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null',
        'return uri.takeIf { provider?.packageName != packageName }',
      ]) {
        expect(receiverSource, contains(check));
      }
      final inboxSource = File('$_kotlin/ShareInbox.kt').readAsStringSync();
      expect(exportFileMaxBytes, 8 * 1024 * 1024);
      expect(inboxSource, contains('const val MAX_BYTES = 8L * 1024 * 1024'));
      expect(
        inboxSource,
        contains('if (total > MAX_BYTES) return Failure.TOO_BIG'),
      );
    });
  });
}

Matcher _hasKind(SharedErrorKind kind) =>
    isA<SharedError>().having((e) => e.kind, 'kind', kind);
