/// 使用中的名牌（nameplate）和背景（Frame），從 maimai DX NET 的收藏品頁讀出來。
///
/// 照國際版實機抓的頁面寫的（2026-12-25）：每一頁最上面的
/// `.collection_setting_block` 是使用中的那一個，下面才是全部的收藏品。
/// 日版推測相同，還沒有樣本。
library;

import 'package:html/parser.dart' as html_parser;

enum NetCollectionKind {
  nameplate('/maimai-mobile/collection/nameplate/', '/img/NamePlate/'),
  frame('/maimai-mobile/collection/frame/', '/img/Frame/');

  const NetCollectionKind(this.path, this.imagePath);

  /// 收藏品頁的路徑。
  final String path;

  /// 這種圖的網址裡一定有的一段。
  final String imagePath;
}

/// 使用中那一個的圖片網址；找不到就丟 [FormatException]。
String parseCollectionImage(String html, NetCollectionKind kind) {
  final src = html_parser
      .parse(html)
      .querySelector('.collection_setting_block img[src*="${kind.imagePath}"]')
      ?.attributes['src'];
  if (src == null) throw FormatException('找不到使用中的 ${kind.name}');
  return src;
}
