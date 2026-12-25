/// 從 maimai DX NET 的最近遊玩紀錄頁（`/maimai-mobile/record/`，官方只留最近
/// 50 筆，新的在前）讀出每一筆。
///
/// 照國際版實機抓的頁面寫的（2026-12-24，去個資的 fixture 是
/// `test/fixtures/playlog_intl.html`）。**日版還沒有真實頁面可以核對**，先假設
/// 結構一樣（成績清單頁兩區結構相同）；不一樣會丟錯，不會存進錯的資料。
///
/// ```html
/// <div class="p_10 t_l f_0 v_b">                                 ← 一筆
///   <div class="playlog_top_container p_r">
///     <img src=".../diff_master.png" class="playlog_diff v_b"/>  ← 難度
///     <div class="sub_title ...">
///       <span>TRACK 03</span>　<span>2001/09/09 10:46</span>     ← 日本時間，只到分
///     </div>
///   </div>
///   <div class="playlog_master_container">
///     <div class="basic_block ...">
///       <div class="w_80 f_r"><div class="... playlog_level_icon">14</div></div>
///       曲名
///     </div>
///     <img src=".../img/Music/<16 位十六進位>.png" class="music_img ..."/>
///     <img src=".../music_dx.png" class="playlog_music_kind_icon"/>  ← music_standard.png 是 STD
///     <img src=".../playlog/newrecord.png" class="playlog_achievement_newrecord"/>  ← 刷新達成率才有
///     <div class="playlog_achievement_txt t_r">98<span class="f_20">.1234%</span></div>
///     <div class="playlog_score_block ...">
///       <img src=".../playlog/newrecord.png" class="playlog_deluxscore_newrecord"/> ← 刷新 DX Score 才有，不讀
///       <div class="white ...">1,234 / 1,500</div>
///     </div>
///     <img src=".../playlog/fc.png"/>     ← fc／fcplus／ap／applus，沒有是 fc_dummy
///     <img src=".../playlog/sync.png"/>   ← sync／fs／fsplus／fsd／fsdplus，沒有是 sync_dummy
///     <img src=".../playlog/2nd.png" class="playlog_matching_icon"/>  ← 多人遊玩才有，不讀
///     <div><img src=".../course/icon_course.png">…</div>              ← 段位認定才有，不讀
///     <form action=".../record/playlogDetail/"><input name="idx" value="12,1000000000"/>
///   </div>
/// </div>
/// ```
///
/// - 沒有類別，同名歌 `Link` 要用封面區分。
/// - 沒有「清除失敗」的標記，達成率低於 80% 就是沒通關；跟其他遊玩一樣讀。
/// - `idx` 是「位置編號（0～49 輪流用）,遊玩時間的 unix 秒」。時間以它為準：
///   精確到秒，也不用猜時區。頁面上的時間換算後就是 UTC+9 的同一分鐘，拿來核對
///   （[_playedAt]），對不上就當成改版，丟錯。
///
/// 任何一筆缺必要欄位就整頁丟 [FormatException]（跟成績清單頁一樣），不會默默
/// 少一筆。必要欄位：時間、TRACK、曲名、難度、類型、等級、達成率、DX Score。
/// 選填：FC、SYNC、封面。宴（`diff_utage`）的類型固定是 `utage`，DX Score 選填
/// （真實頁面裡沒有宴，這部分是推測的）。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../songs/catalog.dart';

/// 最近遊玩紀錄頁上的一筆。[toString] 不含曲名、成績和時間。
class NetPlay {
  const NetPlay({
    required this.playedAt,
    required this.track,
    required this.title,
    required this.type,
    required this.difficulty,
    required this.level,
    required this.achievement,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    this.isNewBest = false,
    this.imageName,
    this.idx,
  });

  /// 遊玩時間（UTC，精確到秒）。
  final DateTime playedAt;

  /// TRACK 編號（1 起算）。
  final int track;

  /// 原始曲名。頁面排版的半形空白和換行去掉了，全形空白留著（有一首歌的曲名就是
  /// 一個全形空白）。
  final String title;

  /// `ChartTypeCode`（`dx`／`std`／`utage`）。
  final String type;

  /// `DifficultyCode`（`basic`…`remaster`），宴是 `utage`。
  final String difficulty;
  final String level;

  /// 達成率 ×10000。
  final int achievement;
  final int? dxScore;
  final int? dxScoreMax;

  /// 代碼跟成績清單頁一樣（`netFcCodes`）；沒有是 null。
  final String? fc;

