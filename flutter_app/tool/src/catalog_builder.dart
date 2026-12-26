/// 發佈端：把 JP-maimai-Net 的 `data/songs.json` 轉成我們自己的精簡格式。
///
/// 純 Dart，不碰檔案（讀寫檔在 `tool/build_catalog.dart`），方便測試。
/// 格式定義見 `flutter_app/README.md`「歌曲資料格式」；app 端的解析在
/// `lib/data/songs/catalog.dart`。
///
/// songs.json 的格式（`notes/JP-maimai-Net_songs.md` §2）沒有版本號，所以這裡
/// 每個用到的欄位都檢查型別，對不上就丟 [CatalogBuildException]，不要猜。
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:mai_app/data/songs/catalog.dart';

/// 轉檔失敗（輸入格式對不上、id 撞號、目前版本和上游的 `new` 不一致…）
class CatalogBuildException extends FormatException {
  const CatalogBuildException(super.message);
}

/// songs.json 的宴類別名稱
const utageCategoryName = '宴会場';

/// songs.json 譜面欄位 0 的類型代碼
const _typeCodes = {0: ChartTypeCode.dx, 1: ChartTypeCode.std};
const _utageTypeCode = 2;

/// songs.json 地區位元
const _regionJp = 1;
const _regionIntl = 2;

class CatalogBuild {
  const CatalogBuild({
    required this.json,
    required this.dataVersion,
    required this.songCount,
    required this.chartCount,
    required this.skippedUtageSongs,
    required this.currentVersionJp,
    required this.currentVersionIntl,
  });

  /// 要寫進 `assets/catalog.json` 的內容（UTF-8 文字，結尾有換行）
  final String json;
  final String dataVersion;
  final int songCount;
  final int chartCount;
  final int skippedUtageSongs;

  /// 版本名稱
  final String? currentVersionJp;
  final String? currentVersionIntl;
}

