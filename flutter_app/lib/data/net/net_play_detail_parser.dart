/// 從單次遊玩的明細頁（`record/playlogDetail/`）讀出判定數（T39）。
///
/// 照國際版實機抓的 12 頁寫的（去個資的 fixture 是
/// `test/fixtures/playlog_detail_intl.html`）。日版還沒有真實頁面可以核對。
///
/// ```html
/// <div class="sub_title ..."><span>TRACK 04</span>　<span>2001/09/09 10:46</span></div>
/// <div class="playlog_achievement_txt t_r">97<span class="f_20">.4095%</span></div>
/// <div class="playlog_fl_block ...">
///   <div><img src=".../playlog/fast.png"/><div class="p_t_5">84</div></div>
///   <div><img src=".../playlog/late.png"/><div class="p_t_5">102</div></div>
/// </div>
/// <table class="playlog_notes_detail ...">
///   <tr><th></th><td><img src=".../playlog/criticalperfect.png"/></td>…</tr>
///   <tr><th><img src=".../playlog/tap.png"/></th><td>156</td>…</tr>   ← 沒有這種音符是空白
/// </table>
/// <div class="playlog_score_block"><img src=".../playlog/maxcombo.png"/><div>371/532</div></div>
/// <div class="playlog_score_block"><img src=".../playlog/maxsync.png"/><div>544/1064</div></div>
///                                                       ← 一個人玩是「―」
/// ```
///
/// 頁面上還有同場玩家的名稱，不讀。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../domain/play_detail.dart';
import 'net_playlog_parser.dart';

const _columns = ['criticalperfect', 'perfect', 'great', 'good', 'miss'];
const _rows = ['tap', 'hold', 'slide', 'touch', 'break'];

/// 讀 [html]，並核對是不是 [play] 那一筆（TRACK、時間、達成率）。`idx` 的位置編號會
/// 輪流重用，抓清單之後又玩了新的歌，同一個 `idx` 理論上可能換成別筆。
///
/// 結構跟預期的不同、或不是同一筆就丟 [FormatException]（訊息不含曲名和成績）。
PlayDetail parseNetPlayDetail(String html, {required NetPlay play}) {
  final doc = html_parser.parse(html);
  final table = doc.querySelector('table.playlog_notes_detail');
  if (table == null) throw const FormatException('不是遊玩明細頁');
  _checkSamePlay(doc, play);

  final rows = table.querySelectorAll('tr');
  if (rows.length != _rows.length + 1 ||
      !_same(rows.first.querySelectorAll('td').map(_icon), _columns) ||
      !_same(rows.skip(1).map((r) => _icon(r.querySelector('th'))), _rows)) {
    throw const FormatException('判定表的欄位不一樣');
  }
  final notes = [for (final row in rows.skip(1)) _judgements(row)];
  if (notes.every((n) => n == null)) throw const FormatException('判定表是空的');

  final combo = _fraction(doc, 'maxcombo');
  final sync = _fraction(doc, 'maxsync');
  return PlayDetail(
    tap: notes[0],
    hold: notes[1],
    slide: notes[2],
    touch: notes[3],
    breaks: notes[4],
    fast: _fastLate(doc, 'fast'),
    late: _fastLate(doc, 'late'),
    maxCombo: combo?.$1,
    maxComboTotal: combo?.$2,
    maxSync: sync?.$1,
    maxSyncTotal: sync?.$2,
  );
}

void _checkSamePlay(Document doc, NetPlay play) {
  final header = _text(doc.querySelector('.playlog_top_container .sub_title'));
  // 空白去掉後編號和年份連在一起：`TRACK042001/09/0910:46`。
  final track = RegExp(r'^TRACK(\d+)\d{4}/').firstMatch(header)?.group(1);
  // 日本時間，只到分；空白已經去掉。
  final shown = play.playedAt.toUtc().add(const Duration(hours: 9));
  String two(int n) => '$n'.padLeft(2, '0');
  final time =
      '${shown.year}/${two(shown.month)}/${two(shown.day)}'
      '${two(shown.hour)}:${two(shown.minute)}';
  final percent = '${play.achievement}'.padLeft(5, '0');
  final split = percent.length - 4;
  final achievement =
      '${percent.substring(0, split)}.${percent.substring(split)}%';
  if (track == null ||
      int.parse(track) != play.track ||
      !header.endsWith(time) ||
      _text(doc.querySelector('.playlog_achievement_txt')) != achievement) {
    throw const FormatException('明細頁不是同一筆遊玩');
  }
}

NoteJudgements? _judgements(Element row) {
  final cells = row.querySelectorAll('td').map(_text).toList();
  if (cells.length != _columns.length) {
    throw const FormatException('判定表的欄位不一樣');
  }
  if (cells.every((c) => c.isEmpty)) return null;
  final n = [for (final c in cells) int.tryParse(c.replaceAll(',', ''))];
  if (n.contains(null)) throw const FormatException('讀不懂判定數');
  return NoteJudgements(
    criticalPerfect: n[0]!,
    perfect: n[1]!,
    great: n[2]!,
    good: n[3]!,
    miss: n[4]!,
  );
}

/// `371/532`；一個人玩的 MAX SYNC 是「―」，回 null。
(int, int)? _fraction(Document doc, String icon) {
  for (final block in doc.querySelectorAll('.playlog_score_block')) {
    if (_icon(block) != icon) continue;
    final m = RegExp(r'^([\d,]+)/([\d,]+)$').firstMatch(_text(block));
    if (m == null) return null;
    int number(int group) => int.parse(m.group(group)!.replaceAll(',', ''));
    return (number(1), number(2));
  }
  return null;
}

int? _fastLate(Document doc, String icon) {
  for (final block in doc.querySelectorAll('.playlog_fl_block > div')) {
    if (_icon(block) == icon) {
      return int.tryParse(_text(block).replaceAll(',', ''));
    }
  }
  return null;
}

bool _same(Iterable<String?> a, List<String> b) => a.join(',') == b.join(',');

/// 第一張圖示的檔名，例如 `.../playlog/tap.png?ver=1.65` → `tap`。
String? _icon(Element? e) =>
    RegExp(r'/playlog/([a-z]+)\.png')
        .firstMatch(e?.querySelector('img')?.attributes['src'] ?? '')
        ?.group(1);

/// 去掉所有空白（含全形）的文字。
String _text(Element? e) => e?.text.replaceAll(RegExp(r'\s+'), '') ?? '';
