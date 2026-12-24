// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'play_stats_dao.dart';

// ignore_for_file: type=lint
mixin _$PlayStatsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ChartPlayStatsTable get chartPlayStats => attachedDatabase.chartPlayStats;
  $MusicDetailPagesTable get musicDetailPages =>
      attachedDatabase.musicDetailPages;
  $BestRecordsTable get bestRecords => attachedDatabase.bestRecords;
  $PlaysTable get plays => attachedDatabase.plays;
  PlayStatsDaoManager get managers => PlayStatsDaoManager(this);
}

class PlayStatsDaoManager {
  final _$PlayStatsDaoMixin _db;
  PlayStatsDaoManager(this._db);
  $$ChartPlayStatsTableTableManager get chartPlayStats =>
      $$ChartPlayStatsTableTableManager(
        _db.attachedDatabase,
        _db.chartPlayStats,
      );
  $$MusicDetailPagesTableTableManager get musicDetailPages =>
      $$MusicDetailPagesTableTableManager(
        _db.attachedDatabase,
        _db.musicDetailPages,
      );
  $$BestRecordsTableTableManager get bestRecords =>
      $$BestRecordsTableTableManager(_db.attachedDatabase, _db.bestRecords);
  $$PlaysTableTableManager get plays =>
      $$PlaysTableTableManager(_db.attachedDatabase, _db.plays);
}
