/// 從 maimai DX NET 的單曲頁（`record/musicDetail/?idx=…`）讀出一首歌的一種譜面，
/// 每個難度的遊玩次數和最後遊玩時間（T24c）。
///
/// 照國際版實機抓的頁面寫的（2026-12-24，去個資的 fixture 是
/// `test/fixtures/music_detail_intl*.html`）。**日版沒看過**，所以不看標籤文字，
/// 用值的格式認。頁面結構：
///
/// ```html
/// <div class="basic_block ...">
///   <img src=".../img/Music/<封面>.png">
///   <div class="... blue"><img src=".../music_dx.png"> POPS＆ANIME</div>
///   <div class="m_5 f_15 break">曲名</div>
///   <div class="m_5 f_12 break">藝術家</div>
///   <table class="music_detail_table">…每個難度一列…</table>   ← 不讀
/// </div>
/// <!-- 有玩過的難度才有下面這塊 -->
/// <div id="master" class="music_master_score_back ...">
///   <div class="black_block ..."><table>
///     <tr><td>Last played date：</td><td>2026/01/02 03:04</td></tr>
///     <tr><td>PLAY COUNT：</td><td>12</td></tr>
///   </table></div>
///   …達成率、DX Score（不讀，跟成績清單一樣）…
/// </div>
/// ```
///
/// 讀不到就丟 [FormatException]，訊息不含曲名和成績。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../songs/catalog.dart';

/// 單曲頁上一個難度的遊玩次數。
class NetChartPlayStats {
  const NetChartPlayStats({
    required this.playCount,
    required this.lastPlayedAt,
  });

  /// 有成績也可能是 0（官方沒計到），照官方的。
  final int playCount;

  /// 最後遊玩時間（UTC），只到分。
  final DateTime lastPlayedAt;

  @override
  String toString() => 'NetChartPlayStats()';
}

/// 一頁單曲頁。[toString] 不含內容。
class NetMusicDetail {
  const NetMusicDetail({
    required this.title,
    required this.type,
    required this.charts,
    this.category,
    this.level,
    this.imageName,
  });

  /// 原始曲名，**不 trim**（有一首歌的曲名就是一個全形空白）。
  final String title;

  /// 譜面類型代碼（[ChartTypeCode]：`dx`／`std`）。
  final String type;

  /// 頁面上的類別；讀不到是 null。
  final String? category;
  final String? level;

  /// 官方封面檔名；讀不到是 null。
  final String? imageName;

  /// 難度代碼（[DifficultyCode]）→ 遊玩次數。頁面上沒有的難度就是沒玩過。
  final Map<String, NetChartPlayStats> charts;

  @override
  String toString() => 'NetMusicDetail($type, ${charts.length} charts)';
}

/// 讀 [html]（單曲頁）。必要的是曲名、譜面類型，以及列出來的每個難度的次數和時間。
NetMusicDetail parseNetMusicDetail(String html) {
  final doc = html_parser.parse(html);
  final block = doc
      .querySelector('.music_detail_table')
      ?._closest((e) => e.classes.contains('basic_block'));
  if (block == null) throw const FormatException('找不到歌曲資料的區塊');

  final title = block.querySelector('.f_15.break')?.text ?? '';
  if (title.isEmpty) throw const FormatException('找不到曲名');

  String? type;
  String? category;
  String? imageName;
  for (final img in block.querySelectorAll('img')) {
    final src = img.attributes['src'] ?? '';
    final found =
        src.contains('/music_utage.') &&
            (img.parent?.classes.contains('music_kind_icon_utage') ?? false)
        ? ChartTypeCode.utage
        : src.contains('/music_dx.')
        ? ChartTypeCode.dx
        : src.contains('/music_standard.')
        ? ChartTypeCode.std
        : null;
    if (found != null) {
      if (type != null && type != found) {
        throw const FormatException('譜面類型不只一種');
      }
      type = found;
      if (found == ChartTypeCode.utage) {
        final text = img.parent?.parent?.nodes
            .whereType<Text>()
            .map((n) => n.text)
            .join()
            .trim();
        category = text == '' ? null : text;
      } else {
        category ??= _text(img.parent);
      }
    }
    imageName ??= RegExp(r'/img/Music/([0-9A-Za-z]+\.png)')
        .firstMatch(src)
        ?.group(1);
  }
  if (type == null) throw const FormatException('找不到譜面類型');

  final charts = <String, NetChartPlayStats>{};
  for (final e in doc.querySelectorAll('[class*="_score_back"]')) {
    final difficulty = _scoreBackPattern.firstMatch(e.className)?.group(1);
    if (difficulty == null ||
        (type == ChartTypeCode.utage
            ? difficulty != DifficultyCode.utage
            : !DifficultyCode.all.contains(difficulty))) {
      throw const FormatException('認不得的難度');
    }
    if (charts.containsKey(difficulty)) {
      throw const FormatException('同一個難度出現兩次');
    }
    charts[difficulty] = _chartStats(e);
  }
  return NetMusicDetail(
    title: title,
    type: type,
    category: category,
    level: _text(doc.querySelector('.music_utage_score_back .music_lv_back')),
    imageName: imageName,
    charts: Map.unmodifiable(charts),
  );
}

final _scoreBackPattern = RegExp(r'(?:^|\s)music_([a-z]+)_score_back(?:\s|$)');
final _datePattern = RegExp(r'^(\d{4})/(\d{1,2})/(\d{1,2}) (\d{1,2}):(\d{2})$');

/// 日版的次數後面可能有「回」。
final _countPattern = RegExp(r'^([\d,]+)\s*回?$');

/// 表格裡剛好一格是時間、一格是次數，其他是標籤。
NetChartPlayStats _chartStats(Element section) {
  final cells = [
    for (final td in section.querySelectorAll('.black_block td')) ?_text(td),
  ];
  final dates = cells.map(_datePattern.firstMatch).nonNulls.toList();
  final counts = cells.map(_countPattern.firstMatch).nonNulls.toList();
  if (dates.length != 1) throw const FormatException('讀不懂最後遊玩時間');
  if (counts.length != 1) throw const FormatException('讀不懂遊玩次數');
  final count = int.tryParse(counts.single.group(1)!.replaceAll(',', ''));
  if (count == null) throw const FormatException('讀不懂遊玩次數');
  return NetChartPlayStats(
    playCount: count,
    lastPlayedAt: _fromJapanTime(dates.single),
  );
}

/// 頁面上的時間是日本時間（UTC+9，沒有夏令時間）；國際版也是。
DateTime _fromJapanTime(RegExpMatch m) {
  final [year, month, day, hour, minute] = [
    for (var i = 1; i <= 5; i++) int.parse(m.group(i)!),
  ];
  final t = DateTime.utc(year, month, day, hour, minute);
  // DateTime 會把 13 月、25 時進位，不會報錯。
  if (t.month != month ||
      t.day != day ||
      t.hour != hour ||
      t.minute != minute) {
    throw const FormatException('讀不懂最後遊玩時間');
  }
  return t.subtract(const Duration(hours: 9));
}

/// 元素的文字（空白合併、去頭尾），空的回 null。曲名不要用這個。
String? _text(Element? e) {
  final t = e?.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t == null || t.isEmpty ? null : t;
}

extension on Element {
  Element? _closest(bool Function(Element) test) {
    for (Element? e = this; e != null; e = e.parent) {
      if (test(e)) return e;
    }
    return null;
  }
}
