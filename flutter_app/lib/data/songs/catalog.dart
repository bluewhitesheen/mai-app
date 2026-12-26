/// 歌曲目錄：把我們自己的精簡格式（`assets/catalog.json`）轉成要寫進資料庫的資料。
///
/// 純 Dart，不碰資料庫、不連網路，也不 import Flutter（`tool/build_catalog.dart`
/// 會共用這個檔案）。格式定義見 `flutter_app/README.md`「歌曲資料格式」。重點：
/// - 精簡格式由發佈端的 `tool/build_catalog.dart` 從 mai-bot 的
///   `data.json` 轉出來。app 只讀這個格式，不讀別人的檔案。
/// - 每個譜面有日版、國際版各一組值（等級、定數、版本、是否收錄），
///   已由發佈端算好；app 不處理地區覆寫。
/// - 兩邊的「目前版本」也由檔案提供，新曲旗標照它算（[newChartFlags]）。
/// - 宴的類型和難度都是 utage。
/// - 標題原樣保留，不 trim（有一首歌的標題就是一個全形空白）。
library;

/// 這個 app 看得懂的精簡格式版本。只在**不相容**的改動時加一；
/// 新增欄位不用加（app 會忽略不認得的欄位）。
const catalogFormatVersion = 1;

/// 譜面類型代碼
abstract final class ChartTypeCode {
  static const dx = 'dx';
  static const std = 'std';

  /// 宴另列，不在一般類型清單中
  static const utage = 'utage';

  static const all = [dx, std];
}

/// 難度代碼
abstract final class DifficultyCode {
  static const utage = 'utage';
  static const basic = 'basic';
  static const advanced = 'advanced';
  static const expert = 'expert';
  static const master = 'master';
  static const remaster = 'remaster';

  static const all = [basic, advanced, expert, master, remaster];
}

/// 格式版本不是 [catalogFormatVersion]（通常是 app 太舊、讀到新格式的資料）。
///
/// 是 [FormatException] 的子類別，呼叫端可以一起接；要分開顯示訊息時再判斷型別。
class UnsupportedCatalogFormatException extends FormatException {
  UnsupportedCatalogFormatException(this.formatVersion)
    : super(
        '歌曲資料的格式版本是 $formatVersion，這個 app 只支援 '
        '$catalogFormatVersion，請更新 app',
      );

  final int formatVersion;
}

class CatalogVersion {
  const CatalogVersion({
    required this.id,
    required this.name,
    this.abbr,
    this.releaseDate,
  });

  /// 在 `versions` 陣列裡的位置（0 起算），越大越新
  final int id;
  final String name;
  final String? abbr;

  /// `YYYY-MM-DD`
  final String? releaseDate;
}

class CatalogSong {
  const CatalogSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.category,
    required this.imageName,
    this.bpm,
    this.versionId,
    this.releaseDate,
    this.isLocked = false,
    this.isUtage = false,
    this.comment,
  });

  /// 發佈端產生的穩定 id：曲名；同名時，最舊的那首用曲名，
  /// 其他的加 `（類別）`（見 README「歌曲 id」）
  final String id;

  /// 官方標題，原樣保留
  final String title;
  final String artist;

  /// 日文類別名稱，例如 `POPS＆アニメ`
  final String category;

  /// 封面檔名（sha256 + `.png`）
  final String imageName;
  final int? bpm;

  /// 歌曲的版本（[CatalogVersion.id]）
  final int? versionId;
  final String? releaseDate;
  final bool isLocked;

  /// 是否為宴
  final bool isUtage;
  final String? comment;
}

class CatalogChart {
  const CatalogChart({
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.levelJp,
    required this.constantJp,
    required this.versionJpId,
    required this.inJp,
    required this.levelIntl,
    required this.constantIntl,
    required this.versionIntlId,
    required this.inIntl,
    this.notes,
    this.isNewJp = false,
    this.isNewIntl = false,
  });

  final String songId;

  /// [ChartTypeCode]
  final String type;

  /// [DifficultyCode]
  final String difficulty;

  /// 日版顯示等級，例如 `13+`
  final String levelJp;

  /// 日版定數；null 表示資料裡沒有真正的定數
  final double? constantJp;

  /// 日版的版本（[CatalogVersion.id]）
  final int? versionJpId;

  /// 日版目前有收錄
  final bool inJp;
  final String levelIntl;

  /// 國際版定數；null 表示沒有（包括國際版等級和日版不同、上游沒給國際版定數的）
  final double? constantIntl;
  final int? versionIntlId;

  /// 國際版目前有收錄
  final bool inIntl;

  /// 物量，依序為 tap、hold、slide、touch、break。
  final List<int>? notes;

  /// 是否在新曲枠（B15）；見 [newChartFlags]
  final bool isNewJp;
  final bool isNewIntl;