  /// 代碼跟成績清單頁一樣（`netFsCodes`）；沒有是 null。
  final String? fs;

  /// 刷新了這個譜面的最佳達成率。
  final bool isNewBest;

  /// 官方封面檔名（`<16 位十六進位>.png`）。
  final String? imageName;

  /// 開明細頁用的 `idx`（`<編號>,<unix 秒>`）。
  final String? idx;

  @override
  String toString() => 'NetPlay($type $difficulty)';
}

/// 這一頁的 FC 圖示檔名 → 成績清單頁的代碼（資料庫存的）。
const Map<String, String> _fcCodes = {
  'fc': 'fc',
  'fcplus': 'fcp',
  'ap': 'ap',
  'applus': 'app',
};

/// 這一頁的 SYNC 圖示檔名 → 成績清單頁的代碼。`fs`、`fsdplus` 真實頁面裡沒出現
/// 過，照 `fsplus`、`fsd` 的命名推的。
const Map<String, String> _fsCodes = {
  'sync': 'sync',
  'fs': 'fs',
  'fsplus': 'fsp',
  'fsd': 'fdx',
  'fsdplus': 'fdxp',
};

/// 讀 [html] 裡的每一筆，照頁面順序（新的在前）。沒有任何遊玩紀錄的帳號回空的。
///
/// 結構跟預期的不同就丟 [FormatException]（訊息不含曲名和成績）。
List<NetPlay> parseNetPlaylog(String html) {
  final doc = html_parser.parse(html);
  final tops = doc.querySelectorAll('.playlog_top_container');
  // 從另外兩個地方數筆數：只有其中一種區塊改名時，不會默默少筆。
  final details = doc
      .querySelectorAll('form')
      .where((f) => (f.attributes['action'] ?? '').contains('playlogDetail'))
      .length;
  final covers = doc
      .querySelectorAll('img')
      .where((i) => (i.attributes['src'] ?? '').contains('/img/Music/'))
      .length;
  if (tops.isEmpty && details == 0 && covers == 0) {
    final isPlaylog = doc
        .querySelectorAll('img')
        .any((i) => (i.attributes['src'] ?? '').contains('/title_playlog.'));
    if (isPlaylog) return const [];
    throw const FormatException('不是最近遊玩紀錄頁');
  }
  if (details != tops.length) throw const FormatException('遊玩紀錄的筆數對不起來');

  final plays = <NetPlay>[];
  final seen = <Object>{};
  for (final top in tops) {
    final play = _play(top);
    // 跟資料庫的去重鍵一樣；同一頁撞到的話寫進去會少一筆。
    if (!seen.add((
      play.playedAt,
      play.track,
      play.title,
      play.type,
      play.difficulty,
    ))) {
      throw const FormatException('同一筆遊玩紀錄出現兩次');
    }
    plays.add(play);
  }
  return List.unmodifiable(plays);
}

NetPlay _play(Element top) {
  final block = top.parent;
  if (block == null ||
      block.querySelectorAll('.playlog_top_container').length != 1) {
    throw const FormatException('找不到遊玩紀錄的區塊');
  }

  final difficulty = _firstMatch(
    RegExp(r'/diff_([a-z]+)\.png'),
    top.querySelector('img.playlog_diff')?.attributes['src'],
  );
  final isUtage = difficulty == DifficultyCode.utage;
  if (difficulty == null ||
      !(isUtage || DifficultyCode.all.contains(difficulty))) {
    throw const FormatException('認不得的難度');
  }

  final header = _text(top.querySelector('.sub_title')) ?? '';
  final track = _firstMatch(RegExp(r'TRACK\s*(\d+)'), header);
  if (track == null) throw const FormatException('找不到 TRACK');

  final levelIcon = block.querySelector('.playlog_level_icon');
  final level = _text(levelIcon);
  if (level == null) throw const FormatException('找不到等級');

  final String type;
  if (isUtage) {
    type = ChartTypeCode.utage;
  } else {
    final src =
        block.querySelector('img.playlog_music_kind_icon')?.attributes['src'] ??
        '';
    type = src.contains('music_dx.')
        ? ChartTypeCode.dx
        : src.contains('music_standard.')
        ? ChartTypeCode.std
        : throw const FormatException('找不到譜面類型');
  }

  final achievement = _achievement(
    block.querySelector('.playlog_achievement_txt'),
  );
  if (achievement == null) throw const FormatException('讀不懂達成率');
  final dx = _dxScore(block.querySelector('.playlog_score_block'));
  if (dx == null && !isUtage) throw const FormatException('讀不懂 DX Score');

  final icons = [
    for (final img in block.querySelectorAll('img'))
      ?_firstMatch(RegExp(r'/playlog/([a-z]+)\.png'), img.attributes['src']),
  ];
  return NetPlay(
    playedAt: _playedAt(block, header),
    track: int.parse(track),
    title: _title(levelIcon!),
    type: type,
    difficulty: difficulty,
    level: level,
    achievement: achievement,
    dxScore: dx?.$1,
    dxScoreMax: dx?.$2,
    fc: icons.map((i) => _fcCodes[i]).nonNulls.firstOrNull,
    fs: icons.map((i) => _fsCodes[i]).nonNulls.firstOrNull,
    isNewBest: block.querySelector('.playlog_achievement_newrecord') != null,
    imageName: _firstMatch(
      RegExp(r'/img/Music/([0-9A-Za-z]+\.png)'),
      block.querySelector('img.music_img')?.attributes['src'],
    ),
    idx: block.querySelector('input[name="idx"]')?.attributes['value'],
  );
}

