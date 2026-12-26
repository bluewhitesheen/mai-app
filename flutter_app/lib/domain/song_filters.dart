import 'dart:convert';

import 'rating.dart';
import 'song_list.dart';

/// 歌曲頁的篩選和排序選擇（不含搜尋文字），存在 app 設定裡。
class SongFilters {
  const SongFilters({
    this.difficulties = const {},
    this.levels = const {},
    this.versionId,
    this.sort = SongSort.constantDesc,
    this.hideUnplayed,
  });

  /// 讀 [encode] 存的字串；沒存過、讀不懂的欄位用預設值。
  factory SongFilters.fromStored(String? stored) {
    if (stored == null) return const SongFilters();
    final Object? json;
    try {
      json = jsonDecode(stored);
    } on FormatException {
      return const SongFilters();
    }
    if (json is! Map<String, Object?>) return const SongFilters();
    List<String> strings(Object? value) =>
        value is List ? value.whereType<String>().toList() : const [];
    final difficulties = Difficulty.values.asNameMap();
    final versionId = json['version'];
    final hideUnplayed = json['hideUnplayed'];
    return SongFilters(
      difficulties: {
        for (final name in strings(json['difficulties'])) ?difficulties[name],
      },
      levels: strings(json['levels']).toSet(),
      versionId: versionId is int ? versionId : null,
      sort: SongSort.values.asNameMap()[json['sort']] ?? SongSort.constantDesc,
      hideUnplayed: hideUnplayed is bool ? hideUnplayed : null,
    );
  }

  /// 空的是全部。
  final Set<Difficulty> difficulties;

  /// 空的是全部。可能有目前地區、目前難度沒有的等級，顯示前要過
  /// [levelsStillAvailable]。
  final Set<String> levels;

  /// null 是全部。目前地區可能沒有這個版本，顯示前要過 [versionOrAll]。
  final int? versionId;
  final SongSort sort;

  /// null 是使用者還沒動過開關：有成績就隱藏，完全沒有成績時不隱藏（不然清單
  /// 是空的）。
  final bool? hideUnplayed;

  SongFilters withDifficulties(
    Set<Difficulty> difficulties,
    Set<String> levels,
  ) => _copy(difficulties: difficulties, levels: levels);

  SongFilters withLevels(Set<String> levels) => _copy(levels: levels);

  SongFilters withVersion(int? versionId) => SongFilters(
    difficulties: difficulties,
    levels: levels,
    versionId: versionId,
    sort: sort,
    hideUnplayed: hideUnplayed,
  );

  SongFilters withSort(SongSort sort) => _copy(sort: sort);

  SongFilters withHideUnplayed(bool hide) => _copy(hideUnplayed: hide);

  SongFilters _copy({
    Set<Difficulty>? difficulties,
    Set<String>? levels,
    SongSort? sort,
    bool? hideUnplayed,
  }) => SongFilters(
    difficulties: difficulties ?? this.difficulties,
    levels: levels ?? this.levels,
    versionId: versionId,
    sort: sort ?? this.sort,
    hideUnplayed: hideUnplayed ?? this.hideUnplayed,
  );

  String encode() => jsonEncode({
    'difficulties': [for (final d in difficulties) d.name],
    'levels': levels.toList(),
    'version': versionId,
    'sort': sort.name,
    'hideUnplayed': hideUnplayed,
  });
}
