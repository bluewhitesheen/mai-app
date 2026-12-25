import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/tab_preferences.dart';

void main() {
  test('空值與未知項目使用預設', () {
    for (final stored in [null, '', ',unknown,-future,']) {
      expect(parseTabPreferences(stored), defaultTabPreferences());
    }
  });

  test('未知項目丟棄，重複取第一個，缺的補在設定前', () {
    expect(
      encodeTabPreferences(
        parseTabPreferences(' -songs,unknown,-settings,songs,rating,-rating '),
      ),
      '-songs,home,history,arcades,settings,rating',
    );
  });

  test('沒有設定時補在最後，保留已有的順序和隱藏狀態', () {
    expect(
      encodeTabPreferences(parseTabPreferences('arcades,-home')),
      'arcades,-home,songs,rating,history,settings',
    );
  });

  test('只剩設定時回到預設', () {
    expect(
      parseTabPreferences('settings,-arcades,-home,-songs,-rating,-history'),
      defaultTabPreferences(),
    );
  });

  test('設定與另一個分頁都顯示就保留自訂順序', () {
    const stored = 'settings,-arcades,-home,-songs,rating,-history';
    expect(encodeTabPreferences(parseTabPreferences(stored)), stored);
  });
}
