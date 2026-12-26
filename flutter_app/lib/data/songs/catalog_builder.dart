/// 把 mai-bot 的 `data.json`（zetaraku 格式）轉成我們自己的精簡格式。
///
/// 發佈端（`tool/build_catalog.dart`）和 app 的線上更新（`catalog_update.dart`）
/// 共用。純 Dart，不碰檔案。
/// 格式定義見 `flutter_app/README.md`「歌曲資料格式」；app 端的解析在
/// `lib/data/songs/catalog.dart`。
///
/// data.json 的格式（`notes/T15_data_sources.md` §1）沒有版本號，所以這裡
/// 每個用到的欄位都檢查型別，對不上就丟 [CatalogBuildException]，不要猜。
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'catalog.dart';

/// 轉檔規則的版本。同一份 data.json 會轉出不同結果時加一，已經線上更新過的手機
/// 才會重新下載、用新規則再轉一次。
const int catalogBuilderRevision = 1;

/// 轉檔失敗（輸入格式對不上、id 撞號…）
class CatalogBuildException extends FormatException {
  const CatalogBuildException(super.message);
}

/// data.json 的宴類別名稱
const utageCategoryName = '宴会場';

class CatalogBuild {
  const CatalogBuild({
    required this.json,
    required this.dataVersion,
    required this.songCount,
    required this.chartCount,
    required this.skippedUtageSongs,
    required this.missingNotesTitles,
    required this.currentVersionJp,
    required this.currentVersionIntl,
  });

  /// 要寫進 `assets/catalog.json` 的內容（UTF-8 文字，結尾有換行）
  final String json;
  final String dataVersion;
  final int songCount;
  final int chartCount;
  final int skippedUtageSongs;

  /// 有譜面缺物量的一般歌曲（宴本來就沒有）
  final Set<String> missingNotesTitles;

  /// 版本名稱
  final String? currentVersionJp;
  final String? currentVersionIntl;
}

