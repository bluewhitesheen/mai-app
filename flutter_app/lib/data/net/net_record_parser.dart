/// 從 maimai DX NET 的成績清單頁（`record/musicGenre/search/?genre=99&diff=N`，
/// 依難度列出全部曲）讀出每個譜面的最佳成績。
///
/// 照日版實機抓的頁面寫的（2026-12-23，去個資的 fixture 是
/// `test/fixtures/record_jp_<difficulty>.html`）。頁面結構：
///
/// ```html
/// <div class="screw_block m_15 f_15 p_s">POPS＆アニメ</div>   ← 類別標題
/// <div class="w_450 m_15 p_r f_0">                            ← 一個譜面
///   <div class="music_master_score_back pointer p_3">         ← 難度
///     <form action=".../record/musicDetail/">
///       <img src=".../diff_master.png">
///       <div class="music_lv_block ...">13+</div>
///       <div class="music_name_block ...">曲名</div>
///       <!-- 有玩過才有下面這些 -->
///       <div class="music_score_block w_112 ...">100.5000%</div>
///       <div class="music_score_block w_190 ..."><img src=".../deluxscore.png">1,234 / 1,500</div>
///       <img src=".../music_icon_<FS>.png">     ← sync／fs／fsp／fdx／fdxp，沒有是 back
///       <img src=".../music_icon_<FC>.png">     ← fc／fcp／ap／app，沒有是 back
///       <img src=".../music_icon_<評價>.png">
///       <input type="hidden" name="idx" value="…">   ← 開單曲頁用
///     </form>
///   </div>
///   <img src=".../music_dx.png" class="music_kind_icon">     ← music_standard.png 是 STD
/// </div>
/// ```
///
/// - 一個 `(曲名, 類型)` 在一頁只出現一次；例外是同名歌 `Link`（兩首都是 STD，
///   分在 maimai 和 niconico＆ボーカロイド 兩個類別），要靠類別區分。
/// - 頁首的統計表（`music_scorelist_table`）每格是 `N/總數`，總數就是這頁列出的
///   譜面數，讀得到就放進 [NetRecordPageParse.listedTotal]。
///
/// 必要欄位（讀不到丟 [FormatException]）：曲名、等級、譜面類型、難度（要跟
/// 要求的一致）；有成績區塊時，達成率和 DX Score 都要讀得懂。選填的類別讀不到
/// 就是 null。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../songs/catalog.dart';

/// 成績清單頁上的一個譜面。[toString] 不含成績數字。
class NetRecord {
  const NetRecord({
    required this.title,
    required this.difficulty,
    required this.type,
    required this.level,
    this.category,
    this.achievement,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    this.idx,
  });

  /// 原始曲名，**不 trim**（有一首歌的曲名就是一個全形空白）。
  final String title;

  /// 難度代碼（[DifficultyCode]：`basic`…`remaster`）。
  final String difficulty;

  /// 譜面類型代碼（[ChartTypeCode]：`dx`／`std`）。
  final String type;

  /// 頁面上的等級文字（例如 `13+`）。
  final String level;

  /// 頁面上的類別（這個譜面上面最近的類別標題）。
  final String? category;

  /// 達成率 ×10000（100.5113% → 1005113）；沒玩過是 null。
  final int? achievement;

  /// DX Score；沒玩過是 null。
  final int? dxScore;
  final int? dxScoreMax;

  /// [netFcCodes] 其中之一；沒有是 null。
  final String? fc;

  /// [netFsCodes] 其中之一；沒有是 null。
  final String? fs;

  /// 開這首單曲頁要帶的值（`record/musicDetail/?idx=`），頁面上沒有是 null。
  ///
  /// **當機密處理**：只放在記憶體，不進資料庫、log、[toString]、例外。官方每次給清單
  /// 都會換，所以抓到清單後要馬上用，不能留到下次。
  final String? idx;

  /// 有成績（玩過）。
  bool get played => achievement != null;

  @override
  String toString() => 'NetRecord($type $difficulty)';
}

/// FC 類圖示的代碼（`music_icon_<code>.png`），由低到高。
const List<String> netFcCodes = ['fc', 'fcp', 'ap', 'app'];

/// FS 類圖示的代碼，由低到高：SYNC PLAY、FS、FS+、FDX、FDX+。
const List<String> netFsCodes = ['sync', 'fs', 'fsp', 'fdx', 'fdxp'];

/// 一頁的解析結果。
class NetRecordPageParse {
  const NetRecordPageParse({required this.records, this.listedTotal});

  final List<NetRecord> records;

  /// 頁首統計表的總數（`N/總數`）；讀不到是 null。
  final int? listedTotal;
}

