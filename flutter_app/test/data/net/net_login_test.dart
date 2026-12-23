import 'package:flutter_test/flutter_test.dart';

import 'package:mai_app/data/net/net_login.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/net_session.dart';

void main() {
  group('isNetLoggedInUrl（預設國際版）', () {
    bool loggedIn(String url) => isNetLoggedInUrl(Uri.parse(url));

    test('/maimai-mobile/ 底下的頁面算登入完成', () {
      expect(loggedIn('https://maimaidx-eng.com/maimai-mobile/'), isTrue);
      expect(loggedIn('https://maimaidx-eng.com/maimai-mobile/home/'), isTrue);
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/record/musicGenre/'),
        isTrue,
      );
    });

    test('query、fragment 不影響判斷', () {
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/?ssid=abc123'),
        isTrue,
      );
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/home/#top'),
        isTrue,
      );
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/error/?err=1'),
        isFalse,
      );
      // query 裡出現 /maimai-mobile/ 也不算
      expect(
        loggedIn('https://maimaidx-eng.com/?next=/maimai-mobile/home/'),
        isFalse,
      );
    });

    test('error 頁不算', () {
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/error/'),
        isFalse,
      );
      expect(loggedIn('https://maimaidx-eng.com/maimai-mobile/error'), isFalse);
      expect(
        loggedIn('https://maimaidx-eng.com/maimai-mobile/error/index'),
        isFalse,
      );
    });

    test('首頁、其他路徑不算', () {
      expect(loggedIn('https://maimaidx-eng.com/'), isFalse);
      expect(loggedIn('https://maimaidx-eng.com/maimai-mobile'), isFalse);
      expect(loggedIn('https://maimaidx-eng.com/maimai-mobilex/'), isFalse);
      expect(loggedIn('https://maimaidx-eng.com/en/maimai-mobile/'), isFalse);
    });

    test('其他 host 不算（含登入閘道、日版、仿冒網域）', () {
      expect(
        loggedIn('https://lng-tgk-aime-gw.am-all.net/common_auth/login'),
        isFalse,
      );
      expect(loggedIn('https://maimaidx.jp/maimai-mobile/home/'), isFalse);
      expect(
        loggedIn('https://maimaidx-eng.com.evil.example/maimai-mobile/home/'),
        isFalse,
      );
      expect(
        loggedIn('https://sub.maimaidx-eng.com/maimai-mobile/home/'),
        isFalse,
      );
    });

    test('host 大小寫不影響；非 http(s) 不算', () {
      expect(loggedIn('https://MAIMAIDX-ENG.COM/maimai-mobile/home/'), isTrue);
      expect(loggedIn('about:blank'), isFalse);
      expect(loggedIn('file:///maimai-mobile/home/'), isFalse);
    });

    test('指定日版時看日版 host', () {
      final jp = Uri.parse('https://maimaidx.jp/maimai-mobile/home/');
      expect(isNetLoggedInUrl(jp, region: NetRegion.jp), isTrue);
      final intl = Uri.parse('https://maimaidx-eng.com/maimai-mobile/home/');
      expect(isNetLoggedInUrl(intl, region: NetRegion.jp), isFalse);
    });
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
}
