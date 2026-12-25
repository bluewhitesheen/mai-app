/// 把 zetaraku 格式的物量補進精簡目錄。
library;

import 'dart:convert';

import 'package:mai_app/data/songs/catalog.dart';

import 'catalog_builder.dart';

class CatalogNotesBuild {
  const CatalogNotesBuild({
    required this.json,
    required this.catalog,
    required this.withNotes,
    required this.withoutNotes,
    required this.missingRegularTitles,
  });

  final String json;
  final Catalog catalog;
  final int withNotes;
  final int withoutNotes;
  final Set<String> missingRegularTitles;
}

/// 只改物量與資料版本。來源沒有可確認的物量時，保留既有資料。
CatalogNotesBuild addCatalogNotes(String json, Object? data) {
  final catalog = parseCatalog(jsonDecode(json));
  final sourceDate = catalog.sourceDate;
  if (sourceDate == null) {
    throw const CatalogBuildException('歌曲資料：缺少 sourceDate');
  }
  if (data is! Map || data['songs'] is! List) {
    throw const CatalogBuildException('data.json：缺少 songs 陣列');
  }
  final byTitle = <(String, bool), List<Map>>{};
  for (final song in data['songs'] as List) {
    if (song is! Map || song['title'] is! String || song['sheets'] is! List) {
      throw const CatalogBuildException('data.json：歌曲缺少曲名或譜面陣列');
    }
    final kinds = <bool>{};
    for (final sheet in song['sheets'] as List) {
      if (sheet is! Map ||
          sheet['type'] is! String ||
          sheet['difficulty'] is! String) {
        throw const CatalogBuildException('data.json：譜面缺少類型或難度');
      }
      kinds.add(sheet['type'] == ChartTypeCode.utage);
    }
    for (final isUtage in kinds) {
      (byTitle[(song['title'] as String, isUtage)] ??= []).add(song);
    }
  }

  final songs = {for (final song in catalog.songs) song.id: song};
  final titleCounts = <(String, bool), int>{};
  for (final song in catalog.songs) {
    titleCounts.update(
      (song.title, song.isUtage),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  final utageLevelCounts = <(String, String), int>{};
  for (final chart in catalog.charts) {
    if (chart.type != ChartTypeCode.utage) continue;
    final key = (songs[chart.songId]!.title, chart.levelJp);
    utageLevelCounts.update(key, (count) => count + 1, ifAbsent: () => 1);
  }
  final updates = <List<int>?>[];
  final missingRegularTitles = <String>{};
  var withNotes = 0;
  for (final chart in catalog.charts) {
    final song = songs[chart.songId]!;
    final key = (song.title, song.isUtage);
    final ambiguousUtage =
        (utageLevelCounts[(song.title, chart.levelJp)] ?? 0) > 1;
    final notes = ambiguousUtage && song.isUtage
        ? null
        : _matchNotes(
            song,
            chart,
            byTitle[key] ?? const [],
            sameTitle: titleCounts[key]! > 1,
          );
    updates.add(notes);
    if (notes != null || chart.notes != null) {
      withNotes++;
    } else if (!song.isUtage) {
      missingRegularTitles.add(song.title);
    }
  }

  final (withoutVersion, versionStart) = _patchNotes(json, updates);
  final version = catalogDataVersion(sourceDate, withoutVersion);
  final output = withoutVersion.replaceRange(
    versionStart,
    versionStart + 2,
    jsonEncode(version),
  );
  return CatalogNotesBuild(
    json: output,
    catalog: parseCatalog(jsonDecode(output)),
    withNotes: withNotes,
    withoutNotes: catalog.charts.length - withNotes,
    missingRegularTitles: Set.unmodifiable(missingRegularTitles),
  );
}

List<int>? _matchNotes(
  CatalogSong song,
  CatalogChart chart,
  List<Map> candidates, {
  required bool sameTitle,
}) {
  final disambiguate = sameTitle || candidates.length > 1;
  if (!song.isUtage && disambiguate) {
    candidates = candidates.where((candidate) {
      return candidate['category'] == song.category ||
          candidate['imageName'] == song.imageName;
    }).toList();
  }
  if (!song.isUtage && candidates.length != 1) return null;

  var sheets = [
    for (final candidate in candidates)
      for (final sheet in (candidate['sheets'] as List).cast<Map>())
        if (sheet['type'] == chart.type &&
            (song.isUtage || sheet['difficulty'] == chart.difficulty))
          sheet,
  ];
  if (song.isUtage && (disambiguate || sheets.length > 1)) {
    sheets = sheets.where((sheet) => sheet['level'] == chart.levelJp).toList();
  }
  if (sheets.length != 1) return null;
  return _validNotes(sheets.single['noteCounts']);
}

List<int>? _validNotes(Object? counts) {
  if (counts is! Map) return null;
  final total = counts['total'];
  if (total is! int || total <= 0) return null;

  final notes = <int>[];
  for (final key in ['tap', 'hold', 'slide', 'touch', 'break']) {
    final count = counts[key] ?? (key == 'touch' ? 0 : null);
    if (count is! int || count < 0) return null;
    notes.add(count);
  }
  return notes.reduce((sum, count) => sum + count) == total ? notes : null;
}

/// JSON 已由 parseCatalog 驗證。掃描 token 位置，只替換指定的值，
/// 保留原始排版、字串跳脫和其他欄位的寫法。
(String, int) _patchNotes(String json, List<List<int>?> updates) {
  final tokens = RegExp(r'"(?:[^"\\]|\\.)*"|[^\s"{}\[\],:]+|[{}\[\],:]')
      .allMatches(json)
      .iterator;
  tokens.moveNext();

  var tokenEnd = 0;
  Match take() {
    final token = tokens.current;
    tokenEnd = token.end;
    tokens.moveNext();
    return token;
  }

  String? peek() => tokens.current[0];

  final output = StringBuffer();
  var copied = 0;
  var versionStart = 0;
  var chartIndex = 0;
  void replace(int start, int end, String value) {
    output
      ..write(json.substring(copied, start))
      ..write(value);
    copied = end;
  }

  void value(List<Object> path) {
    final first = take();
    switch (first[0]) {
      case '{':
        final notes = switch (path) {
          ['songs', int _, 'charts', int _] => updates[chartIndex++],
          _ => null,
        };
        var hasNotes = false;
        while (peek() != '}') {
          final key = jsonDecode(take()[0]!) as String;
          take(); // 冒號
          final start = tokens.current.start;
          if (path.isEmpty && key == 'dataVersion') {
            final token = take();
            versionStart = output.length + token.start - copied;
            replace(token.start, token.end, '""');
          } else if (key == 'notes' && notes != null) {
            value([...path, key]);
            replace(start, tokenEnd, jsonEncode(notes));
            hasNotes = true;
          } else {
            value([...path, key]);
          }
          if (peek() == ',') take();
        }
        final close = take();
        if (notes != null && !hasNotes) {
          replace(close.start, close.start, ',"notes":${jsonEncode(notes)}');
        }
      case '[':
        var index = 0;
        while (peek() != ']') {
          value([...path, index++]);
          if (peek() == ',') take();
        }
        take();
    }
  }

  value(const []);
  output.write(json.substring(copied));
  return (output.toString(), versionStart);
}
