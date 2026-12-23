import 'dart:convert';
import 'dart:io';

import 'package:mai_app/data/songs/catalog.dart';

/// `test/fixtures/catalog_sample.json`：精簡格式的 16 首歌，是
/// `test/fixtures/songs_sample.json`（從 JP-maimai-Net 的 songs.json 擷取的 17 首，
/// 含一首宴）用 `tool/build_catalog.dart` 轉出來的結果
/// （`test/tool/build_catalog_test.dart` 會檢查兩者一致）。
///
/// 涵蓋：`Link`／`Link（niconico＆ボーカロイド）`、有國際版覆寫的、只覆寫等級的、
/// 只有定數不同的（Saika）、全形空白標題、只有國際版有的、只有日版有的、
/// 各版本的新曲、兩區都下架的、TRUST／Trust。
Map<String, Object?> loadCatalogSampleJson() =>
    jsonDecode(File('test/fixtures/catalog_sample.json').readAsStringSync())
        as Map<String, Object?>;

Catalog loadCatalogSample() => parseCatalog(loadCatalogSampleJson());

/// `test/fixtures/songs_sample.json`（轉檔工具的輸入）
final File songsSampleFile = File('test/fixtures/songs_sample.json');

/// app 內建的完整歌曲資料（flutter test 的工作目錄是 flutter_app/）
final File bundledCatalogFile = File('assets/catalog.json');

/// 讀完整的內建歌曲資料（不經過 Flutter 的 asset bundle）
Catalog loadBundledCatalogFile() =>
    parseCatalog(jsonDecode(bundledCatalogFile.readAsStringSync()));

/// 版本名稱 → id
int versionIdOf(Catalog c, String name) =>
    c.versions.firstWhere((v) => v.name == name).id;

CatalogChart chartOf(
  Catalog c,
  String songId,
  String type,
  String difficulty,
) => c.charts.firstWhere(
  (x) => x.songId == songId && x.type == type && x.difficulty == difficulty,
);

/// 把 [base] 改一改當作「新版目錄」：[drop] 的歌拿掉、[renames] 的 songId 換掉、
/// [dropCharts] 的譜面拿掉、[dataVersion]／[sourceDate] 換掉。
Catalog modifiedCatalog(
  Catalog base, {
  Set<String> drop = const {},
  Map<String, String> renames = const {},
  Set<(String, String, String)> dropCharts = const {},
  String dataVersion = '2027-01-01+000000000000',
  String? sourceDate = '2027-01-01',
}) {
  String rename(String id) => renames[id] ?? id;
  return Catalog(
    formatVersion: base.formatVersion,
    dataVersion: dataVersion,
    sourceDate: sourceDate,
    versions: base.versions,
    songs: [
      for (final s in base.songs)
        if (!drop.contains(s.id))
          CatalogSong(
            id: rename(s.id),
            title: s.title,
            artist: s.artist,
            category: s.category,
            imageName: s.imageName,
            bpm: s.bpm,
            versionId: s.versionId,
            releaseDate: s.releaseDate,
            isLocked: s.isLocked,
            isUtage: s.isUtage,
            comment: s.comment,
          ),
    ],
    charts: [
      for (final c in base.charts)
        if (!drop.contains(c.songId) &&
            !dropCharts.contains((c.songId, c.type, c.difficulty)))
          CatalogChart(
            songId: rename(c.songId),
            type: c.type,
            difficulty: c.difficulty,
            levelJp: c.levelJp,
            constantJp: c.constantJp,
            versionJpId: c.versionJpId,
            inJp: c.inJp,
            levelIntl: c.levelIntl,
            constantIntl: c.constantIntl,
            versionIntlId: c.versionIntlId,
            inIntl: c.inIntl,
            isNewJp: c.isNewJp,
            isNewIntl: c.isNewIntl,
          ),
    ],
    currentVersionJp: base.currentVersionJp,
    currentVersionIntl: base.currentVersionIntl,
  );
}
