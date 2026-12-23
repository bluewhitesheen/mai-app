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
