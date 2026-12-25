/// 使用中的背景（Frame），從 maimai DX NET 的收藏品頁讀出來。
///
/// 照實機抓的頁面寫的（2026-12-25，兩區相同）：頁面最上面的
/// `.collection_setting_block` 是使用中的那一個，下面才是全部的收藏品。
library;

import 'package:html/parser.dart' as html_parser;

const String netFramePath = '/maimai-mobile/collection/frame/';

/// 使用中那一個的圖片網址；找不到就丟 [FormatException]。
String parseFrameImage(String html) {
  final src = html_parser
      .parse(html)
      .querySelector('.collection_setting_block img[src*="/img/Frame/"]')
      ?.attributes['src'];
  if (src == null) throw const FormatException('找不到使用中的 Frame');
  return src;
}
