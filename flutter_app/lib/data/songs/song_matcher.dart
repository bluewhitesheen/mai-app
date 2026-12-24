/// 把官方成績頁上的曲名對應到目錄的 songId（`notes/T15_data_sources.md` §5.3）。
///
/// 目前做的步驟：
/// 1. 用完全相同的標題找歌曲，而且要有這個（類型, 難度）的譜面。
///    優先找還在目錄裡的歌，找不到才找已移除（`removed`）的歌。
/// 2. 找到多首時，用類別區分；
///    國際版頁面的英文類別名稱會先換成日文，兩邊都用 [normalizeCategory] 忽略寫法
///    差異後再比。再不行就用封面檔名。
/// 3. 宴再比對日版或國際版等級。還是無法唯一決定就回傳 null（未對應）。
///
/// 遊玩紀錄頁沒有類別，但有封面，用 [catalogImageName] 換成目錄的檔名再比。
///
/// 還沒做：NFKC 正規化後再找一次、等級和資料不同的提示。
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'catalog.dart';

/// 官方封面檔名（`img/Music/` 底下的 `<16 位十六進位>.png`）→ 目錄的 `imageName`：
/// 日版封面網址的 sha256 加 `.png`（上游 arcade-songs 的命名法）。null 回 null。
///
/// 國際版頁面的檔名跟日版一樣，但雜湊的一律是**日版**網址：2026-12-24 用國際版
/// 真實頁面核對，封面全部對到曲名相同的歌；用國際版網址算的一張都對不到。
String? catalogImageName(String? officialFileName) => officialFileName == null
    ? null
    : '${sha256.convert(utf8.encode('https://maimaidx.jp/maimai-mobile/img/Music/$officialFileName'))}.png';

/// 國際版頁面的類別名稱 → 目錄（精簡格式）的日文類別名稱。
///
/// 國際版的寫法是 2026-12-24 對照公開專案保存的 maimaidx-eng.com 成績清單頁確認的
/// （頁面檔 2026-02-24 提交；全形 `＆`、`VOCALOID` 後面有 `™`）。其他類別兩邊一樣。
/// 比對時會先正規化，這裡照頁面原樣寫就好。
const intlCategoryToJp = {
  'POPS＆ANIME': 'POPS＆アニメ',
  'niconico＆VOCALOID™': 'niconico＆ボーカロイド',
  'GAME＆VARIETY': 'ゲーム＆バラエティ',
};

final _ignoredInCategory = RegExp(r'[\s™®©]');

/// 比對類別用：全形英數符號換成半形（`＆` → `&`），去掉空白和 `™`／`®`／`©`。
/// 只用來比對，不要拿來顯示或存檔。
String normalizeCategory(String category) => String.fromCharCodes([
  for (final c in category.runes) c >= 0xFF01 && c <= 0xFF5E ? c - 0xFEE0 : c,
]).replaceAll(_ignoredInCategory, '');

final Map<String, String> _intlToJpNormalized = {
  for (final MapEntry(:key, :value) in intlCategoryToJp.entries)
    normalizeCategory(key): normalizeCategory(value),
};

/// 正規化，國際版的英文類別再換成日文，兩邊用同一個函式算出來的值比。
String _categoryKey(String category) {
  final n = normalizeCategory(category);
  return _intlToJpNormalized[n] ?? n;
}

class MatchableSong {
  const MatchableSong({
    required this.id,
    required this.title,
    required this.category,
    required this.imageName,
    required this.removed,
    required this.charts,
    this.levels = const {},
  });

  final String id;
  final String title;
  final String category;
  final String imageName;
  final bool removed;

  /// 這首歌有的（類型, 難度）
  final Set<(String, String)> charts;
  final Set<String> levels;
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
    String? rawLevel,
  }) {
    final all = (_byTitle[rawTitle] ?? const <MatchableSong>[])
        .where((s) => s.charts.contains((type, difficulty)))
        .toList();
    final active = all.where((s) => !s.removed).toList();
    final candidates = active.isEmpty ? all : active;
    final id = _pick(candidates, rawCategory, imageName);
    if (id != null || type != ChartTypeCode.utage || rawLevel == null) {
      return id;
    }
    final byLevel = candidates.where((s) => s.levels.contains(rawLevel));
    return byLevel.length == 1 ? byLevel.single.id : null;
  }

  String? _pick(
    List<MatchableSong> candidates,
    String? rawCategory,
    String? imageName,
  ) {
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) return candidates.single.id;
    if (rawCategory != null) {
      final key = _categoryKey(rawCategory);
      final byCategory = candidates
          .where((s) => _categoryKey(s.category) == key)
          .toList();
      if (byCategory.length == 1) return byCategory.single.id;
    }
    if (imageName != null) {
      final byImage = candidates.where((s) => s.imageName == imageName);
      if (byImage.length == 1) return byImage.single.id;
    }
    return null;
  }
}
