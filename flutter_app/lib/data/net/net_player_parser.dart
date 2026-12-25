/// 從 maimai DX NET 的會員首頁（`/maimai-mobile/home/`）讀出玩家資料。
///
/// 照日版實機抓的首頁寫的（2026-12-23，去個資的 fixture 是
/// `test/fixtures/player_jp.html`）。兩區共用一套：
/// - 必要：玩家名稱 `.name_block`、Rating `.rating_block`，讀不到就丟
///   [FormatException]。
/// - 能讀就讀、讀不到是 null（不會失敗）：稱號 `.trophy_block` 裡的
///   `.trophy_inner_block`（稀有度取 `trophy_<稀有度>` class）、星數（`icon_star`
///   圖片後面的 `×N`）、頭像 `img/Icon/`、段位 `img/course/`、階級 `img/class/`
///   的圖片網址、Rating 框 `img/rating_base_`。
///
/// 國際版的 fixture 拿到後，結構真的不同再把差異隔離到各區自己的小函式。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

/// 玩家資料。[toString] 不含玩家名稱、稱號（個資）。
class NetPlayer {
  const NetPlayer({
    required this.name,
    required this.rating,
    this.title,
    this.titleRarity,
    this.stars,
    this.iconUrl,
    this.courseRankImageUrl,
    this.classRankImageUrl,
    this.ratingBaseImageUrl,
  });

  final String name;
  final int rating;

  /// 稱號文字。
  final String? title;

  /// 稱號的稀有度（`trophy_Normal` 的 `Normal`，也可能是 Bronze、Silver、
  /// Gold、Rainbow 之類）。
  final String? titleRarity;

  /// 首頁顯示的星數（`×N`）。
  final int? stars;

  /// 頭像圖片網址。
  final String? iconUrl;

  /// 段位認定的圖片網址（檔名對應哪個段位還沒整理）。
  final String? courseRankImageUrl;

  /// 階級（クラス）的圖片網址（檔名對應哪個階級還沒整理）。
  final String? classRankImageUrl;

  /// Rating 框的圖片網址（顏色照 Rating 分段，數字另外疊上去）。
  final String? ratingBaseImageUrl;

  @override
  String toString() => 'NetPlayer(rating $rating)';
}

/// 讀不出玩家名稱或 Rating 時丟 [FormatException]（訊息不含頁面內容）。
NetPlayer parseNetPlayer(String html) {
  final doc = html_parser.parse(html);
  final nameEl = doc.querySelector('.name_block');
  final name = _text(nameEl);
  if (name == null) throw const FormatException('找不到玩家名稱');

  final ratingText = _text(doc.querySelector('.rating_block'))
      ?.replaceAll(',', '');
  final rating = ratingText != null && RegExp(r'^\d+$').hasMatch(ratingText)
      ? int.parse(ratingText)
      : null;
  if (rating == null) throw const FormatException('找不到 Rating');

  // 其他欄位限定在玩家資料那一塊裡找，避免抓到頁面其他地方的圖片。
  final Element block =
      _closest(nameEl!, 'see_through_block') ?? doc.documentElement!;

  final trophy = block.querySelector('.trophy_block');
  return NetPlayer(
    name: name,
    rating: rating,
    title: _text(trophy?.querySelector('.trophy_inner_block')),
    titleRarity: _titleRarity(trophy),
    stars: _stars(block),
    iconUrl: _imgSrc(block, '/img/Icon/'),
    courseRankImageUrl: _imgSrc(block, '/img/course/'),
    classRankImageUrl: _imgSrc(block, '/img/class/'),
    ratingBaseImageUrl: _imgSrc(block, '/img/rating_base_'),
  );
}

/// 元素的文字（空白合併、去頭尾），空的回 null。
String? _text(Element? e) {
  final t = e?.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t == null || t.isEmpty ? null : t;
}

/// 往上找第一個有 [className] 的祖先。
Element? _closest(Element e, String className) {
  for (Element? p = e.parent; p != null; p = p.parent) {
    if (p.classes.contains(className)) return p;
  }
  return null;
}

String? _titleRarity(Element? trophy) {
  if (trophy == null) return null;
  for (final c in trophy.classes) {
    if (c.startsWith('trophy_') && c != 'trophy_block') {
      final r = c.substring('trophy_'.length);
      if (r.isNotEmpty) return r;
    }
  }
  return null;
}

/// `icon_star` 圖片所在元素的文字裡的 `×N`。
int? _stars(Element block) {
  final star = block.querySelector('img[src*="icon_star"]');
  final m = RegExp(r'[×xX]\s*(\d+)').firstMatch(star?.parent?.text ?? '');
  return m == null ? null : int.parse(m.group(1)!);
}

/// 第一個 src 含 [part] 的圖片網址。
String? _imgSrc(Element block, String part) {
  final src = block.querySelector('img[src*="$part"]')?.attributes['src'];
  return src == null || src.isEmpty ? null : src;
}
