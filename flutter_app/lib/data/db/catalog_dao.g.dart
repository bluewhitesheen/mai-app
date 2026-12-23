// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catalog_dao.dart';

// ignore_for_file: type=lint
mixin _$CatalogDaoMixin on DatabaseAccessor<AppDatabase> {
  $SongsTable get songs => attachedDatabase.songs;
  $ChartsTable get charts => attachedDatabase.charts;
  $VersionsTable get versions => attachedDatabase.versions;
  $CatalogMetaTable get catalogMeta => attachedDatabase.catalogMeta;
  CatalogDaoManager get managers => CatalogDaoManager(this);
}

class CatalogDaoManager {
  final _$CatalogDaoMixin _db;
  CatalogDaoManager(this._db);
  $$SongsTableTableManager get songs =>
      $$SongsTableTableManager(_db.attachedDatabase, _db.songs);
  $$ChartsTableTableManager get charts =>
      $$ChartsTableTableManager(_db.attachedDatabase, _db.charts);
  $$VersionsTableTableManager get versions =>
      $$VersionsTableTableManager(_db.attachedDatabase, _db.versions);
  $$CatalogMetaTableTableManager get catalogMeta =>
      $$CatalogMetaTableTableManager(_db.attachedDatabase, _db.catalogMeta);
}