/// 轉檔。[dataJson] 是 data.json `jsonDecode` 的結果。
///
/// 同樣的輸入一定得到一模一樣的輸出（不放轉檔時間）。[minVersionSongs] 見
/// [currentVersionOf]。
CatalogBuild buildCatalog(Object? dataJson, {int minVersionSongs = 1}) {
  final root = _map(dataJson, '最上層');
  final updateTime = _str(root['updateTime'], 'updateTime');
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(updateTime)) {
    throw CatalogBuildException(
      'data.json：updateTime 不是 YYYY-MM-DDT…：$updateTime',
    );
  }
  final updated = updateTime.substring(0, 10);
  final versions = <Map<String, Object?>>[];
  final versionIds = <String, int>{};
  for (final (i, v) in _list(root['versions'], 'versions').indexed) {
    final row = _map(v, 'versions[$i]');
    final name = _str(row['version'], 'versions[$i].version');
    if (versionIds.containsKey(name)) {
      throw CatalogBuildException('data.json：版本重複：$name');
    }
    versionIds[name] = i;
    versions.add({
      'name': name,
      'abbr': _optStr(row['abbr'], 'versions[$i].abbr'),
      'releaseDate': _optStr(row['releaseDate'], 'versions[$i].releaseDate'),
    });
  }
  int versionIndex(Object? v, String where) =>
      versionIds[v] ??
      (throw CatalogBuildException('data.json：$where 不是認得的版本：$v'));

  // ---- 讀歌曲
  final songs = <_Song>[];
  final missingNotesTitles = <String>{};
  var skippedUtage = 0;
  for (final (i, raw) in _list(root['songs'], 'songs').indexed) {
    final row = _map(raw, 'songs[$i]');
    final title = _str(row['title'], 'songs[$i].title');
    final where = 'songs[$i]($title)';
    final category = _str(row['category'], '$where 的類別');
    final sheets = [
      for (final (j, c) in _list(row['sheets'], '$where 的譜面').indexed)
        _map(c, '$where 的譜面[$j]'),
    ];
    final isUtage =
        category == utageCategoryName ||
        (sheets.isNotEmpty &&
            sheets.every((c) => c['type'] == ChartTypeCode.utage));
    if (isUtage && sheets.length != 1) {
      throw CatalogBuildException('$where 的宴譜面必須剛好一個');
    }

    final bpm = row['bpm'];
    if (bpm != null && bpm is! num) {
      throw CatalogBuildException('data.json：$where 的 BPM 不是數字');
    }
    final version = versionIndex(row['version'], '$where 的版本');

    final charts = <_Chart>[];
    for (final (j, ch) in sheets.indexed) {
      final cw = '$where 的譜面[$j]';
      final type = ch['type'];
      if ((type == ChartTypeCode.utage) != isUtage) {
        throw CatalogBuildException('$where 的譜面類型不一致');
      }
      if (!isUtage && type != ChartTypeCode.dx && type != ChartTypeCode.std) {
        throw CatalogBuildException('data.json：$cw 的類型不認得：$type');
      }
      final difficulty = ch['difficulty'];
      if (!isUtage && !DifficultyCode.all.contains(difficulty)) {
        throw CatalogBuildException('data.json：$cw 的難度不認得：$difficulty');
      }
      final regions = _map(ch['regions'], '$cw 的地區');
      bool available(String region) => _bool(regions[region], '$cw 的 $region');
      final jp = _RegionValues(
        level: _str(ch['level'], '$cw 的等級'),
        constant: isUtage ? null : _constant(ch['internalLevel'], cw),
        // 少數譜面沒有自己的版本，就是歌曲的版本
        version: ch['version'] == null
            ? version
            : versionIndex(ch['version'], '$cw 的版本'),
        available: available('jp'),
      );
      final overrides = ch['regionOverrides'] == null
          ? const <Object?, Object?>{}
          : _map(ch['regionOverrides'], '$cw 的地區覆寫');
      final ovr = overrides['intl'] == null
          ? const <Object?, Object?>{}
          : _map(overrides['intl'], '$cw 的國際版覆寫');
      final intl = _RegionValues(
        level: ovr.containsKey('level')
            ? _str(ovr['level'], '$cw 的國際版等級')
            : jp.level,
        // 只覆寫等級、沒給定數：國際版沒有真正的定數，不能沿用日版的
        constant: isUtage
            ? null
            : ovr.containsKey('internalLevel') || ovr.containsKey('level')
            ? _constant(ovr['internalLevel'], '$cw 的國際版')
            : jp.constant,
        version: ovr.containsKey('version')
            ? versionIndex(ovr['version'], '$cw 的國際版版本')
            : jp.version,
        available: available('intl'),
      );
      final notes = _notes(ch['noteCounts']);
      if (notes == null && !isUtage) missingNotesTitles.add(title);
      charts.add(
        _Chart(
          type: type as String,
          difficulty: isUtage ? DifficultyCode.utage : difficulty as String,
          jp: jp,
          intl: intl,
          notes: notes,
        ),
      );
    }

    if (isUtage && !RegExp(r'^\[[^\]]+\]').hasMatch(title)) {
      if (charts.single.jp.available || charts.single.intl.available) {
        throw CatalogBuildException('$where 仍在收錄，但缺少宴的曲名前綴');
      }
      skippedUtage++;
      continue;
    }
    final comment = _optStr(row['comment'], '$where 的備註');
    songs.add(
      _Song(
        title: title,
        artist: _str(row['artist'], '$where 的藝術家'),
        category: category,
        bpm: (bpm as num?)?.round(),
        version: version,
        releaseDate: _str(row['releaseDate'], '$where 的發行日'),
        imageName: _str(row['imageName'], '$where 的封面'),
        locked: _bool(row['isLocked'], '$where 的未解禁旗標'),
        comment: comment == null || comment.isEmpty ? null : comment,
        charts: charts,
      ),
    );
  }

  // ---- 歌曲 id
  final counts = <String, int>{};
  for (final s in songs.where((s) => s.isUtage)) {
    counts.update(s.title, (n) => n + 1, ifAbsent: () => 1);
  }
  final normalIds = assignSongIds([
    for (final s in songs.where((s) => !s.isUtage))
      (
        title: s.title,
        category: s.category,
        version: s.version,
        releaseDate: s.releaseDate,
      ),
  ]);

  var normalIndex = 0;
  final ids = [
    for (final s in songs)
      if (!s.isUtage)
        normalIds[normalIndex++]
      else if (counts[s.title] == 1)
        s.title
      else
        '${s.title}（${s.charts.single.jp.level}）',
  ];
  if (ids.toSet().length != ids.length) {
    throw const CatalogBuildException('歌曲 id 重複');
  }
  // ---- 檢查譜面不重複，順便算兩邊的目前版本
  final flat = <CatalogChart>[];
  for (final (i, s) in songs.indexed) {
    final keys = <(String, String)>{};
    for (final c in s.charts) {
      if (!keys.add((c.type, c.difficulty))) {
        throw CatalogBuildException(
          'data.json：${s.title} 有重複的譜面 ${c.type} ${c.difficulty}',
        );
      }
      flat.add(
        CatalogChart(
          songId: ids[i],
          type: c.type,
          difficulty: c.difficulty,
          levelJp: c.jp.level,
          constantJp: c.jp.constant,
          versionJpId: c.jp.version,
          inJp: c.jp.available,
          levelIntl: c.intl.level,
          constantIntl: c.intl.constant,
          versionIntlId: c.intl.version,
          inIntl: c.intl.available,
        ),
      );
    }
  }
  int? current({required bool intl}) =>
      currentVersionOf(flat, intl: intl, minSongs: minVersionSongs);
  final currentJp = current(intl: false);
  final currentIntl = current(intl: true);
  String? nameOf(int? v) => v == null ? null : versions[v]['name'] as String;

  // ---- 輸出
  final payload = <String, Object?>{
    'formatVersion': catalogFormatVersion,
    'dataVersion': '', // 下面算完 hash 再填
    'sourceDate': updated,
    'currentVersion': {'jp': currentJp, 'intl': currentIntl},
    'versions': versions,
    'songs': [
      for (final (i, s) in songs.indexed)
        {
          'id': ids[i],
          'title': s.title,
          'artist': s.artist,
          'category': s.category,
          'bpm': s.bpm,
          'version': s.version,
          'releaseDate': s.releaseDate,
          'imageName': s.imageName,
          if (s.locked) 'locked': true,
          if (s.comment != null) 'comment': s.comment,
          'charts': [
            for (final c in s.charts)
              {
                'type': c.type,
                'difficulty': c.difficulty,
                'jp': c.jp.toJson(),
                'intl': c.intl.toJson(),
                'notes': ?c.notes,
              },
          ],
        },
    ],
  };
  // 資料版本 = 上游日期 + 內容 hash（dataVersion 填空字串時整份輸出的 sha256 前 12 碼）
  final dataVersion = catalogDataVersion(updated, encodeCatalogJson(payload));
  payload['dataVersion'] = dataVersion;

  return CatalogBuild(
    json: encodeCatalogJson(payload),
    dataVersion: dataVersion,
    songCount: songs.length,
    chartCount: flat.length,
    skippedUtageSongs: skippedUtage,
    missingNotesTitles: Set.unmodifiable(missingNotesTitles),
    currentVersionJp: nameOf(currentJp),
    currentVersionIntl: nameOf(currentIntl),
  );
}

