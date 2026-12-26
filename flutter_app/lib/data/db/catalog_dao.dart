/// 目錄資料（歌曲、譜面、版本）的讀寫。
library;

import 'package:drift/drift.dart';

import '../net/net_regions.dart';
import '../songs/catalog.dart';
import 'app_database.dart';

part 'catalog_dao.g.dart';

/// 整批替換目錄的結果
class CatalogReplaceResult {
  const CatalogReplaceResult({
    required this.songs,
    required this.charts,
    required this.removedSongs,
    required this.removedCharts,
    required this.rematched,
  });

  /// 新目錄的歌曲數、譜面數
  final int songs;
  final int charts;

  /// 舊資料有、新資料沒有，被標成 removed 的數量（含之前就 removed 的）
  final int removedSongs;
  final int removedCharts;

  /// 重新對應後 song_id 有變的成績數（best_records + plays）
  final int rematched;
}

/// 某地區看到的譜面（譜面 join 歌曲，等級／定數／版本已依地區取值）
class RegionChart {
  const RegionChart({
    required this.song,
    required this.chart,
    required this.region,
  });

  final DbSong song;
  final DbChart chart;
  final NetRegion region;

  String get level => switch (region) {
    NetRegion.jp => chart.levelJp,
    NetRegion.intl => chart.levelIntl,
  };

  /// null 表示資料裡沒有真正的定數
  double? get constant => switch (region) {
    NetRegion.jp => chart.constantJp,
    NetRegion.intl => chart.constantIntl,
  };

  int? get versionId => switch (region) {
    NetRegion.jp => chart.versionJpId,
    NetRegion.intl => chart.versionIntlId,
  };

  bool get isNew => switch (region) {
    NetRegion.jp => chart.isNewJp,
    NetRegion.intl => chart.isNewIntl,
  };

  /// 該地區目前可玩
  bool get available => switch (region) {
    NetRegion.jp => chart.inJp,
    NetRegion.intl => chart.inIntl,
  };
}

/// 一首歌、它的全部譜面和版本名稱（單曲頁用）
class SongWithCharts {
  const SongWithCharts({
    required this.song,
    required this.charts,
    required this.versionNames,
  });

  final DbSong song;

  /// 依類型、難度排序；含該地區沒有收錄的和 removed 的
  final List<RegionChart> charts;

  /// 版本 id → 名稱
  final Map<int, String> versionNames;
}

@DriftAccessor(tables: [Songs, Charts, Versions, CatalogMeta])
class CatalogDao extends DatabaseAccessor<AppDatabase> with _$CatalogDaoMixin {
  CatalogDao(super.attachedDatabase);

  /// 在一個交易裡整批換掉目錄。成績表不動，只重新對應 song_id。
  ///
  /// 1. 版本表整個換掉。
  /// 2. 全部歌曲、譜面先標 removed，再 upsert 新資料（removed = false）。
  ///    新資料裡沒有的就留著 removed = true，不刪除。
  /// 3. 更新 catalog_meta。
  /// 4. 對未對應、或指到已移除譜面的成績重新對應（[RecordsDao.rematchRecords]）。
  Future<CatalogReplaceResult> replaceCatalog(
    Catalog catalog, {
    String source = CatalogSource.bundled,
    DateTime? now,
  }) {
    return transaction(() async {
      await delete(versions).go();
      await update(songs).write(const SongsCompanion(removed: Value(true)));
      await update(charts).write(const ChartsCompanion(removed: Value(true)));

      await batch((b) {
        b.insertAll(versions, [
          for (final v in catalog.versions)
            VersionsCompanion.insert(
              id: Value(v.id),
              name: v.name,
              abbr: Value(v.abbr),
              releaseDate: Value(v.releaseDate),
            ),
        ]);
        b.insertAllOnConflictUpdate(songs, [
          for (final s in catalog.songs)
            SongsCompanion.insert(
              id: s.id,
              title: s.title,
              artist: s.artist,
              category: s.category,
              imageName: s.imageName,
              bpm: Value(s.bpm),
              versionId: Value(s.versionId),
              releaseDate: Value(s.releaseDate),
              isLocked: Value(s.isLocked),
              isUtage: Value(s.isUtage),
              comment: Value(s.comment),
              removed: const Value(false),
            ),
        ]);
        b.insertAllOnConflictUpdate(charts, [
          for (final c in catalog.charts)
            ChartsCompanion.insert(
              songId: c.songId,
              type: c.type,
              difficulty: c.difficulty,
              levelJp: c.levelJp,
              constantJp: Value(c.constantJp),
              versionJpId: Value(c.versionJpId),
              inJp: c.inJp,
              levelIntl: c.levelIntl,
              constantIntl: Value(c.constantIntl),
              versionIntlId: Value(c.versionIntlId),
              inIntl: c.inIntl,
              isNewJp: Value(c.isNewJp),
              isNewIntl: Value(c.isNewIntl),
              notes: Value(c.notes?.join(',')),
              removed: const Value(false),
            ),
        ]);
      });

      await into(catalogMeta).insertOnConflictUpdate(
        CatalogMetaCompanion.insert(
          id: const Value(1),
          dataVersion: catalog.dataVersion,
          formatVersion: catalog.formatVersion,
          sourceDate: Value(catalog.sourceDate),
          source: source,
          importedAt: now ?? DateTime.now(),
          songCount: catalog.songs.length,
          chartCount: catalog.charts.length,
          currentVersionJpId: Value(catalog.currentVersionJp),
          currentVersionIntlId: Value(catalog.currentVersionIntl),
        ),
      );

      final rematched = await attachedDatabase.recordsDao.rematchRecords();

      Future<int> countRemoved(TableInfo t, Expression<bool> removed) async {
        final n = countAll(filter: removed);
        final q = selectOnly(t)..addColumns([n]);
        return (await q.getSingle()).read(n)!;
      }

      return CatalogReplaceResult(
        songs: catalog.songs.length,
        charts: catalog.charts.length,
        removedSongs: await countRemoved(songs, songs.removed),
        removedCharts: await countRemoved(charts, charts.removed),
        rematched: rematched,
      );
    });
  }

