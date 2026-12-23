import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_login.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';

void main() {
  // 使用者提供的實際登入後網址（2026-12-23）：兩區都是 /maimai-mobile/home/。
  for (final (region, other) in [
    (NetRegion.intl, NetRegion.jp),
    (NetRegion.jp, NetRegion.intl),
  ]) {
    group('isNetLoggedInUrl（${region.name}）', () {
      bool loggedIn(String url) =>
          isNetLoggedInUrl(Uri.parse(url), region: region);
      final base = 'https://${region.host}';

      test('會員首頁算登入完成（有沒有結尾斜線都算）', () {
        expect(loggedIn('$base/maimai-mobile/home/'), isTrue);
        expect(loggedIn('$base/maimai-mobile/home'), isTrue);
        expect(loggedIn('$base/maimai-mobile/home/index'), isTrue);
      });

      test('query、fragment 不影響判斷', () {
        expect(loggedIn('$base/maimai-mobile/home/?x=1'), isTrue);
        expect(loggedIn('$base/maimai-mobile/home#top'), isTrue);
        expect(loggedIn('$base/maimai-mobile/?x=1'), isFalse);
        // query 裡出現 home 路徑也不算
        expect(loggedIn('$base/?next=/maimai-mobile/home/'), isFalse);
      });

      test('登入頁、submit、error、其他路徑不算', () {
        expect(loggedIn('$base/maimai-mobile/'), isFalse);
        expect(loggedIn('$base/maimai-mobile'), isFalse);
        expect(loggedIn('$base/maimai-mobile/submit/'), isFalse);
        expect(loggedIn('$base/maimai-mobile/error/'), isFalse);
        expect(loggedIn('$base/maimai-mobile/homework/'), isFalse);
        expect(loggedIn('$base/maimai-mobile/homeXXX'), isFalse);
        expect(loggedIn('$base/maimai-mobile/record/musicGenre/'), isFalse);
        expect(loggedIn('$base/en/maimai-mobile/home/'), isFalse);
        expect(loggedIn('$base/'), isFalse);
        expect(loggedIn(base), isFalse);
      });

      test('另一區的 host 不算', () {
        expect(loggedIn('https://${other.host}/maimai-mobile/home/'), isFalse);
      });

      test('只接受 https', () {
        expect(loggedIn('http://${region.host}/maimai-mobile/home/'), isFalse);
        expect(loggedIn('about:blank'), isFalse);
        expect(loggedIn('file:///maimai-mobile/home/'), isFalse);
      });

      test('仿冒、子網域、登入閘道的 host 不算', () {
        expect(
          loggedIn('https://${region.host}.evil.com/maimai-mobile/home/'),
          isFalse,
        );
        expect(
          loggedIn('https://sub.${region.host}/maimai-mobile/home/'),
          isFalse,
        );
        expect(
          loggedIn('https://lng-tgk-aime-gw.am-all.net/common_auth/login'),
          isFalse,
        );
      });

      test('host 大小寫不影響', () {
        expect(
          loggedIn('https://${region.host.toUpperCase()}/maimai-mobile/home/'),
          isTrue,
        );
      });
    });
  }

  test('isNetLoggedInUrl 預設是國際版', () {
    expect(
      isNetLoggedInUrl(
        Uri.parse('https://maimaidx-eng.com/maimai-mobile/home/'),
      ),
      isTrue,
    );
    expect(
      isNetLoggedInUrl(Uri.parse('https://maimaidx.jp/maimai-mobile/home/')),
      isFalse,
    );
  });

  group('log 字串', () {
    test('nav 只有 scheme、host、path，沒有 query、fragment、userinfo', () {
      final url = Uri.parse(
        'https://user:pw@maimaidx-eng.com:443/maimai-mobile/?ssid=SECRET#frag',
      );
      final line = netNavLogLine(url);
      expect(line, '[sync] nav: https://maimaidx-eng.com/maimai-mobile/');
      for (final leak in ['SECRET', 'ssid', '?', '#', 'frag', 'user', 'pw']) {
        expect(line, isNot(contains(leak)), reason: leak);
      }
    });

    test('沒有 query 的網址照原樣', () {
      expect(
        netUrlForLog(
          Uri.parse('https://lng-tgk-aime-gw.am-all.net/common_auth/login'),
        ),
        'https://lng-tgk-aime-gw.am-all.net/common_auth/login',
      );
    });

    test('cookies 只有名稱，去重複、排序', () {
      expect(
        netCookiesLogLine(['userId', 'clal', '_t', 'userId']),
        '[sync] cookies: _t, clal, userId',
      );
      expect(netCookiesLogLine(const []), '[sync] cookies: (none)');
    });

    test('NetSession／NetCookie 的 toString 不含值', () {
      final session = NetSession(
        region: NetRegion.intl,
        cookies: const [
          NetCookie(name: 'userId', value: 'VALUE-1'),
          NetCookie(name: '_t', value: 'VALUE-2'),
          NetCookie(name: '_t', value: 'VALUE-3'),
        ],
        loggedInAt: DateTime(2026, 12, 22, 21, 5),
      );
      expect(session.cookieNames, ['_t', 'userId']);
      expect(session.cookies, hasLength(3));
      final text = '$session ${session.cookies}';
      expect(text, isNot(contains('VALUE')));
      expect(text, contains('userId'));
    });
  });

  test('cookie 網址是 https://<host>/', () {
    expect(netCookieUrl().toString(), 'https://maimaidx-eng.com/');
    expect(
      netCookieUrl(region: NetRegion.jp).toString(),
      'https://maimaidx.jp/',
    );
  });

  group('netSslFailure', () {
    test('沒有 sslError 不算失敗（交給系統預設驗證）', () {
      expect(netSslFailure(host: 'maimaidx.jp', hasSslError: false), isNull);
      expect(
        netSslFailure(
          host: 'maimaidx.jp',
          hasSslError: false,
          codeName: 'UNTRUSTED',
          region: NetRegion.jp,
        ),
        isNull,
      );
    });

    test('iOS 的正常憑證（UNSPECIFIED）不算失敗', () {
      expect(
        netSslFailure(
          host: 'maimaidx.jp',
          hasSslError: true,
          codeName: netSslOkCodeName,
          region: NetRegion.jp,
        ),
        isNull,
      );
    });

    test('NET 本身的 host 失敗：記 log、蓋錯誤畫面', () {
      final failure = netSslFailure(
        host: 'maimaidx.jp',
        hasSslError: true,
        codeName: 'UNTRUSTED',
        region: NetRegion.jp,
      );
      expect(failure, isNotNull);
      expect(failure!.logLine, '[sync] ssl error: maimaidx.jp UNTRUSTED');
      expect(failure.message, contains('maimaidx.jp'));
    });

    test('host 比對不分大小寫', () {
      final failure = netSslFailure(
        host: 'MaimaiDX.jp',
        hasSslError: true,
        codeName: 'UNTRUSTED',
        region: NetRegion.jp,
      );
      expect(failure?.message, isNotNull);
    });

    test('其他 host（子資源）失敗：只記 log，不蓋錯誤畫面', () {
      final failure = netSslFailure(
        host: 'cdn.example.com',
        hasSslError: true,
        codeName: 'DATE_INVALID',
        region: NetRegion.jp,
      );
      expect(failure, isNotNull);
      expect(failure!.message, isNull);
      expect(failure.logLine, '[sync] ssl error: cdn.example.com DATE_INVALID');
    });

    test('別區的 host 不蓋錯誤畫面', () {
      final failure = netSslFailure(
        host: 'maimaidx.jp',
        hasSslError: true,
        codeName: 'UNTRUSTED',
      );
      expect(failure, isNotNull);
      expect(failure!.message, isNull);
    });

    test('認不得的 code 也算失敗', () {
      final failure = netSslFailure(
        host: 'maimaidx-eng.com',
        hasSslError: true,
      );
      expect(failure?.code, 'unknown');
      expect(failure?.message, isNotNull);
    });
  });
}