  CatalogChart withNewFlags({required bool jp, required bool intl}) =>
      CatalogChart(
        songId: songId,
        type: type,
        difficulty: difficulty,
        levelJp: levelJp,
        constantJp: constantJp,
        versionJpId: versionJpId,
        inJp: inJp,
        levelIntl: levelIntl,
        constantIntl: constantIntl,
        versionIntlId: versionIntlId,
        inIntl: inIntl,
        notes: notes,
        isNewJp: jp,
        isNewIntl: intl,
      );
}

class Catalog {
  const Catalog({
    required this.dataVersion,
    required this.versions,
    required this.songs,
    required this.charts,
    required this.currentVersionJp,
    required this.currentVersionIntl,
    this.formatVersion = catalogFormatVersion,
    this.sourceDate,
  });

  /// 精簡格式的版本（[catalogFormatVersion]）
  final int formatVersion;

  /// 資料版本，例如 `2026-12-11+0123456789ab`（上游日期＋內容 hash）。
  /// 只拿來比對「一不一樣」，不要比大小
  final String dataVersion;

  /// 上游資料的日期（data.json 的 `updateTime`），給畫面顯示用
  final String? sourceDate;
  final List<CatalogVersion> versions;
  final List<CatalogSong> songs;
  final List<CatalogChart> charts;

  /// 各地區的「目前版本」（[CatalogVersion.id]），由發佈端算好
  final int? currentVersionJp;
  final int? currentVersionIntl;
}

/// 解析精簡格式。[json] 是 `jsonDecode` 的結果。
///
/// 先檢查 `formatVersion`：不是 [catalogFormatVersion] 就丟
/// [UnsupportedCatalogFormatException]，不往下解析。其他格式錯誤丟
/// [FormatException]。
Catalog parseCatalog(Object? json) {
  if (json is! Map) throw const FormatException('歌曲資料：最上層不是物件');
  final formatVersion = json['formatVersion'];
  if (formatVersion is! int) {
    throw const FormatException('歌曲資料：缺少 formatVersion');
  }
  if (formatVersion != catalogFormatVersion) {
    throw UnsupportedCatalogFormatException(formatVersion);
  }
  final dataVersion = _str(json, 'dataVersion', '');
  final sourceDate = _optStr(json, 'sourceDate', '');

  final versions = <CatalogVersion>[];
  for (final (i, v) in _list(json['versions'], 'versions').indexed) {
    final m = _map(v, 'versions[$i]');
    versions.add(
      CatalogVersion(
        id: i,
        name: _str(m, 'name', 'versions[$i]'),
        abbr: _optStr(m, 'abbr', 'versions[$i]'),
        releaseDate: _optStr(m, 'releaseDate', 'versions[$i]'),
      ),
    );
  }
  int? versionRef(Object? v, String where) {
    if (v == null) return null;
    if (v is int && v >= 0 && v < versions.length) return v;
    throw FormatException('歌曲資料：$where 不是有效的版本索引');
  }

  final current = _map(json['currentVersion'], 'currentVersion');
  final currentJp = versionRef(current['jp'], 'currentVersion.jp');
  final currentIntl = versionRef(current['intl'], 'currentVersion.intl');

  final songs = <CatalogSong>[];
  final charts = <CatalogChart>[];
  final seenSongs = <String>{};
  for (final (i, s) in _list(json['songs'], 'songs').indexed) {
    final m = _map(s, 'songs[$i]');
    final id = _str(m, 'id', 'songs[$i]');
    final where = 'songs[$i]($id)';
    if (!seenSongs.add(id)) throw FormatException('歌曲資料：$where：id 重複');
    final bpm = m['bpm'];
    if (bpm != null && bpm is! int) {
      throw FormatException('歌曲資料：$where.bpm 不是整數');
    }
    final locked = m['locked'] ?? false;
    if (locked is! bool) throw FormatException('歌曲資料：$where.locked 不是布林');
    final rawCharts = _list(m['charts'], '$where.charts');
    final isUtage = rawCharts.any(
      (c) => c is Map && c['type'] == ChartTypeCode.utage,
    );
    if (isUtage && rawCharts.length != 1) {
      throw FormatException('歌曲資料：$where 的宴譜面必須剛好一個');
    }
    songs.add(
      CatalogSong(
        id: id,
        title: _str(m, 'title', where),
        artist: _str(m, 'artist', where),
        category: _str(m, 'category', where),
        imageName: _str(m, 'imageName', where),
        bpm: bpm as int?,
        versionId: versionRef(m['version'], '$where.version'),
        releaseDate: _optStr(m, 'releaseDate', where),
        isLocked: locked,
        isUtage: isUtage,
        comment: _optStr(m, 'comment', where),
      ),
    );

    final seenCharts = <(String, String)>{};
    for (final (j, c) in rawCharts.indexed) {
      final cm = _map(c, '$where.charts[$j]');
      final cw = '$where.charts[$j]';
      final type = _str(cm, 'type', cw);
      final difficulty = _str(cm, 'difficulty', cw);
      if (!isUtage && !ChartTypeCode.all.contains(type)) {
        throw FormatException('歌曲資料：$cw.type 不認得：$type');
      }
      if (isUtage
          ? difficulty != DifficultyCode.utage
          : !DifficultyCode.all.contains(difficulty)) {
        throw FormatException('歌曲資料：$cw.difficulty 不認得：$difficulty');
      }
      if (!seenCharts.add((type, difficulty))) {
        throw FormatException('歌曲資料：$cw：譜面重複');
      }
      final jp = _region(cm['jp'], '$cw.jp', versionRef);
      final intl = _region(cm['intl'], '$cw.intl', versionRef);
      charts.add(
        CatalogChart(
          songId: id,
          type: type,
          difficulty: difficulty,
          levelJp: jp.level,
          constantJp: jp.constant,
          versionJpId: jp.version,
          inJp: jp.available,
          levelIntl: intl.level,
          constantIntl: intl.constant,
          versionIntlId: intl.version,
          inIntl: intl.available,
          notes: _notes(cm['notes'], '$cw.notes'),
        ),
      );
    }
  }

  return Catalog(
    formatVersion: formatVersion,
    dataVersion: dataVersion,
    sourceDate: sourceDate,
    versions: List.unmodifiable(versions),
    songs: List.unmodifiable(songs),
    charts: List.unmodifiable(
      newChartFlags(charts, currentJp: currentJp, currentIntl: currentIntl),
    ),
    currentVersionJp: currentJp,
    currentVersionIntl: currentIntl,
  );
}