/// 歌曲 id 規則（使用者 2026-12-23 決定「曲名，同名時加類別」）：
///
/// - 曲名不重複：id = 曲名（原樣，不 trim）。
/// - 曲名重複：**最舊的那首**（歌曲版本最早；同版本比發行日；再同就比在輸入裡的
///   順序）用曲名，其他的用 `曲名（類別）`（全形括號）。這樣之後新版本再出同名歌，
///   舊的 id 都不會變。
/// - 加了類別還是撞號（同名又同類別），或和別首的曲名撞號，就丟
///   [CatalogBuildException]，要人來決定（在這裡加特例）。
List<String> assignSongIds(
  List<({String title, String category, int version, String releaseDate})>
  songs,
) {
  final byTitle = <String, List<int>>{};
  for (final (i, s) in songs.indexed) {
    (byTitle[s.title] ??= []).add(i);
  }
  final ids = List<String>.filled(songs.length, '');
  for (final group in byTitle.values) {
    final sorted = [...group]
      ..sort((a, b) {
        final byVersion = songs[a].version.compareTo(songs[b].version);
        if (byVersion != 0) return byVersion;
        final byDate = songs[a].releaseDate.compareTo(songs[b].releaseDate);
        if (byDate != 0) return byDate;
        return a.compareTo(b);
      });
    for (final (rank, i) in sorted.indexed) {
      final s = songs[i];
      ids[i] = rank == 0 ? s.title : '${s.title}（${s.category}）';
    }
  }
  final seen = <String>{};
  for (final (i, id) in ids.indexed) {
    if (!seen.add(id)) {
      throw CatalogBuildException(
        '歌曲 id 撞號：$id（${songs[i].title}／${songs[i].category}），'
        '要在 assignSongIds 加特例',
      );
    }
  }
  return ids;
}

/// 舊的輸出裡有、新的輸出裡沒有的歌曲 id（發佈前檢查 id 有沒有變）。
/// [oldJson] 讀不懂時回傳 null。
List<String>? missingSongIds(String oldJson, String newJson) {
  Set<String>? idsOf(String text) {
    try {
      final root = jsonDecode(text);
      if (root is! Map || root['songs'] is! List) return null;
      return {
        for (final s in root['songs'] as List)
          if (s is Map && s['id'] is String) s['id'] as String,
      };
    } on FormatException {
      return null;
    }
  }

  final before = idsOf(oldJson);
  final after = idsOf(newJson);
  if (before == null || after == null) return null;
  return [
    for (final id in before)
      if (!after.contains(id)) id,
  ];
}