/// 曲名是等級所在的 `.basic_block` 裡直接的文字（等級在子元素裡，不算）。
String _title(Element levelIcon) {
  Element? box = levelIcon.parent;
  while (box != null && !box.classes.contains('basic_block')) {
    box = box.parent;
  }
  final raw = box?.nodes.whereType<Text>().map((t) => t.text).join() ?? '';
  // 不能用 trim()：它連全形空白也會去掉。
  final title = raw.replaceAll(RegExp(r'^[ \t\r\n]+|[ \t\r\n]+$'), '');
  if (title.isEmpty) throw const FormatException('曲名是空的');
  return title;
}

final _idxPattern = RegExp(r'^\d+,(\d{9,11})$');
final _shownTimePattern = RegExp(
  r'(\d{4})/(\d{1,2})/(\d{1,2})\s+(\d{1,2}):(\d{2})',
);

/// 頁面上的時間是日本時間（UTC+9，沒有夏令時間）；國際版也是。
const Duration _shownOffset = Duration(hours: 9);

/// `idx` 的 unix 秒。跟頁面上的時間差超過一分鐘丟 [FormatException]：表示
/// `idx` 或顯示時區的意思變了，寧可不存，也不要存進錯的時間。
DateTime _playedAt(Element block, String header) {
  final idx = block.querySelector('input[name="idx"]')?.attributes['value'];
  final seconds = _firstMatch(_idxPattern, idx);
  if (seconds == null) throw const FormatException('找不到遊玩時間');
  final playedAt = DateTime.fromMillisecondsSinceEpoch(
    int.parse(seconds) * 1000,
    isUtc: true,
  );

  final m = _shownTimePattern.firstMatch(header);
  if (m == null) throw const FormatException('讀不懂頁面上的時間');
  final [year, month, day, hour, minute] = [
    for (var i = 1; i <= 5; i++) int.parse(m.group(i)!),
  ];
  final shown = DateTime.utc(
    year,
    month,
    day,
    hour,
    minute,
  ).subtract(_shownOffset);
  // 頁面上的時間捨去了秒數，所以正常差 0～59 秒。
  final diff = playedAt.difference(shown);
  if (diff.isNegative || diff >= const Duration(minutes: 1)) {
    throw const FormatException('遊玩時間對不起來');
  }
  return playedAt;
}

/// `98<span>.1234%</span>` → 981234（不經過浮點數）。
int? _achievement(Element? e) {
  final text = e?.text.replaceAll(RegExp(r'\s+'), '') ?? '';
  final m = RegExp(r'^(\d{1,3})\.(\d{1,4})%$').firstMatch(text);
  return m == null
      ? null
      : int.parse(m.group(1)!) * 10000 +
            int.parse(m.group(2)!.padRight(4, '0'));
}

/// `1,234 / 1,500` → (1234, 1500)。
(int, int)? _dxScore(Element? e) {
  final m = RegExp(r'^([\d,]+)\s*/\s*([\d,]+)$').firstMatch(_text(e) ?? '');
  if (m == null) return null;
  final score = int.tryParse(m.group(1)!.replaceAll(',', ''));
  final max = int.tryParse(m.group(2)!.replaceAll(',', ''));
  return score == null || max == null ? null : (score, max);
}

/// 元素的文字（空白合併、去頭尾），空的回 null。曲名不要用這個。
String? _text(Element? e) {
  final t = e?.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t == null || t.isEmpty ? null : t;
}

String? _firstMatch(RegExp pattern, String? input) =>
    input == null ? null : pattern.firstMatch(input)?.group(1);