List<int>? _notes(Object? v, String where) {
  if (v == null) return null;
  if (v is! List || v.length != 5 || v.any((n) => n is! int || n < 0)) {
    throw FormatException('歌曲資料：$where 必須是 5 個非負整數');
  }
  return List<int>.unmodifiable(v);
}

/// 一個地區的值：`[等級, 定數 或 null, 版本索引, 是否收錄]`
({String level, double? constant, int? version, bool available}) _region(
  Object? v,
  String where,
  int? Function(Object?, String) versionRef,
) {
  if (v is! List || v.length != 4) {
    throw FormatException('歌曲資料：$where 不是 [等級, 定數, 版本, 收錄]');
  }
  final [level, constant, version, available] = v;
  if (level is! String) throw FormatException('歌曲資料：$where 的等級不是字串');
  if (constant != null && constant is! num) {
    throw FormatException('歌曲資料：$where 的定數不是數字');
  }
  if (available is! bool) throw FormatException('歌曲資料：$where 的收錄不是布林');
  return (
    level: level,
    constant: (constant as num?)?.toDouble(),
    version: versionRef(version, '$where 的版本'),
    available: available,
  );
}

/// 該地區有收錄的譜面裡最新的版本（宴不算）。
///
/// app 用檔案裡的 `currentVersion`，轉檔時用這個算出那個值。在電腦上轉，和上一份
/// 不同時會停下來要人確認；線上更新沒有人確認，用 [minSongs] 略過歌太少的版本。
int? currentVersionOf(
  Iterable<CatalogChart> charts, {
  required bool intl,
  int minSongs = 1,
}) {
  final songs = <int, Set<String>>{};
  for (final c in charts) {
    if (c.type == ChartTypeCode.utage) continue;
    if (!(intl ? c.inIntl : c.inJp)) continue;
    final v = intl ? c.versionIntlId : c.versionJpId;
    if (v != null) (songs[v] ??= {}).add(c.songId);
  }
  int? best;
  for (final MapEntry(key: v, value: ids) in songs.entries) {
    if (ids.length >= minSongs && (best == null || v > best)) best = v;
  }
  return best;
}

/// 新曲枠 = 版本是「目前版本」或「前一個版本」的譜面（宴一律不是）。
///
/// [currentJp]／[currentIntl] 由呼叫端決定：[parseCatalog] 用檔案裡的
/// `currentVersion`；之後如果改成讓使用者手動選版本，傳那個值進來就好。
List<CatalogChart> newChartFlags(
  Iterable<CatalogChart> charts, {
  required int? currentJp,
  required int? currentIntl,
}) {
  bool isNew(int? v, int? current) =>
      v != null && current != null && v >= current - 1;
  return [
    for (final c in charts)
      c.withNewFlags(
        jp: c.type != ChartTypeCode.utage && isNew(c.versionJpId, currentJp),
        intl:
            c.type != ChartTypeCode.utage &&
            isNew(c.versionIntlId, currentIntl),
      ),
  ];
}

List<Object?> _list(Object? v, String where) {
  if (v is List) return v;
  throw FormatException('歌曲資料：$where 不是陣列');
}

Map<Object?, Object?> _map(Object? v, String where) {
  if (v is Map) return v;
  throw FormatException('歌曲資料：$where 不是物件');
}

String _str(Map<Object?, Object?> m, String key, String where) {
  final v = m[key];
  if (v is String) return v;
  throw FormatException('歌曲資料：${where.isEmpty ? key : '$where.$key'} 不是字串');
}

String? _optStr(Map<Object?, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null || v is String) return v as String?;
  throw FormatException('歌曲資料：${where.isEmpty ? key : '$where.$key'} 不是字串');
}