  /// 目前目錄的版本；還沒匯入過是 null
  Future<DbCatalogMeta?> currentMeta() => select(catalogMeta).getSingleOrNull();

  Future<List<DbVersion>> allVersions() =>
      (select(versions)..orderBy([(v) => OrderingTerm.asc(v.id)])).get();

  /// 某地區的譜面與定數。
  ///
  /// 預設只回傳「該地區可玩、而且還在目錄裡」的譜面；[versionId] 可以只看某個版本
  /// （依該地區的版本）。順序：歌曲 id、類型、難度。
  Future<List<RegionChart>> chartsForRegion(
    NetRegion region, {
    int? versionId,
    bool includeUnavailable = false,
  }) async {
    final q = select(charts)
        .join([innerJoin(songs, songs.id.equalsExp(charts.songId))]);
    final inRegion = switch (region) {
      NetRegion.jp => charts.inJp,
      NetRegion.intl => charts.inIntl,
    };
    final version = switch (region) {
      NetRegion.jp => charts.versionJpId,
      NetRegion.intl => charts.versionIntlId,
    };
    q.where(charts.removed.not());
    if (!includeUnavailable) q.where(inRegion);
    if (versionId != null) q.where(version.equals(versionId));
    q.orderBy([OrderingTerm.asc(songs.id), OrderingTerm.asc(charts.type)]);
    final rows = await q.get();
    final result = [
      for (final r in rows)
        RegionChart(
          song: r.readTable(songs),
          chart: r.readTable(charts),
          region: region,
        ),
    ];
    // 難度照 basic → remaster，SQL 裡用字串排會變成字母順序
    result.sort((a, b) {
      final bySong = a.song.id.compareTo(b.song.id);
      if (bySong != 0) return bySong;
      final byType = a.chart.type.compareTo(b.chart.type);
      if (byType != 0) return byType;
      return _difficultyOrder(a.chart.difficulty)
          .compareTo(_difficultyOrder(b.chart.difficulty));
    });
    return result;
  }

  Future<List<DbSong>> songsByIds(Set<String> ids) =>
      (select(songs)..where((s) => s.id.isIn(ids))).get();

  /// [songId] 這首歌和它的全部譜面，等級、定數、版本用 [region] 的。
  /// 歌曲資料裡沒有這首是 null
  Future<SongWithCharts?> songWithCharts(
    NetRegion region,
    String songId,
  ) async {
    final song = await (select(
      songs,
    )..where((s) => s.id.equals(songId))).getSingleOrNull();
    if (song == null) return null;
    final rows = await (select(
      charts,
    )..where((c) => c.songId.equals(songId))).get();
    rows.sort((a, b) {
      final byType = a.type.compareTo(b.type);
      if (byType != 0) return byType;
      return _difficultyOrder(a.difficulty)
          .compareTo(_difficultyOrder(b.difficulty));
    });
    return SongWithCharts(
      song: song,
      charts: [
        for (final c in rows) RegionChart(song: song, chart: c, region: region),
      ],
      versionNames: {for (final v in await allVersions()) v.id: v.name},
    );
  }

  /// 一首歌的類別（日文類別名稱，含 removed 的歌）；沒有這首是 null
  Future<String?> songCategory(String songId) async => (await (select(
    songs,
  )..where((s) => s.id.equals(songId))).getSingleOrNull())?.category;

  /// 單一譜面（不分地區、含 removed）
  Future<DbChart?> chartByKey(String songId, String type, String difficulty) =>
      (select(charts)..where(
            (c) =>
                c.songId.equals(songId) &
                c.type.equals(type) &
                c.difficulty.equals(difficulty),
          ))
          .getSingleOrNull();
}

int _difficultyOrder(String d) {
  final i = DifficultyCode.all.indexOf(d);
  return i < 0 ? DifficultyCode.all.length : i;
}