/// 讀 [html]（[difficulty] 難度的成績清單頁）裡的每個譜面。
///
/// 頁面上一個譜面都沒有、或任何一個譜面缺必要欄位，丟 [FormatException]
/// （訊息不含成績）。
NetRecordPageParse parseNetRecordPage(
  String html, {
  required String difficulty,
}) {
  if (difficulty != DifficultyCode.utage &&
      !DifficultyCode.all.contains(difficulty)) {
    throw ArgumentError.value(difficulty, 'difficulty');
  }
  final doc = html_parser.parse(html);
  final records = <NetRecord>[];
  String? category;
  for (final e in doc.querySelectorAll('.screw_block, .music_name_block')) {
    if (e.classes.contains('screw_block')) {
      category = _text(e);
      continue;
    }
    records.add(_record(e, difficulty: difficulty, category: category));
  }
  if (records.isEmpty) throw const FormatException('找不到任何譜面');
  return NetRecordPageParse(records: records, listedTotal: _listedTotal(doc));
}

NetRecord _record(
  Element name, {
  required String difficulty,
  required String? category,
}) {
  final title = name.text;
  if (title.isEmpty) throw const FormatException('曲名是空的');

  final scoreBack = _ancestorWhere(
    name,
    (p) => p.classes.any((c) => c.endsWith('_score_back')),
  );
  if (scoreBack == null) throw const FormatException('找不到譜面區塊');
  if (!scoreBack.classes.contains('music_${difficulty}_score_back')) {
    throw const FormatException('譜面的難度跟要求的不一致');
  }
  final block = scoreBack.parent;
  if (block == null) throw const FormatException('找不到譜面區塊');

  final level = _text(scoreBack.querySelector('.music_lv_block'));
  if (level == null) throw const FormatException('找不到等級');

  final String type;
  if (difficulty == DifficultyCode.utage) {
    const icon = '.music_kind_icon_utage img[src*="music_utage.png"]';
    if (scoreBack.querySelector(icon) == null) {
      throw const FormatException('找不到宴的圖示');
    }
    type = ChartTypeCode.utage;
  } else {
    final kindSrc =
        block.querySelector('img.music_kind_icon')?.attributes['src'] ?? '';
    type = kindSrc.contains('music_dx.')
        ? ChartTypeCode.dx
        : kindSrc.contains('music_standard.')
        ? ChartTypeCode.std
        : throw const FormatException('找不到譜面類型');
  }

  final scores = scoreBack.querySelectorAll('.music_score_block');
  int? achievement;
  (int, int)? dx;
  if (scores.isNotEmpty) {
    achievement = _achievement(scores);
    dx = _dxScore(scores);
    if (achievement == null) throw const FormatException('讀不懂達成率');
    if (dx == null) throw const FormatException('讀不懂 DX Score');
  }

  final icons = [
    for (final img in scoreBack.querySelectorAll('img'))
      ?RegExp(r'/music_icon_([a-z]+)\.png')
          .firstMatch(img.attributes['src'] ?? '')
          ?.group(1),
  ];
  final idx = scoreBack.querySelector('input[name="idx"]')?.attributes['value'];
  return NetRecord(
    title: title,
    difficulty: difficulty,
    type: type,
    level: level,
    category: category,
    achievement: achievement,
    dxScore: dx?.$1,
    dxScoreMax: dx?.$2,
    fc: icons.where(netFcCodes.contains).firstOrNull,
    fs: icons.where(netFsCodes.contains).firstOrNull,
    idx: idx == null || idx.isEmpty ? null : idx,
  );
}

Element? _ancestorWhere(Element e, bool Function(Element) test) {
  for (Element? p = e.parent; p != null; p = p.parent) {
    if (test(p)) return p;
  }
  return null;
}

/// 元素的文字（空白合併、去頭尾），空的回 null。曲名不要用這個。
String? _text(Element? e) {
  final t = e?.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t == null || t.isEmpty ? null : t;
}

final _achievementPattern = RegExp(r'^(\d{1,3})\.(\d{1,4})%$');
final _dxScorePattern = RegExp(r'^([\d,]+)\s*/\s*([\d,]+)$');

/// `100.5113%` → 1005113（不經過浮點數）。
int? _achievement(List<Element> scores) {
  for (final e in scores) {
    final m = _achievementPattern.firstMatch(_text(e) ?? '');
    if (m != null) {
      return int.parse(m.group(1)!) * 10000 +
          int.parse(m.group(2)!.padRight(4, '0'));
    }
  }
  return null;
}

/// `1,234 / 1,500` → (1234, 1500)。
(int, int)? _dxScore(List<Element> scores) {
  for (final e in scores) {
    final m = _dxScorePattern.firstMatch(_text(e) ?? '');
    if (m != null) {
      return (
        int.parse(m.group(1)!.replaceAll(',', '')),
        int.parse(m.group(2)!.replaceAll(',', '')),
      );
    }
  }
  return null;
}

/// 頁首統計表第一格 `N/總數` 的總數。
int? _listedTotal(Document doc) {
  final cell = doc.querySelector('.music_scorelist_table td div');
  final m = RegExp(r'^\d+/(\d+)$').firstMatch(_text(cell) ?? '');
  return m == null ? null : int.parse(m.group(1)!);
}
