/// 資料庫的列 → domain 物件（`domain/rating.dart` 等）。純轉換，不查資料庫。
library;

import '../../domain/player.dart';
import '../../domain/rating.dart';
import '../../domain/rating_snapshot.dart';
import '../../domain/play.dart';
import '../../domain/song_detail.dart';
import '../net/net_regions.dart';
import '../songs/catalog.dart';
import '../songs/song_matcher.dart';
import 'app_database.dart';
import 'catalog_dao.dart';
import 'records_dao.dart';

/// domain [Chart.id]：`(song_id, type, difficulty)` 用 U+001F 接起來
/// （曲名可能有任何可見字元，這個控制字元不會出現在曲名裡）。
String chartKey(String songId, String type, String difficulty) =>
    '$songId\u001f$type\u001f$difficulty';

/// 譜面類型代碼（[ChartTypeCode]）→ [ChartType]；認不得的是 null。
ChartType? chartTypeOf(String code) => switch (code) {
  ChartTypeCode.dx => ChartType.dx,
  ChartTypeCode.utage => ChartType.utage,
  ChartTypeCode.std => ChartType.std,
  _ => null,
};

/// 難度代碼（[DifficultyCode]）→ [Difficulty]；認不得的是 null。
Difficulty? difficultyOf(String code) => switch (code) {
  DifficultyCode.basic => Difficulty.basic,
  DifficultyCode.advanced => Difficulty.advanced,
  DifficultyCode.expert => Difficulty.expert,
  DifficultyCode.master => Difficulty.master,
  DifficultyCode.utage => Difficulty.utage,
  DifficultyCode.remaster => Difficulty.reMaster,
  _ => null,
};

/// `best_records.fc`／`plays.fc` → [ComboMark]。代碼照 `tables.dart` 的說明
/// （`fc`／`fcp`／`ap`／`app`，T14 照官方圖示確認），認不得的當作沒有。
ComboMark comboOf(String? fc) => switch (fc) {
  'fc' => ComboMark.fc,
  'fcp' => ComboMark.fcPlus,
  'ap' => ComboMark.ap,
  'app' => ComboMark.apPlus,
  _ => ComboMark.none,
};

/// `best_records.fs` → [SyncMark]。代碼照 `tables.dart` 的說明
/// （`sync`／`fs`／`fsp`／`fdx`／`fdxp`），認不得的當作沒有。
SyncMark syncOf(String? fs) => switch (fs) {
  'sync' => SyncMark.sync,
  'fs' => SyncMark.fs,
  'fsp' => SyncMark.fsPlus,
  'fdx' => SyncMark.fdx,
  'fdxp' => SyncMark.fdxPlus,
  _ => SyncMark.none,
};

/// 某地區看到的譜面 → [Chart]（等級、定數、新曲旗標都依地區）。
/// 類型或難度認不得（資料壞掉）時是 null。
Chart? chartOfRegion(
  RegionChart rc, {
  Map<int, String> versionNames = const {},
}) {
  final type = chartTypeOf(rc.chart.type);
  final difficulty = difficultyOf(rc.chart.difficulty);
  if (type == null || difficulty == null) return null;
  return Chart(
    id: chartKey(rc.chart.songId, rc.chart.type, rc.chart.difficulty),
    songId: rc.chart.songId,
    title: rc.song.title,
    isBuddy: rc.song.isUtage && (rc.song.comment?.contains('バディ') ?? false),
    type: type,
    difficulty: difficulty,
    constant: rc.constant,
    level: rc.level,
    isNew: rc.isNew,
    imageName: rc.song.imageName,
    notes: switch (rc.chart.notes) {
      final notes? => [for (final n in notes.split(',')) int.parse(n)],
      null => null,
    },
    version: switch (rc.versionId) {
      final id? when versionNames.containsKey(id) => (
        id: id,
        name: versionNames[id]!,
      ),
      _ => null,
    },
  );
}

/// 最佳成績 → [BestRecord]。未對應、或目錄裡找不到譜面的是 null
/// （不知道定數，不能算 rating）。
BestRecord? bestRecordOf(BestRecordWithChart row, NetRegion region) {
  final rc = row.forRegion(region);
  if (rc == null) return null;
  final chart = chartOfRegion(rc);
  if (chart == null) return null;
  return BestRecord(
    chart: chart,
    achievement: row.record.achievement / 10000,
    combo: comboOf(row.record.fc),
    sync: syncOf(row.record.fs),
    dxScore: row.record.dxScore,
    dxScoreMax: row.record.dxScoreMax,
  );
}

/// 一首歌和它的譜面 → [SongInfo]。類型或難度認不得的譜面不列。
SongInfo songInfoOf(SongWithCharts s) => SongInfo(
  id: s.song.id,
  title: s.song.title,
  artist: s.song.artist,
  category: s.song.category,
  bpm: s.song.bpm,
  imageName: s.song.imageName,
  charts: [
    for (final rc in s.charts)
      if (chartOfRegion(rc, versionNames: s.versionNames) case final chart?)
        SongChart(
          chart: chart,
          isListed: rc.available && !rc.chart.removed,
          versionName: chart.version?.name,
        ),
  ],
);

/// 遊玩紀錄 → [Play]。[charts] 是 [chartKey] → 譜面（目前地區的目錄）。
///
/// 對不到目錄的紀錄還是要顯示：用原始曲名、等級組一個沒有定數的 [Chart]
/// （id 以 `raw:` 開頭，不會和目錄的撞）。歌曲對得到、只是這個譜面不在 [charts]
/// 裡（例如已經下架）時還是有 `songId`。類型或難度認不得的沒有 [Chart]，
/// 但還是一次遊玩，不能丟掉。
Play playOf(DbPlay p, Map<String, Chart> charts, {DbSong? song}) {
  final known = p.songId == null
      ? null
      : charts[chartKey(p.songId!, p.type, p.difficulty)];
  var chart = known;
  if (chart == null) {
    final type = chartTypeOf(p.type);
    final difficulty = difficultyOf(p.difficulty);
    if (type != null && difficulty != null) {
      chart = Chart(
        id: 'raw:${chartKey(p.rawTitle, p.type, p.difficulty)}',
        songId: p.songId,
        title: p.rawTitle,
        isBuddy:
            song?.isUtage == true && (song?.comment?.contains('バディ') ?? false),
        type: type,
        difficulty: difficulty,
        constant: p.constantAtPlay,
        level: p.rawLevel,
        isNew: false,
      );
    }
  }
  return Play(
    id: p.id,
    playedAt: p.playedAt,
    track: p.track,
    chart: chart,
    title: chart?.title ?? p.rawTitle,
    songId: p.songId,
    imageName:
        chart?.imageName ?? song?.imageName ?? catalogImageName(p.rawImageName),
    achievement: p.achievement / 10000,
    isNewBest: p.isNewBest,
    dxScore: p.dxScore,
    dxScoreMax: p.dxScoreMax,
    fc: comboOf(p.fc),
    fs: syncOf(p.fs),
  );
}

Player playerOf(DbPlayerProfile p) => Player(
  name: p.name,
  title: p.title,
  officialRating: p.officialRating,
  fetchedAt: p.fetchedAt,
);

RatingSnapshot ratingSnapshotOf(DbRatingSnapshot s) => RatingSnapshot(
  takenAt: s.takenAt,
  total: s.total,
  newTotal: s.newTotal,
  oldTotal: s.oldTotal,
  officialRating: s.officialRating,
  catalogDataVersion: s.catalogDataVersion,
);
