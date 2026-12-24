import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/song_matcher.dart';

import '../../support/catalog_fixture.dart';

SongMatcher matcherFromSample({Set<String> removed = const {}}) {
  final catalog = loadCatalogSample();
  final keys = <String, Set<(String, String)>>{};
  for (final c in catalog.charts) {
    (keys[c.songId] ??= {}).add((c.type, c.difficulty));
  }
  return SongMatcher([
    for (final s in catalog.songs)
      MatchableSong(
        id: s.id,
        title: s.title,
        category: s.category,
        imageName: s.imageName,
        removed: removed.contains(s.id),
        charts: keys[s.id] ?? const {},
      ),
  ]);
}

void main() {
  final m = matcherFromSample();

  test('標題完全相同、有這個譜面', () {
    expect(m.match(rawTitle: 'Fraq', type: 'dx', difficulty: 'master'), 'Fraq');
    // 沒有這個類型的譜面
    expect(
      m.match(rawTitle: 'Fraq', type: 'std', difficulty: 'master'),
      isNull,
    );
    // Re:MASTER 只有 Link 有
    expect(
      m.match(rawTitle: 'Link', type: 'std', difficulty: 'remaster'),
      'Link',
    );
  });

  test('官方封面檔名 → 目錄檔名；沒有類別時 Link 用封面區分，分不出來不猜', () {
    expect(catalogImageName(null), isNull);
    expect(
      catalogImageName('0000000000000002.png'),
      matches(RegExp(r'^[0-9a-f]{64}\.png$')),
    );
    final links = SongMatcher([
      for (final (i, id) in ['A', 'B'].indexed)
        MatchableSong(
          id: id,
          levels: {'$i'},
          title: 'Link',
          category: id,
          imageName: catalogImageName('000000000000000${i + 2}.png')!,
          removed: false,
          charts: const {('std', 'expert')},
        ),
    ]);
    String? match(String? file) => links.match(
      rawTitle: 'Link',
      type: 'std',
      difficulty: 'expert',
      imageName: catalogImageName(file),
      rawLevel: '0',
    );
    expect(match('0000000000000002.png'), 'A');
    expect(match('0000000000000003.png'), 'B');
    expect(match('0000000000000009.png'), isNull);
    expect(match(null), isNull);
  });

  test('Link 用類別區分（日文或國際版英文類別）', () {
    expect(
      m.match(rawTitle: 'Link', type: 'std', difficulty: 'master'),
      isNull,
    );
    expect(
      m.match(
        rawTitle: 'Link',
        type: 'std',
        difficulty: 'master',
        rawCategory: 'maimai',
      ),
      'Link',
    );
    expect(
      m.match(
        rawTitle: 'Link',
        type: 'std',
        difficulty: 'master',
        rawCategory: 'niconico＆VOCALOID',
      ),
      'Link（niconico＆ボーカロイド）',
    );
  });

  group('Link 的類別寫法', () {
    String? link(String? category, {String difficulty = 'master'}) => m.match(
      rawTitle: 'Link',
      type: 'std',
      difficulty: difficulty,
      rawCategory: category,
    );

    for (final c in [
      'niconico＆VOCALOID™', // 國際版頁面實際的寫法
      'niconico＆VOCALOID',
      'niconico&VOCALOID™',
      'niconico & VOCALOID®',
      'niconico\u3000＆\u00a0VOCALOID ™',
      'ｎｉｃｏｎｉｃｏ＆ＶＯＣＡＬＯＩＤ',
      'niconico＆ボーカロイド', // 日版
      'niconico & ボーカロイド',
    ]) {
      test('"$c" 是 niconico 那首，四個難度都對得到', () {
        for (final d in ['basic', 'advanced', 'expert', 'master']) {
          expect(link(c, difficulty: d), 'Link（niconico＆ボーカロイド）');
        }
      });
    }

    for (final c in ['maimai', ' maimai ', 'ｍａｉｍａｉ']) {
      test('"$c" 是 maimai 那首', () {
        for (final d in ['basic', 'advanced', 'expert', 'master']) {
          expect(link(c, difficulty: d), 'Link');
        }
      });
    }

    test('類別不明、是空的、或兩首都不是：null，不猜', () {
      for (final c in [
        null,
        '',
        '™',
        'niconico',
        'VOCALOID™',
        'POPS＆ANIME',
        'GAME＆VARIETY',
        '東方Project',
      ]) {
        expect(link(c), isNull, reason: '$c');
      }
    });
  });

  test('同名而且類別正規化後一樣：null', () {
    MatchableSong song(String id, String category) => MatchableSong(
      id: id,
      title: 'X',
      category: category,
      imageName: '$id.png',
      removed: false,
      charts: const {('dx', 'master')},
    );
    final same = SongMatcher([song('a', 'A＆B'), song('b', 'A & B')]);
    expect(
      same.match(
        rawTitle: 'X',
        type: 'dx',
        difficulty: 'master',
        rawCategory: 'A＆B',
      ),
      isNull,
    );
  });

  test('國際版的英文類別都換得到目錄裡的類別', () {
    final catalog = {for (final s in loadCatalogSample().songs) s.category};
    expect(catalog, containsAll(intlCategoryToJp.values));
  });

  test('分大小寫、不 trim', () {
    expect(
      m.match(rawTitle: 'TRUST', type: 'std', difficulty: 'master'),
      'TRUST',
    );
    expect(
      m.match(rawTitle: 'Trust', type: 'dx', difficulty: 'master'),
      'Trust',
    );
    expect(
      m.match(rawTitle: 'trust', type: 'dx', difficulty: 'master'),
      isNull,
    );
    expect(
      m.match(rawTitle: '\u3000', type: 'dx', difficulty: 'master'),
      '\u3000',
    );
    expect(m.match(rawTitle: '', type: 'dx', difficulty: 'master'), isNull);
  });

  test('已移除的歌：還在的優先，找不到才用已移除的', () {
    final r = matcherFromSample(removed: {'Fraq'});
    expect(r.match(rawTitle: 'Fraq', type: 'dx', difficulty: 'master'), 'Fraq');
  });
}
