/// 一筆 rating snapshot，欄位對應資料表 `rating_snapshots`
/// （`lib/data/db/tables.dart` 的 `RatingSnapshots`，少了自動編號的 id）。
class RatingSnapshot {
  const RatingSnapshot({
    required this.takenAt,
    required this.total,
    required this.newTotal,
    required this.oldTotal,
    this.officialRating,
    this.catalogDataVersion,
  });

  /// 記錄的時間（同步完成的時間）。
  final DateTime takenAt;

  /// B50 總分（自己算的）。
  final int total;

  /// 新曲 B15 小計。
  final int newTotal;

  /// 舊曲 B35 小計。
  final int oldTotal;

  /// 官方頁面顯示的 Rating（拿來核對，可能沒有）。
  final int? officialRating;

  /// 計算時用的目錄版本（`catalog_meta.data_version`）。
  final String? catalogDataVersion;
}

/// 依時間由舊到新排序；同時間的維持原本順序（資料庫是依 id）。
List<RatingSnapshot> sortSnapshots(Iterable<RatingSnapshot> snapshots) {
  final indexed = snapshots.indexed.toList()
    ..sort((a, b) {
      final byTime = a.$2.takenAt.compareTo(b.$2.takenAt);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// 「最近 +N」：最後一次總分有變動的那筆快照，和它前一筆的差。
class RatingChange {
  const RatingChange({required this.delta, required this.at});

  /// 變化量（可能是負的，例如新版本換新曲枠）。不會是 0。
  final int delta;

  /// 變動那次快照的時間。
  final DateTime at;
}

/// 從最新往回找第一次總分有變的快照；從來沒變過（或少於 2 筆）回傳 null。
///
/// 最近幾次同步分數沒變時，仍然顯示上一次變動（日期會比較舊）。
RatingChange? latestRatingChange(Iterable<RatingSnapshot> snapshots) {
  final sorted = sortSnapshots(snapshots);
  for (var i = sorted.length - 1; i > 0; i--) {
    final delta = sorted[i].total - sorted[i - 1].total;
    if (delta != 0) return RatingChange(delta: delta, at: sorted[i].takenAt);
  }
  return null;
}

/// 帶正負號的分數：`+4`、`-3`、`±0`。
String formatSignedDelta(int delta) => switch (delta) {
  > 0 => '+$delta',
  < 0 => '$delta',
  _ => '±0',
};

/// `12/19`（月/日，不補零）。
String formatMonthDay(DateTime d) => '${d.month}/${d.day}';