/// 兩區的目前版本和舊檔不同時，各列一行說明（發佈前要人確認，新曲枠會跟著換）。
/// [oldJson] 讀不懂時回傳 null。
List<String>? currentVersionChanges(String oldJson, Catalog after) {
  final Catalog before;
  try {
    before = parseCatalog(jsonDecode(oldJson));
  } on FormatException {
    return null;
  }
  String name(Catalog c, int? id) =>
      c.versions.where((v) => v.id == id).firstOrNull?.name ?? '（沒有）';
  return [
    for (final (label, a, b) in [
      (
        '日版',
        name(before, before.currentVersionJp),
        name(after, after.currentVersionJp),
      ),
      (
        '國際版',
        name(before, before.currentVersionIntl),
        name(after, after.currentVersionIntl),
      ),
    ])
      if (a != b) '$label：$a → $b',
  ];
}

/// [json] 是 dataVersion 填空字串時的完整檔案。
String catalogDataVersion(String sourceDate, String json) {
  final hash = sha256.convert(utf8.encode(json)).toString().substring(0, 12);
  return '$sourceDate+$hash';
}

/// 精簡格式的文字：最上層每個鍵一行、`versions` 和 `songs` 每個元素一行，
/// 其他地方不留空白。git diff 時一首歌的變動就是一行。
String encodeCatalogJson(Map<String, Object?> doc) {
  const perLine = {'versions', 'songs'};
  final b = StringBuffer('{\n');
  var first = true;
  for (final MapEntry(:key, :value) in doc.entries) {
    if (!first) b.write(',\n');
    first = false;
    b.write('${jsonEncode(key)}:');
    if (perLine.contains(key) && value is List) {
      b.write('[\n');
      b.write(value.map(jsonEncode).join(',\n'));
      b.write('\n]');
    } else {
      b.write(jsonEncode(value));
    }
  }
  b.write('\n}\n');
  return b.toString();
}

// ------------------------------------------------------------ 內部

class _Song {
  bool get isUtage => charts.firstOrNull?.type == ChartTypeCode.utage;

  const _Song({
    required this.title,
    required this.artist,
    required this.category,
    required this.bpm,
    required this.version,
    required this.releaseDate,
    required this.imageName,
    required this.locked,
    required this.comment,
    required this.charts,
  });

  final String title;
  final String artist;
  final String category;
  final int? bpm;
  final int version;
  final String releaseDate;
  final String imageName;
  final bool locked;
  final String? comment;
  final List<_Chart> charts;
}

class _Chart {
  const _Chart({
    required this.type,
    required this.difficulty,
    required this.jp,
    required this.intl,
    required this.notes,
  });

  final String type;
  final String difficulty;
  final _RegionValues jp;
  final _RegionValues intl;

  /// `[tap, hold, slide, touch, break]`；沒有可靠的物量是 null
  final List<int>? notes;
}

class _RegionValues {
  const _RegionValues({
    required this.level,
    required this.constant,
    required this.version,
    required this.available,
  });

  final String level;
  final double? constant;
  final int version;
  final bool available;

  /// `[等級, 定數 或 null, 版本索引, 是否收錄]`
  List<Object?> toJson() => [level, constant, version, available];
}

/// 定數：`internalLevel` 是字串。null 表示上游只有等級（`internalLevelValue`
/// 是用等級估的，不能用）。
double? _constant(Object? value, String where) {
  if (value == null) return null;
  final constant = value is String ? double.tryParse(value) : null;
  if (constant == null) {
    throw CatalogBuildException('data.json：$where 的定數看不懂：$value');
  }
  return constant;
}

/// 物量；缺項或加總跟 total 不符就當作沒有。
List<int>? _notes(Object? counts) {
  if (counts is! Map) return null;
  final total = counts['total'];
  if (total is! int || total <= 0) return null;
  final notes = <int>[];
  for (final key in ['tap', 'hold', 'slide', 'touch', 'break']) {
    // STD 譜面沒有 TOUCH
    final count = counts[key] ?? (key == 'touch' ? 0 : null);
    if (count is! int || count < 0) return null;
    notes.add(count);
  }
  return notes.reduce((sum, count) => sum + count) == total ? notes : null;
}

bool _bool(Object? v, String where) {
  if (v is bool) return v;
  throw CatalogBuildException('data.json：$where 不是 true/false');
}

List<Object?> _list(Object? v, String where) {
  if (v is List) return v;
  throw CatalogBuildException('data.json：$where 不是陣列');
}

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw CatalogBuildException('data.json：$where 不是物件');
}

String _str(Object? v, String where) {
  if (v is String) return v;
  throw CatalogBuildException('data.json：$where 不是字串');
}

String? _optStr(Object? v, String where) {
  if (v == null || v is String) return v as String?;
  throw CatalogBuildException('data.json：$where 不是字串');
}