/// 轉檔。[songsJson] 是 songs.json `jsonDecode` 的結果。
///
/// 同樣的輸入一定得到一模一樣的輸出（不放轉檔時間）。
CatalogBuild buildCatalog(Object? songsJson) {
  final root = _map(songsJson, '最上層');
  final updated = _str(root['updated'], 'updated');
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(updated)) {
    throw CatalogBuildException('songs.json：updated 不是 YYYY-MM-DD：$updated');
  }
  final cats = [
    for (final (i, c) in _list(root['cats'], 'cats').indexed)
      _str(c, 'cats[$i]'),
  ];
  final versions = <Map<String, Object?>>[];
  for (final (i, v) in _list(root['vers'], 'vers').indexed) {
    final row = _list(v, 'vers[$i]');
    if (row.length < 3) throw CatalogBuildException('songs.json：vers[$i] 欄位不足');
    versions.add({
      'name': _str(row[0], 'vers[$i][0]'),
      'abbr': _optStr(row[1], 'vers[$i][1]'),
      'releaseDate': _optStr(row[2], 'vers[$i][2]'),
    });
  }
  int versionIndex(Object? v, String where) {
    if (v is int && v >= 0 && v < versions.length) return v;
    throw CatalogBuildException('songs.json：$where 不是有效的版本索引：$v');
  }

  final upstreamNew = [
    for (final (i, n) in _list(root['new'], 'new').indexed) _str(n, 'new[$i]'),
  ];

  // ---- 讀歌曲
  final songs = <_Song>[];
  var skippedUtage = 0;
  for (final (i, s) in _list(root['songs'], 'songs').indexed) {
    final row = _list(s, 'songs[$i]');
    if (row.length < 11) {
      throw CatalogBuildException('songs.json：songs[$i] 欄位不足');
    }
    final title = _str(row[0], 'songs[$i][0]');
    final where = 'songs[$i]($title)';
    final catIndex = row[2];
    if (catIndex is! int || catIndex < 0 || catIndex >= cats.length) {
      throw CatalogBuildException('songs.json：$where 的類別索引不對：$catIndex');
    }
    final category = cats[catIndex];
    final rawCharts = _list(row[10], '$where 的譜面');
    final isUtage =
        category == utageCategoryName ||
        (rawCharts.isNotEmpty &&
            rawCharts.every(
              (c) => c is List && c.isNotEmpty && c[0] == _utageTypeCode,
            ));
    if (isUtage && rawCharts.length != 1) {
      throw CatalogBuildException('$where 的宴譜面必須剛好一個');
    }

    final bpm = row[4];
    if (bpm != null && bpm is! num) {
      throw CatalogBuildException('songs.json：$where 的 BPM 不是數字');
    }
    final locked = row[8];
    if (locked != 0 && locked != 1) {
      throw CatalogBuildException('songs.json：$where 的未解禁旗標不是 0/1');
    }

    final charts = <_Chart>[];
    for (final (j, c) in rawCharts.indexed) {
      final cw = '$where 的譜面[$j]';
      final ch = _list(c, cw);
      if (ch.length != 10) {
        throw CatalogBuildException('songs.json：$cw 不是 10 個欄位');
      }
      if ((ch[0] == _utageTypeCode) != isUtage) {
        throw CatalogBuildException('$where 的譜面類型不一致');
      }
      final type = isUtage ? ChartTypeCode.utage : _typeCodes[ch[0]];
      if (type == null) {
        throw CatalogBuildException('songs.json：$cw 的類型不認得：${ch[0]}');
      }
      final diffIndex = ch[1];
      if (!isUtage &&
          (diffIndex is! int ||
              diffIndex < 0 ||
              diffIndex >= DifficultyCode.all.length)) {
        throw CatalogBuildException('songs.json：$cw 的難度不認得：$diffIndex');
      }
      final regions = ch[7];
      if (regions is! int) {
        throw CatalogBuildException('songs.json：$cw 的地區位元不是整數');
      }
      final jp = _RegionValues(
        level: _str(ch[2], '$cw 的等級'),
        constant: isUtage ? null : _constant(ch[3], ch[4], cw),
        version: versionIndex(ch[8], '$cw 的版本'),
        available: regions & _regionJp != 0,
      );
      final ovr = ch[9];
      final _RegionValues intl;
      if (ovr == 0) {
        intl = jp.withAvailable(regions & _regionIntl != 0);
      } else if (ovr is List && ovr.length == 4) {
        intl = _RegionValues(
          level: _str(ovr[0], '$cw 的國際版等級'),
          constant: isUtage ? null : _constant(ovr[1], ovr[2], '$cw 的國際版'),
          version: versionIndex(ovr[3], '$cw 的國際版版本'),
          available: regions & _regionIntl != 0,
        );
      } else {
        throw CatalogBuildException('songs.json：$cw 的國際版欄位不是 0 或 4 個值的陣列');
      }
      charts.add(
        _Chart(
          type: type,
          difficulty: isUtage
              ? DifficultyCode.utage
              : DifficultyCode.all[diffIndex as int],
          jp: jp,
          intl: intl,
          notes: _notes(ch[6], '$cw 的物量'),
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
    final comment = row[9];
    songs.add(
      _Song(
        title: title,
        artist: _str(row[1], '$where 的藝術家'),
        category: category,
        bpm: (bpm as num?)?.round(),
        version: versionIndex(row[3], '$where 的版本'),
        releaseDate: _str(row[5], '$where 的發行日'),
        imageName: _str(row[6], '$where 的封面'),
        locked: locked == 1,
        comment: comment is String && comment.isNotEmpty ? comment : null,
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
          'songs.json：${s.title} 有重複的譜面 ${c.type} ${c.difficulty}',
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
  final currentJp = currentVersionOf(flat, intl: false);
  final currentIntl = currentVersionOf(flat, intl: true);
  String? nameOf(int? v) => v == null ? null : versions[v]['name'] as String;

  // 上游的 `new` 是國際版新曲枠的兩個版本，要和我們算的一致
  final expectedNew = [
    if (currentIntl != null && currentIntl > 0) nameOf(currentIntl - 1),
    if (currentIntl != null) nameOf(currentIntl),
  ];
  if (upstreamNew.join('\n') != expectedNew.join('\n')) {
    throw CatalogBuildException(
      '國際版目前版本對不上：算出來的新曲枠是 $expectedNew，songs.json 的 new 是 '
      '$upstreamNew。先確認上游資料，不要直接發佈',
    );
  }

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
                if (c.notes != null) 'notes': c.notes,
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

/// [json] 是 dataVersion 填空字串時的完整檔案。
String catalogDataVersion(String sourceDate, String json) {
  final hash = sha256.convert(utf8.encode(json)).toString().substring(0, 12);
  return '$sourceDate+$hash';
}

/// 檢查物量 `[tap, hold, slide, touch, break, total]`，回傳去掉 total 的五個數字。
/// 沒有 touch 的譜面，上游的 touch 是 null，當作 0。其他細項缺了、或加總和 total
/// 不符，就回傳 null（當作沒有物量），不要猜。
List<int>? completeNotes(List<Object?> counts) {
  final [tap, hold, slide, touch, breaks, total] = counts;
  final notes = <int>[];
  for (final count in [tap, hold, slide, touch ?? 0, breaks]) {
    if (count is! int || count < 0) return null;
    notes.add(count);
  }
  final sum = notes.reduce((sum, count) => sum + count);
  return sum > 0 && sum == total ? notes : null;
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

  /// `[tap, hold, slide, touch, break]`；上游沒有是 null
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

  _RegionValues withAvailable(bool v) => _RegionValues(
    level: level,
    constant: constant,
    version: version,
    available: v,
  );

  /// `[等級, 定數 或 null, 版本索引, 是否收錄]`
  List<Object?> toJson() => [level, constant, version, available];
}

/// 定數：估計旗標是 0 才是真的定數；是 1 表示上游只有等級，存 null
double? _constant(Object? value, Object? estimated, String where) {
  if (estimated == 1) return null;
  if (estimated != 0) {
    throw CatalogBuildException('songs.json：$where 的估計旗標不是 0/1');
  }
  if (value is! num) throw CatalogBuildException('songs.json：$where 的定數不是數字');
  return value.toDouble();
}

/// 譜面的物量：0 是上游沒有（例如宴），其他一定是 6 個值，見 [completeNotes]。
List<int>? _notes(Object? v, String where) {
  if (v == 0) return null;
  if (v is! List || v.length != 6 || v.any((n) => n != null && n is! int)) {
    throw CatalogBuildException('songs.json：$where 不是 0 或 6 個整數的陣列');
  }
  return completeNotes(v);
}

List<Object?> _list(Object? v, String where) {
  if (v is List) return v;
  throw CatalogBuildException('songs.json：$where 不是陣列');
}

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw CatalogBuildException('songs.json：$where 不是物件');
}

String _str(Object? v, String where) {
  if (v is String) return v;
  throw CatalogBuildException('songs.json：$where 不是字串');
}

String? _optStr(Object? v, String where) {
  if (v == null || v is String) return v as String?;
  throw CatalogBuildException('songs.json：$where 不是字串');
}
