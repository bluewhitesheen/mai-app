// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'records_dao.dart';

// ignore_for_file: type=lint
mixin _$RecordsDaoMixin on DatabaseAccessor<AppDatabase> {
  $BestRecordsTable get bestRecords => attachedDatabase.bestRecords;
  $PlaysTable get plays => attachedDatabase.plays;
  $PlayDetailsTable get playDetails => attachedDatabase.playDetails;
  $RatingSnapshotsTable get ratingSnapshots => attachedDatabase.ratingSnapshots;
  $SongsTable get songs => attachedDatabase.songs;
  $ChartsTable get charts => attachedDatabase.charts;
  RecordsDaoManager get managers => RecordsDaoManager(this);
}

class RecordsDaoManager {
  final _$RecordsDaoMixin _db;
  RecordsDaoManager(this._db);
  $$BestRecordsTableTableManager get bestRecords =>
      $$BestRecordsTableTableManager(_db.attachedDatabase, _db.bestRecords);
  $$PlaysTableTableManager get plays =>
      $$PlaysTableTableManager(_db.attachedDatabase, _db.plays);
  $$PlayDetailsTableTableManager get playDetails =>
      $$PlayDetailsTableTableManager(_db.attachedDatabase, _db.playDetails);
  $$RatingSnapshotsTableTableManager get ratingSnapshots =>
      $$RatingSnapshotsTableTableManager(
        _db.attachedDatabase,
        _db.ratingSnapshots,
      );
  $$SongsTableTableManager get songs =>
      $$SongsTableTableManager(_db.attachedDatabase, _db.songs);
  $$ChartsTableTableManager get charts =>
      $$ChartsTableTableManager(_db.attachedDatabase, _db.charts);
}
