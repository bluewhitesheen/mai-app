/// 把官方成績頁上的曲名對應到目錄的 songId（`notes/T15_data_sources.md` §5.3）。
///
/// 目前做的步驟：
/// 1. 用完全相同的標題找一般歌曲（不含宴），而且要有這個（類型, 難度）的譜面。
///    優先找還在目錄裡的歌，找不到才找已移除（`removed`）的歌。
/// 2. 找到多首（目前只有 `Link`／`Link（niconico＆ボーカロイド）`）時，用類別區分；
///    國際版頁面的英文類別名稱會先換成日文。再不行就用封面檔名。
/// 3. 還是無法唯一決定就回傳 null（未對應）。
///
/// 還沒做（留給 T17／T18）：NFKC 正規化後再找一次、從官方封面檔名算出
/// 目錄的 `imageName`（sha256）、等級和資料不同的提示。
library;

/// 國際版頁面的類別名稱 → 目錄（精簡格式）的日文類別名稱。
/// 其他類別兩邊寫法一樣（T15 報告 §5.2，部分是推測）。
const intlCategoryToJp = {
  'POPS＆ANIME': 'POPS＆アニメ',
  'niconico＆VOCALOID': 'niconico＆ボーカロイド',
  'GAME＆VARIETY': 'ゲーム＆バラエティ',
};

class MatchableSong {
  const MatchableSong({
    required this.id,
    required this.title,
    required this.category,
    required this.imageName,
    required this.removed,
    required this.charts,
  });

  final String id;
  final String title;
  final String category;
  final String imageName;
  final bool removed;

  /// 這首歌有的（類型, 難度）
  final Set<(String, String)> charts;
}

class SongMatcher {
  SongMatcher(Iterable<MatchableSong> songs) {
    for (final s in songs) {
      (_byTitle[s.title] ??= []).add(s);
    }
  }

  final Map<String, List<MatchableSong>> _byTitle = {};

  /// 找不到或無法唯一決定時回傳 null。
  ///
  /// [rawTitle] 要原樣傳入，不要 trim。[imageName] 是目錄格式的封面檔名（sha256 + `.png`）。
  String? match({
    required String rawTitle,
    required String type,
    required String difficulty,
    String? rawCategory,
    String? imageName,
  }) {
    final all = (_byTitle[rawTitle] ?? const <MatchableSong>[])
        .where((s) => s.charts.contains((type, difficulty)))
        .toList();
    final active = all.where((s) => !s.removed).toList();
    return _pick(active, rawCategory, imageName) ??
        (active.isEmpty ? _pick(all, rawCategory, imageName) : null);
  }

  String? _pick(
    List<MatchableSong> candidates,
    String? rawCategory,
    String? imageName,
  ) {
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) return candidates.single.id;
    if (rawCategory != null) {
      final jp = intlCategoryToJp[rawCategory] ?? rawCategory;
      final byCategory = candidates.where((s) => s.category == jp).toList();
      if (byCategory.length == 1) return byCategory.single.id;
    }
    if (imageName != null) {
      final byImage = candidates.where((s) => s.imageName == imageName);
      if (byImage.length == 1) return byImage.single.id;
    }
    return null;
  }
}
