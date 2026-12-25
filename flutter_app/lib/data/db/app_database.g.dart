// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SongsTable extends Songs with TableInfo<$SongsTable, DbSong> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SongsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bpmMeta = const VerificationMeta('bpm');
  @override
  late final GeneratedColumn<int> bpm = GeneratedColumn<int>(
    'bpm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageNameMeta = const VerificationMeta(
    'imageName',
  );
  @override
  late final GeneratedColumn<String> imageName = GeneratedColumn<String>(
    'image_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionIdMeta = const VerificationMeta(
    'versionId',
  );
  @override
  late final GeneratedColumn<int> versionId = GeneratedColumn<int>(
    'version_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _releaseDateMeta = const VerificationMeta(
    'releaseDate',
  );
  @override
  late final GeneratedColumn<String> releaseDate = GeneratedColumn<String>(
    'release_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isLockedMeta = const VerificationMeta(
    'isLocked',
  );
  @override
  late final GeneratedColumn<bool> isLocked = GeneratedColumn<bool>(
    'is_locked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_locked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isUtageMeta = const VerificationMeta(
    'isUtage',
  );
  @override
  late final GeneratedColumn<bool> isUtage = GeneratedColumn<bool>(
    'is_utage',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_utage" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _removedMeta = const VerificationMeta(
    'removed',
  );
  @override
  late final GeneratedColumn<bool> removed = GeneratedColumn<bool>(
    'removed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("removed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    artist,
    category,
    bpm,
    imageName,
    versionId,
    releaseDate,
    isLocked,
    isUtage,
    comment,
    removed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'songs';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbSong> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    } else if (isInserting) {
      context.missing(_artistMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('bpm')) {
      context.handle(
        _bpmMeta,
        bpm.isAcceptableOrUnknown(data['bpm']!, _bpmMeta),
      );
    }
    if (data.containsKey('image_name')) {
      context.handle(
        _imageNameMeta,
        imageName.isAcceptableOrUnknown(data['image_name']!, _imageNameMeta),
      );
    } else if (isInserting) {
      context.missing(_imageNameMeta);
    }
    if (data.containsKey('version_id')) {
      context.handle(
        _versionIdMeta,
        versionId.isAcceptableOrUnknown(data['version_id']!, _versionIdMeta),
      );
    }
    if (data.containsKey('release_date')) {
      context.handle(
        _releaseDateMeta,
        releaseDate.isAcceptableOrUnknown(
          data['release_date']!,
          _releaseDateMeta,
        ),
      );
    }
    if (data.containsKey('is_locked')) {
      context.handle(
        _isLockedMeta,
        isLocked.isAcceptableOrUnknown(data['is_locked']!, _isLockedMeta),
      );
    }
    if (data.containsKey('is_utage')) {
      context.handle(
        _isUtageMeta,
        isUtage.isAcceptableOrUnknown(data['is_utage']!, _isUtageMeta),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('removed')) {
      context.handle(
        _removedMeta,
        removed.isAcceptableOrUnknown(data['removed']!, _removedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbSong map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbSong(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      bpm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bpm'],
      ),
      imageName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_name'],
      )!,
      versionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_id'],
      ),
      releaseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}release_date'],
      ),
      isLocked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_locked'],
      )!,
      isUtage: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_utage'],
      )!,
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      removed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}removed'],
      )!,
    );
  }

  @override
  $SongsTable createAlias(String alias) {
    return $SongsTable(attachedDatabase, alias);
  }
}

class DbSong extends DataClass implements Insertable<DbSong> {
  /// 發佈端產生的穩定 id：曲名；同名時最舊的那首用曲名、其他的用 `曲名（類別）`
  /// （例如 `Link` 和 `Link（niconico＆ボーカロイド）`）
  final String id;

  /// 官方標題，原樣保留（不 trim）。不設 unique：`Link` 有兩首
  final String title;
  final String artist;

  /// 日文類別名稱
  final String category;
  final int? bpm;

  /// 封面檔名（sha256 + `.png`），一般歌曲不重複
  final String imageName;

  /// 歌曲的版本（`versions.id`）
  final int? versionId;
  final String? releaseDate;
  final bool isLocked;

  /// 宴的歌
  final bool isUtage;
  final String? comment;

  /// 新的目錄資料裡沒有這首歌。不刪掉，舊成績才找得到它
  final bool removed;
  const DbSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.category,
    this.bpm,
    required this.imageName,
    this.versionId,
    this.releaseDate,
    required this.isLocked,
    required this.isUtage,
    this.comment,
    required this.removed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || bpm != null) {
      map['bpm'] = Variable<int>(bpm);
    }
    map['image_name'] = Variable<String>(imageName);
    if (!nullToAbsent || versionId != null) {
      map['version_id'] = Variable<int>(versionId);
    }
    if (!nullToAbsent || releaseDate != null) {
      map['release_date'] = Variable<String>(releaseDate);
    }
    map['is_locked'] = Variable<bool>(isLocked);
    map['is_utage'] = Variable<bool>(isUtage);
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    map['removed'] = Variable<bool>(removed);
    return map;
  }

  SongsCompanion toCompanion(bool nullToAbsent) {
    return SongsCompanion(
      id: Value(id),
      title: Value(title),
      artist: Value(artist),
      category: Value(category),
      bpm: bpm == null && nullToAbsent ? const Value.absent() : Value(bpm),
      imageName: Value(imageName),
      versionId: versionId == null && nullToAbsent
          ? const Value.absent()
          : Value(versionId),
      releaseDate: releaseDate == null && nullToAbsent
          ? const Value.absent()
          : Value(releaseDate),
      isLocked: Value(isLocked),
      isUtage: Value(isUtage),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      removed: Value(removed),
    );
  }

  factory DbSong.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbSong(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      category: serializer.fromJson<String>(json['category']),
      bpm: serializer.fromJson<int?>(json['bpm']),
      imageName: serializer.fromJson<String>(json['imageName']),
      versionId: serializer.fromJson<int?>(json['versionId']),
      releaseDate: serializer.fromJson<String?>(json['releaseDate']),
      isLocked: serializer.fromJson<bool>(json['isLocked']),
      isUtage: serializer.fromJson<bool>(json['isUtage']),
      comment: serializer.fromJson<String?>(json['comment']),
      removed: serializer.fromJson<bool>(json['removed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'category': serializer.toJson<String>(category),
      'bpm': serializer.toJson<int?>(bpm),
      'imageName': serializer.toJson<String>(imageName),
      'versionId': serializer.toJson<int?>(versionId),
      'releaseDate': serializer.toJson<String?>(releaseDate),
      'isLocked': serializer.toJson<bool>(isLocked),
      'isUtage': serializer.toJson<bool>(isUtage),
      'comment': serializer.toJson<String?>(comment),
      'removed': serializer.toJson<bool>(removed),
    };
  }

  DbSong copyWith({
    String? id,
    String? title,
    String? artist,
    String? category,
    Value<int?> bpm = const Value.absent(),
    String? imageName,
    Value<int?> versionId = const Value.absent(),
    Value<String?> releaseDate = const Value.absent(),
    bool? isLocked,
    bool? isUtage,
    Value<String?> comment = const Value.absent(),
    bool? removed,
  }) => DbSong(
    id: id ?? this.id,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    category: category ?? this.category,
    bpm: bpm.present ? bpm.value : this.bpm,
    imageName: imageName ?? this.imageName,
    versionId: versionId.present ? versionId.value : this.versionId,
    releaseDate: releaseDate.present ? releaseDate.value : this.releaseDate,
    isLocked: isLocked ?? this.isLocked,
    isUtage: isUtage ?? this.isUtage,
    comment: comment.present ? comment.value : this.comment,
    removed: removed ?? this.removed,
  );
  DbSong copyWithCompanion(SongsCompanion data) {
    return DbSong(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      category: data.category.present ? data.category.value : this.category,
      bpm: data.bpm.present ? data.bpm.value : this.bpm,
      imageName: data.imageName.present ? data.imageName.value : this.imageName,
      versionId: data.versionId.present ? data.versionId.value : this.versionId,
      releaseDate: data.releaseDate.present
          ? data.releaseDate.value
          : this.releaseDate,
      isLocked: data.isLocked.present ? data.isLocked.value : this.isLocked,
      isUtage: data.isUtage.present ? data.isUtage.value : this.isUtage,
      comment: data.comment.present ? data.comment.value : this.comment,
      removed: data.removed.present ? data.removed.value : this.removed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbSong(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('category: $category, ')
          ..write('bpm: $bpm, ')
          ..write('imageName: $imageName, ')
          ..write('versionId: $versionId, ')
          ..write('releaseDate: $releaseDate, ')
          ..write('isLocked: $isLocked, ')
          ..write('isUtage: $isUtage, ')
          ..write('comment: $comment, ')
          ..write('removed: $removed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    artist,
    category,
    bpm,
    imageName,
    versionId,
    releaseDate,
    isLocked,
    isUtage,
    comment,
    removed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbSong &&
          other.id == this.id &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.category == this.category &&
          other.bpm == this.bpm &&
          other.imageName == this.imageName &&
          other.versionId == this.versionId &&
          other.releaseDate == this.releaseDate &&
          other.isLocked == this.isLocked &&
          other.isUtage == this.isUtage &&
          other.comment == this.comment &&
          other.removed == this.removed);
}

class SongsCompanion extends UpdateCompanion<DbSong> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> artist;
  final Value<String> category;
  final Value<int?> bpm;
  final Value<String> imageName;
  final Value<int?> versionId;
  final Value<String?> releaseDate;
  final Value<bool> isLocked;
  final Value<bool> isUtage;
  final Value<String?> comment;
  final Value<bool> removed;
  final Value<int> rowid;
  const SongsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.category = const Value.absent(),
    this.bpm = const Value.absent(),
    this.imageName = const Value.absent(),
    this.versionId = const Value.absent(),
    this.releaseDate = const Value.absent(),
    this.isLocked = const Value.absent(),
    this.isUtage = const Value.absent(),
    this.comment = const Value.absent(),
    this.removed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SongsCompanion.insert({
    required String id,
    required String title,
    required String artist,
    required String category,
    this.bpm = const Value.absent(),
    required String imageName,
    this.versionId = const Value.absent(),
    this.releaseDate = const Value.absent(),
    this.isLocked = const Value.absent(),
    this.isUtage = const Value.absent(),
    this.comment = const Value.absent(),
    this.removed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       artist = Value(artist),
       category = Value(category),
       imageName = Value(imageName);
  static Insertable<DbSong> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? category,
    Expression<int>? bpm,
    Expression<String>? imageName,
    Expression<int>? versionId,
    Expression<String>? releaseDate,
    Expression<bool>? isLocked,
    Expression<bool>? isUtage,
    Expression<String>? comment,
    Expression<bool>? removed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (category != null) 'category': category,
      if (bpm != null) 'bpm': bpm,
      if (imageName != null) 'image_name': imageName,
      if (versionId != null) 'version_id': versionId,
      if (releaseDate != null) 'release_date': releaseDate,
      if (isLocked != null) 'is_locked': isLocked,
      if (isUtage != null) 'is_utage': isUtage,
      if (comment != null) 'comment': comment,
      if (removed != null) 'removed': removed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SongsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? artist,
    Value<String>? category,
    Value<int?>? bpm,
    Value<String>? imageName,
    Value<int?>? versionId,
    Value<String?>? releaseDate,
    Value<bool>? isLocked,
    Value<bool>? isUtage,
    Value<String?>? comment,
    Value<bool>? removed,
    Value<int>? rowid,
  }) {
    return SongsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      category: category ?? this.category,
      bpm: bpm ?? this.bpm,
      imageName: imageName ?? this.imageName,
      versionId: versionId ?? this.versionId,
      releaseDate: releaseDate ?? this.releaseDate,
      isLocked: isLocked ?? this.isLocked,
      isUtage: isUtage ?? this.isUtage,
      comment: comment ?? this.comment,
      removed: removed ?? this.removed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (bpm.present) {
      map['bpm'] = Variable<int>(bpm.value);
    }
    if (imageName.present) {
      map['image_name'] = Variable<String>(imageName.value);
    }
    if (versionId.present) {
      map['version_id'] = Variable<int>(versionId.value);
    }
    if (releaseDate.present) {
      map['release_date'] = Variable<String>(releaseDate.value);
    }
    if (isLocked.present) {
      map['is_locked'] = Variable<bool>(isLocked.value);
    }
    if (isUtage.present) {
      map['is_utage'] = Variable<bool>(isUtage.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (removed.present) {
      map['removed'] = Variable<bool>(removed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SongsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('category: $category, ')
          ..write('bpm: $bpm, ')
          ..write('imageName: $imageName, ')
          ..write('versionId: $versionId, ')
          ..write('releaseDate: $releaseDate, ')
          ..write('isLocked: $isLocked, ')
          ..write('isUtage: $isUtage, ')
          ..write('comment: $comment, ')
          ..write('removed: $removed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChartsTable extends Charts with TableInfo<$ChartsTable, DbChart> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChartsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _songIdMeta = const VerificationMeta('songId');
  @override
  late final GeneratedColumn<String> songId = GeneratedColumn<String>(
    'song_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<String> difficulty = GeneratedColumn<String>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelJpMeta = const VerificationMeta(
    'levelJp',
  );
  @override
  late final GeneratedColumn<String> levelJp = GeneratedColumn<String>(
    'level_jp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _constantJpMeta = const VerificationMeta(
    'constantJp',
  );
  @override
  late final GeneratedColumn<double> constantJp = GeneratedColumn<double>(
    'constant_jp',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionJpIdMeta = const VerificationMeta(
    'versionJpId',
  );
  @override
  late final GeneratedColumn<int> versionJpId = GeneratedColumn<int>(
    'version_jp_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _inJpMeta = const VerificationMeta('inJp');
  @override
  late final GeneratedColumn<bool> inJp = GeneratedColumn<bool>(
    'in_jp',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("in_jp" IN (0, 1))',
    ),
  );
  static const VerificationMeta _levelIntlMeta = const VerificationMeta(
    'levelIntl',
  );
  @override
  late final GeneratedColumn<String> levelIntl = GeneratedColumn<String>(
    'level_intl',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _constantIntlMeta = const VerificationMeta(
    'constantIntl',
  );
  @override
  late final GeneratedColumn<double> constantIntl = GeneratedColumn<double>(
    'constant_intl',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionIntlIdMeta = const VerificationMeta(
    'versionIntlId',
  );
  @override
  late final GeneratedColumn<int> versionIntlId = GeneratedColumn<int>(
    'version_intl_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _inIntlMeta = const VerificationMeta('inIntl');
  @override
  late final GeneratedColumn<bool> inIntl = GeneratedColumn<bool>(
    'in_intl',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("in_intl" IN (0, 1))',
    ),
  );
  static const VerificationMeta _isNewJpMeta = const VerificationMeta(
    'isNewJp',
  );
  @override
  late final GeneratedColumn<bool> isNewJp = GeneratedColumn<bool>(
    'is_new_jp',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_new_jp" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isNewIntlMeta = const VerificationMeta(
    'isNewIntl',
  );
  @override
  late final GeneratedColumn<bool> isNewIntl = GeneratedColumn<bool>(
    'is_new_intl',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_new_intl" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _removedMeta = const VerificationMeta(
    'removed',
  );
  @override
  late final GeneratedColumn<bool> removed = GeneratedColumn<bool>(
    'removed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("removed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    songId,
    type,
    difficulty,
    levelJp,
    constantJp,
    versionJpId,
    inJp,
    levelIntl,
    constantIntl,
    versionIntlId,
    inIntl,
    isNewJp,
    isNewIntl,
    notes,
    removed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'charts';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbChart> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('song_id')) {
      context.handle(
        _songIdMeta,
        songId.isAcceptableOrUnknown(data['song_id']!, _songIdMeta),
      );
    } else if (isInserting) {
      context.missing(_songIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    } else if (isInserting) {
      context.missing(_difficultyMeta);
    }
    if (data.containsKey('level_jp')) {
      context.handle(
        _levelJpMeta,
        levelJp.isAcceptableOrUnknown(data['level_jp']!, _levelJpMeta),
      );
    } else if (isInserting) {
      context.missing(_levelJpMeta);
    }
    if (data.containsKey('constant_jp')) {
      context.handle(
        _constantJpMeta,
        constantJp.isAcceptableOrUnknown(data['constant_jp']!, _constantJpMeta),
      );
    }
    if (data.containsKey('version_jp_id')) {
      context.handle(
        _versionJpIdMeta,
        versionJpId.isAcceptableOrUnknown(
          data['version_jp_id']!,
          _versionJpIdMeta,
        ),
      );
    }
    if (data.containsKey('in_jp')) {
      context.handle(
        _inJpMeta,
        inJp.isAcceptableOrUnknown(data['in_jp']!, _inJpMeta),
      );
    } else if (isInserting) {
      context.missing(_inJpMeta);
    }
    if (data.containsKey('level_intl')) {
      context.handle(
        _levelIntlMeta,
        levelIntl.isAcceptableOrUnknown(data['level_intl']!, _levelIntlMeta),
      );
    } else if (isInserting) {
      context.missing(_levelIntlMeta);
    }
    if (data.containsKey('constant_intl')) {
      context.handle(
        _constantIntlMeta,
        constantIntl.isAcceptableOrUnknown(
          data['constant_intl']!,
          _constantIntlMeta,
        ),
      );
    }
    if (data.containsKey('version_intl_id')) {
      context.handle(
        _versionIntlIdMeta,
        versionIntlId.isAcceptableOrUnknown(
          data['version_intl_id']!,
          _versionIntlIdMeta,
        ),
      );
    }
    if (data.containsKey('in_intl')) {
      context.handle(
        _inIntlMeta,
        inIntl.isAcceptableOrUnknown(data['in_intl']!, _inIntlMeta),
      );
    } else if (isInserting) {
      context.missing(_inIntlMeta);
    }
    if (data.containsKey('is_new_jp')) {
      context.handle(
        _isNewJpMeta,
        isNewJp.isAcceptableOrUnknown(data['is_new_jp']!, _isNewJpMeta),
      );
    }
    if (data.containsKey('is_new_intl')) {
      context.handle(
        _isNewIntlMeta,
        isNewIntl.isAcceptableOrUnknown(data['is_new_intl']!, _isNewIntlMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('removed')) {
      context.handle(
        _removedMeta,
        removed.isAcceptableOrUnknown(data['removed']!, _removedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {songId, type, difficulty};
  @override
  DbChart map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbChart(
      songId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}difficulty'],
      )!,
      levelJp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level_jp'],
      )!,
      constantJp: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}constant_jp'],
      ),
      versionJpId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_jp_id'],
      ),
      inJp: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}in_jp'],
      )!,
      levelIntl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level_intl'],
      )!,
      constantIntl: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}constant_intl'],
      ),
      versionIntlId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version_intl_id'],
      ),
      inIntl: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}in_intl'],
      )!,
      isNewJp: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_new_jp'],
      )!,
      isNewIntl: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_new_intl'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      removed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}removed'],
      )!,
    );
  }

  @override
  $ChartsTable createAlias(String alias) {
    return $ChartsTable(attachedDatabase, alias);
  }
}

class DbChart extends DataClass implements Insertable<DbChart> {
  final String songId;

  /// `dx`／`std`／`utage`
  final String type;

  /// `basic`…`remaster`／`utage`
  final String difficulty;

  /// 日版顯示等級，例如 `13+`
  final String levelJp;

  /// 日版定數；null 表示沒有真正的定數（上游只有等級）
  final double? constantJp;
  final int? versionJpId;
  final bool inJp;

  /// 國際版等級（發佈端已套用國際版覆寫，沒有覆寫就等於日版）
  final String levelIntl;
  final double? constantIntl;
  final int? versionIntlId;
  final bool inIntl;

  /// 新曲枠（B15），匯入時依各地區的目前版本算好
  final bool isNewJp;
  final bool isNewIntl;

  /// 物量 `tap,hold,slide,touch,break`，例如 `312,45,173,0,2`；沒有資料是 null
  final String? notes;

  /// 新的目錄資料裡沒有這個譜面
  final bool removed;
  const DbChart({
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.levelJp,
    this.constantJp,
    this.versionJpId,
    required this.inJp,
    required this.levelIntl,
    this.constantIntl,
    this.versionIntlId,
    required this.inIntl,
    required this.isNewJp,
    required this.isNewIntl,
    this.notes,
    required this.removed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['song_id'] = Variable<String>(songId);
    map['type'] = Variable<String>(type);
    map['difficulty'] = Variable<String>(difficulty);
    map['level_jp'] = Variable<String>(levelJp);
    if (!nullToAbsent || constantJp != null) {
      map['constant_jp'] = Variable<double>(constantJp);
    }
    if (!nullToAbsent || versionJpId != null) {
      map['version_jp_id'] = Variable<int>(versionJpId);
    }
    map['in_jp'] = Variable<bool>(inJp);
    map['level_intl'] = Variable<String>(levelIntl);
    if (!nullToAbsent || constantIntl != null) {
      map['constant_intl'] = Variable<double>(constantIntl);
    }
    if (!nullToAbsent || versionIntlId != null) {
      map['version_intl_id'] = Variable<int>(versionIntlId);
    }
    map['in_intl'] = Variable<bool>(inIntl);
    map['is_new_jp'] = Variable<bool>(isNewJp);
    map['is_new_intl'] = Variable<bool>(isNewIntl);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['removed'] = Variable<bool>(removed);
    return map;
  }

  ChartsCompanion toCompanion(bool nullToAbsent) {
    return ChartsCompanion(
      songId: Value(songId),
      type: Value(type),
      difficulty: Value(difficulty),
      levelJp: Value(levelJp),
      constantJp: constantJp == null && nullToAbsent
          ? const Value.absent()
          : Value(constantJp),
      versionJpId: versionJpId == null && nullToAbsent
          ? const Value.absent()
          : Value(versionJpId),
      inJp: Value(inJp),
      levelIntl: Value(levelIntl),
      constantIntl: constantIntl == null && nullToAbsent
          ? const Value.absent()
          : Value(constantIntl),
      versionIntlId: versionIntlId == null && nullToAbsent
          ? const Value.absent()
          : Value(versionIntlId),
      inIntl: Value(inIntl),
      isNewJp: Value(isNewJp),
      isNewIntl: Value(isNewIntl),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      removed: Value(removed),
    );
  }

  factory DbChart.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbChart(
      songId: serializer.fromJson<String>(json['songId']),
      type: serializer.fromJson<String>(json['type']),
      difficulty: serializer.fromJson<String>(json['difficulty']),
      levelJp: serializer.fromJson<String>(json['levelJp']),
      constantJp: serializer.fromJson<double?>(json['constantJp']),
      versionJpId: serializer.fromJson<int?>(json['versionJpId']),
      inJp: serializer.fromJson<bool>(json['inJp']),
      levelIntl: serializer.fromJson<String>(json['levelIntl']),
      constantIntl: serializer.fromJson<double?>(json['constantIntl']),
      versionIntlId: serializer.fromJson<int?>(json['versionIntlId']),
      inIntl: serializer.fromJson<bool>(json['inIntl']),
      isNewJp: serializer.fromJson<bool>(json['isNewJp']),
      isNewIntl: serializer.fromJson<bool>(json['isNewIntl']),
      notes: serializer.fromJson<String?>(json['notes']),
      removed: serializer.fromJson<bool>(json['removed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'songId': serializer.toJson<String>(songId),
      'type': serializer.toJson<String>(type),
      'difficulty': serializer.toJson<String>(difficulty),
      'levelJp': serializer.toJson<String>(levelJp),
      'constantJp': serializer.toJson<double?>(constantJp),
      'versionJpId': serializer.toJson<int?>(versionJpId),
      'inJp': serializer.toJson<bool>(inJp),
      'levelIntl': serializer.toJson<String>(levelIntl),
      'constantIntl': serializer.toJson<double?>(constantIntl),
      'versionIntlId': serializer.toJson<int?>(versionIntlId),
      'inIntl': serializer.toJson<bool>(inIntl),
      'isNewJp': serializer.toJson<bool>(isNewJp),
      'isNewIntl': serializer.toJson<bool>(isNewIntl),
      'notes': serializer.toJson<String?>(notes),
      'removed': serializer.toJson<bool>(removed),
    };
  }

  DbChart copyWith({
    String? songId,
    String? type,
    String? difficulty,
    String? levelJp,
    Value<double?> constantJp = const Value.absent(),
    Value<int?> versionJpId = const Value.absent(),
    bool? inJp,
    String? levelIntl,
    Value<double?> constantIntl = const Value.absent(),
    Value<int?> versionIntlId = const Value.absent(),
    bool? inIntl,
    bool? isNewJp,
    bool? isNewIntl,
    Value<String?> notes = const Value.absent(),
    bool? removed,
  }) => DbChart(
    songId: songId ?? this.songId,
    type: type ?? this.type,
    difficulty: difficulty ?? this.difficulty,
    levelJp: levelJp ?? this.levelJp,
    constantJp: constantJp.present ? constantJp.value : this.constantJp,
    versionJpId: versionJpId.present ? versionJpId.value : this.versionJpId,
    inJp: inJp ?? this.inJp,
    levelIntl: levelIntl ?? this.levelIntl,
    constantIntl: constantIntl.present ? constantIntl.value : this.constantIntl,
    versionIntlId: versionIntlId.present
        ? versionIntlId.value
        : this.versionIntlId,
    inIntl: inIntl ?? this.inIntl,
    isNewJp: isNewJp ?? this.isNewJp,
    isNewIntl: isNewIntl ?? this.isNewIntl,
    notes: notes.present ? notes.value : this.notes,
    removed: removed ?? this.removed,
  );
  DbChart copyWithCompanion(ChartsCompanion data) {
    return DbChart(
      songId: data.songId.present ? data.songId.value : this.songId,
      type: data.type.present ? data.type.value : this.type,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      levelJp: data.levelJp.present ? data.levelJp.value : this.levelJp,
      constantJp: data.constantJp.present
          ? data.constantJp.value
          : this.constantJp,
      versionJpId: data.versionJpId.present
          ? data.versionJpId.value
          : this.versionJpId,
      inJp: data.inJp.present ? data.inJp.value : this.inJp,
      levelIntl: data.levelIntl.present ? data.levelIntl.value : this.levelIntl,
      constantIntl: data.constantIntl.present
          ? data.constantIntl.value
          : this.constantIntl,
      versionIntlId: data.versionIntlId.present
          ? data.versionIntlId.value
          : this.versionIntlId,
      inIntl: data.inIntl.present ? data.inIntl.value : this.inIntl,
      isNewJp: data.isNewJp.present ? data.isNewJp.value : this.isNewJp,
      isNewIntl: data.isNewIntl.present ? data.isNewIntl.value : this.isNewIntl,
      notes: data.notes.present ? data.notes.value : this.notes,
      removed: data.removed.present ? data.removed.value : this.removed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbChart(')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('levelJp: $levelJp, ')
          ..write('constantJp: $constantJp, ')
          ..write('versionJpId: $versionJpId, ')
          ..write('inJp: $inJp, ')
          ..write('levelIntl: $levelIntl, ')
          ..write('constantIntl: $constantIntl, ')
          ..write('versionIntlId: $versionIntlId, ')
          ..write('inIntl: $inIntl, ')
          ..write('isNewJp: $isNewJp, ')
          ..write('isNewIntl: $isNewIntl, ')
          ..write('notes: $notes, ')
          ..write('removed: $removed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    songId,
    type,
    difficulty,
    levelJp,
    constantJp,
    versionJpId,
    inJp,
    levelIntl,
    constantIntl,
    versionIntlId,
    inIntl,
    isNewJp,
    isNewIntl,
    notes,
    removed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbChart &&
          other.songId == this.songId &&
          other.type == this.type &&
          other.difficulty == this.difficulty &&
          other.levelJp == this.levelJp &&
          other.constantJp == this.constantJp &&
          other.versionJpId == this.versionJpId &&
          other.inJp == this.inJp &&
          other.levelIntl == this.levelIntl &&
          other.constantIntl == this.constantIntl &&
          other.versionIntlId == this.versionIntlId &&
          other.inIntl == this.inIntl &&
          other.isNewJp == this.isNewJp &&
          other.isNewIntl == this.isNewIntl &&
          other.notes == this.notes &&
          other.removed == this.removed);
}

class ChartsCompanion extends UpdateCompanion<DbChart> {
  final Value<String> songId;
  final Value<String> type;
  final Value<String> difficulty;
  final Value<String> levelJp;
  final Value<double?> constantJp;
  final Value<int?> versionJpId;
  final Value<bool> inJp;
  final Value<String> levelIntl;
  final Value<double?> constantIntl;
  final Value<int?> versionIntlId;
  final Value<bool> inIntl;
  final Value<bool> isNewJp;
  final Value<bool> isNewIntl;
  final Value<String?> notes;
  final Value<bool> removed;
  final Value<int> rowid;
  const ChartsCompanion({
    this.songId = const Value.absent(),
    this.type = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.levelJp = const Value.absent(),
    this.constantJp = const Value.absent(),
    this.versionJpId = const Value.absent(),
    this.inJp = const Value.absent(),
    this.levelIntl = const Value.absent(),
    this.constantIntl = const Value.absent(),
    this.versionIntlId = const Value.absent(),
    this.inIntl = const Value.absent(),
    this.isNewJp = const Value.absent(),
    this.isNewIntl = const Value.absent(),
    this.notes = const Value.absent(),
    this.removed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChartsCompanion.insert({
    required String songId,
    required String type,
    required String difficulty,
    required String levelJp,
    this.constantJp = const Value.absent(),
    this.versionJpId = const Value.absent(),
    required bool inJp,
    required String levelIntl,
    this.constantIntl = const Value.absent(),
    this.versionIntlId = const Value.absent(),
    required bool inIntl,
    this.isNewJp = const Value.absent(),
    this.isNewIntl = const Value.absent(),
    this.notes = const Value.absent(),
    this.removed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : songId = Value(songId),
       type = Value(type),
       difficulty = Value(difficulty),
       levelJp = Value(levelJp),
       inJp = Value(inJp),
       levelIntl = Value(levelIntl),
       inIntl = Value(inIntl);
  static Insertable<DbChart> custom({
    Expression<String>? songId,
    Expression<String>? type,
    Expression<String>? difficulty,
    Expression<String>? levelJp,
    Expression<double>? constantJp,
    Expression<int>? versionJpId,
    Expression<bool>? inJp,
    Expression<String>? levelIntl,
    Expression<double>? constantIntl,
    Expression<int>? versionIntlId,
    Expression<bool>? inIntl,
    Expression<bool>? isNewJp,
    Expression<bool>? isNewIntl,
    Expression<String>? notes,
    Expression<bool>? removed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (songId != null) 'song_id': songId,
      if (type != null) 'type': type,
      if (difficulty != null) 'difficulty': difficulty,
      if (levelJp != null) 'level_jp': levelJp,
      if (constantJp != null) 'constant_jp': constantJp,
      if (versionJpId != null) 'version_jp_id': versionJpId,
      if (inJp != null) 'in_jp': inJp,
      if (levelIntl != null) 'level_intl': levelIntl,
      if (constantIntl != null) 'constant_intl': constantIntl,
      if (versionIntlId != null) 'version_intl_id': versionIntlId,
      if (inIntl != null) 'in_intl': inIntl,
      if (isNewJp != null) 'is_new_jp': isNewJp,
      if (isNewIntl != null) 'is_new_intl': isNewIntl,
      if (notes != null) 'notes': notes,
      if (removed != null) 'removed': removed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChartsCompanion copyWith({
    Value<String>? songId,
    Value<String>? type,
    Value<String>? difficulty,
    Value<String>? levelJp,
    Value<double?>? constantJp,
    Value<int?>? versionJpId,
    Value<bool>? inJp,
    Value<String>? levelIntl,
    Value<double?>? constantIntl,
    Value<int?>? versionIntlId,
    Value<bool>? inIntl,
    Value<bool>? isNewJp,
    Value<bool>? isNewIntl,
    Value<String?>? notes,
    Value<bool>? removed,
    Value<int>? rowid,
  }) {
    return ChartsCompanion(
      songId: songId ?? this.songId,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      levelJp: levelJp ?? this.levelJp,
      constantJp: constantJp ?? this.constantJp,
      versionJpId: versionJpId ?? this.versionJpId,
      inJp: inJp ?? this.inJp,
      levelIntl: levelIntl ?? this.levelIntl,
      constantIntl: constantIntl ?? this.constantIntl,
      versionIntlId: versionIntlId ?? this.versionIntlId,
      inIntl: inIntl ?? this.inIntl,
      isNewJp: isNewJp ?? this.isNewJp,
      isNewIntl: isNewIntl ?? this.isNewIntl,
      notes: notes ?? this.notes,
      removed: removed ?? this.removed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (songId.present) {
      map['song_id'] = Variable<String>(songId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<String>(difficulty.value);
    }
    if (levelJp.present) {
      map['level_jp'] = Variable<String>(levelJp.value);
    }
    if (constantJp.present) {
      map['constant_jp'] = Variable<double>(constantJp.value);
    }
    if (versionJpId.present) {
      map['version_jp_id'] = Variable<int>(versionJpId.value);
    }
    if (inJp.present) {
      map['in_jp'] = Variable<bool>(inJp.value);
    }
    if (levelIntl.present) {
      map['level_intl'] = Variable<String>(levelIntl.value);
    }
    if (constantIntl.present) {
      map['constant_intl'] = Variable<double>(constantIntl.value);
    }
    if (versionIntlId.present) {
      map['version_intl_id'] = Variable<int>(versionIntlId.value);
    }
    if (inIntl.present) {
      map['in_intl'] = Variable<bool>(inIntl.value);
    }
    if (isNewJp.present) {
      map['is_new_jp'] = Variable<bool>(isNewJp.value);
    }
    if (isNewIntl.present) {
      map['is_new_intl'] = Variable<bool>(isNewIntl.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (removed.present) {
      map['removed'] = Variable<bool>(removed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChartsCompanion(')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('levelJp: $levelJp, ')
          ..write('constantJp: $constantJp, ')
          ..write('versionJpId: $versionJpId, ')
          ..write('inJp: $inJp, ')
          ..write('levelIntl: $levelIntl, ')
          ..write('constantIntl: $constantIntl, ')
          ..write('versionIntlId: $versionIntlId, ')
          ..write('inIntl: $inIntl, ')
          ..write('isNewJp: $isNewJp, ')
          ..write('isNewIntl: $isNewIntl, ')
          ..write('notes: $notes, ')
          ..write('removed: $removed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VersionsTable extends Versions
    with TableInfo<$VersionsTable, DbVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _abbrMeta = const VerificationMeta('abbr');
  @override
  late final GeneratedColumn<String> abbr = GeneratedColumn<String>(
    'abbr',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _releaseDateMeta = const VerificationMeta(
    'releaseDate',
  );
  @override
  late final GeneratedColumn<String> releaseDate = GeneratedColumn<String>(
    'release_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, abbr, releaseDate];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('abbr')) {
      context.handle(
        _abbrMeta,
        abbr.isAcceptableOrUnknown(data['abbr']!, _abbrMeta),
      );
    }
    if (data.containsKey('release_date')) {
      context.handle(
        _releaseDateMeta,
        releaseDate.isAcceptableOrUnknown(
          data['release_date']!,
          _releaseDateMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbVersion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      abbr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}abbr'],
      ),
      releaseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}release_date'],
      ),
    );
  }

  @override
  $VersionsTable createAlias(String alias) {
    return $VersionsTable(attachedDatabase, alias);
  }
}

class DbVersion extends DataClass implements Insertable<DbVersion> {
  /// 在 `versions` 陣列裡的位置（0 起算），越大越新
  final int id;
  final String name;
  final String? abbr;
  final String? releaseDate;
  const DbVersion({
    required this.id,
    required this.name,
    this.abbr,
    this.releaseDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || abbr != null) {
      map['abbr'] = Variable<String>(abbr);
    }
    if (!nullToAbsent || releaseDate != null) {
      map['release_date'] = Variable<String>(releaseDate);
    }
    return map;
  }

  VersionsCompanion toCompanion(bool nullToAbsent) {
    return VersionsCompanion(
      id: Value(id),
      name: Value(name),
      abbr: abbr == null && nullToAbsent ? const Value.absent() : Value(abbr),
      releaseDate: releaseDate == null && nullToAbsent
          ? const Value.absent()
          : Value(releaseDate),
    );
  }

  factory DbVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbVersion(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      abbr: serializer.fromJson<String?>(json['abbr']),
      releaseDate: serializer.fromJson<String?>(json['releaseDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'abbr': serializer.toJson<String?>(abbr),
      'releaseDate': serializer.toJson<String?>(releaseDate),
    };
  }

  DbVersion copyWith({
    int? id,
    String? name,
    Value<String?> abbr = const Value.absent(),
    Value<String?> releaseDate = const Value.absent(),
  }) => DbVersion(
    id: id ?? this.id,
    name: name ?? this.name,
    abbr: abbr.present ? abbr.value : this.abbr,
    releaseDate: releaseDate.present ? releaseDate.value : this.releaseDate,
  );
  DbVersion copyWithCompanion(VersionsCompanion data) {
    return DbVersion(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      abbr: data.abbr.present ? data.abbr.value : this.abbr,
      releaseDate: data.releaseDate.present
          ? data.releaseDate.value
          : this.releaseDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbVersion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('releaseDate: $releaseDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, abbr, releaseDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbVersion &&
          other.id == this.id &&
          other.name == this.name &&
          other.abbr == this.abbr &&
          other.releaseDate == this.releaseDate);
}

class VersionsCompanion extends UpdateCompanion<DbVersion> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> abbr;
  final Value<String?> releaseDate;
  const VersionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.abbr = const Value.absent(),
    this.releaseDate = const Value.absent(),
  });
  VersionsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.abbr = const Value.absent(),
    this.releaseDate = const Value.absent(),
  }) : name = Value(name);
  static Insertable<DbVersion> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? abbr,
    Expression<String>? releaseDate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (abbr != null) 'abbr': abbr,
      if (releaseDate != null) 'release_date': releaseDate,
    });
  }

  VersionsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? abbr,
    Value<String?>? releaseDate,
  }) {
    return VersionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      abbr: abbr ?? this.abbr,
      releaseDate: releaseDate ?? this.releaseDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (abbr.present) {
      map['abbr'] = Variable<String>(abbr.value);
    }
    if (releaseDate.present) {
      map['release_date'] = Variable<String>(releaseDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VersionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('abbr: $abbr, ')
          ..write('releaseDate: $releaseDate')
          ..write(')'))
        .toString();
  }
}

class $CatalogMetaTable extends CatalogMeta
    with TableInfo<$CatalogMetaTable, DbCatalogMeta> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatalogMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => id.equals(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dataVersionMeta = const VerificationMeta(
    'dataVersion',
  );
  @override
  late final GeneratedColumn<String> dataVersion = GeneratedColumn<String>(
    'data_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formatVersionMeta = const VerificationMeta(
    'formatVersion',
  );
  @override
  late final GeneratedColumn<int> formatVersion = GeneratedColumn<int>(
    'format_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceDateMeta = const VerificationMeta(
    'sourceDate',
  );
  @override
  late final GeneratedColumn<String> sourceDate = GeneratedColumn<String>(
    'source_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songCountMeta = const VerificationMeta(
    'songCount',
  );
  @override
  late final GeneratedColumn<int> songCount = GeneratedColumn<int>(
    'song_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chartCountMeta = const VerificationMeta(
    'chartCount',
  );
  @override
  late final GeneratedColumn<int> chartCount = GeneratedColumn<int>(
    'chart_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentVersionJpIdMeta =
      const VerificationMeta('currentVersionJpId');
  @override
  late final GeneratedColumn<int> currentVersionJpId = GeneratedColumn<int>(
    'current_version_jp_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentVersionIntlIdMeta =
      const VerificationMeta('currentVersionIntlId');
  @override
  late final GeneratedColumn<int> currentVersionIntlId = GeneratedColumn<int>(
    'current_version_intl_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dataVersion,
    formatVersion,
    sourceDate,
    source,
    importedAt,
    songCount,
    chartCount,
    currentVersionJpId,
    currentVersionIntlId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catalog_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbCatalogMeta> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('data_version')) {
      context.handle(
        _dataVersionMeta,
        dataVersion.isAcceptableOrUnknown(
          data['data_version']!,
          _dataVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dataVersionMeta);
    }
    if (data.containsKey('format_version')) {
      context.handle(
        _formatVersionMeta,
        formatVersion.isAcceptableOrUnknown(
          data['format_version']!,
          _formatVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_formatVersionMeta);
    }
    if (data.containsKey('source_date')) {
      context.handle(
        _sourceDateMeta,
        sourceDate.isAcceptableOrUnknown(data['source_date']!, _sourceDateMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('song_count')) {
      context.handle(
        _songCountMeta,
        songCount.isAcceptableOrUnknown(data['song_count']!, _songCountMeta),
      );
    } else if (isInserting) {
      context.missing(_songCountMeta);
    }
    if (data.containsKey('chart_count')) {
      context.handle(
        _chartCountMeta,
        chartCount.isAcceptableOrUnknown(data['chart_count']!, _chartCountMeta),
      );
    } else if (isInserting) {
      context.missing(_chartCountMeta);
    }
    if (data.containsKey('current_version_jp_id')) {
      context.handle(
        _currentVersionJpIdMeta,
        currentVersionJpId.isAcceptableOrUnknown(
          data['current_version_jp_id']!,
          _currentVersionJpIdMeta,
        ),
      );
    }
    if (data.containsKey('current_version_intl_id')) {
      context.handle(
        _currentVersionIntlIdMeta,
        currentVersionIntlId.isAcceptableOrUnknown(
          data['current_version_intl_id']!,
          _currentVersionIntlIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbCatalogMeta map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbCatalogMeta(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      dataVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data_version'],
      )!,
      formatVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}format_version'],
      )!,
      sourceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_date'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
      songCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}song_count'],
      )!,
      chartCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chart_count'],
      )!,
      currentVersionJpId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_version_jp_id'],
      ),
      currentVersionIntlId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_version_intl_id'],
      ),
    );
  }

  @override
  $CatalogMetaTable createAlias(String alias) {
    return $CatalogMetaTable(attachedDatabase, alias);
  }
}

class DbCatalogMeta extends DataClass implements Insertable<DbCatalogMeta> {
  final int id;

  /// 資料版本（精簡格式的 `dataVersion`，例如 `2026-12-11+0123456789ab`）。
  /// 只比對一不一樣，不比大小
  final String dataVersion;

  /// 精簡格式的 `formatVersion`
  final int formatVersion;

  /// 上游資料日期（精簡格式的 `sourceDate`），給設定頁顯示
  final String? sourceDate;

  /// 歌曲資料來源，固定為 `bundled`（內建在 app）
  final String source;
  final DateTime importedAt;
  final int songCount;
  final int chartCount;
  final int? currentVersionJpId;
  final int? currentVersionIntlId;
  const DbCatalogMeta({
    required this.id,
    required this.dataVersion,
    required this.formatVersion,
    this.sourceDate,
    required this.source,
    required this.importedAt,
    required this.songCount,
    required this.chartCount,
    this.currentVersionJpId,
    this.currentVersionIntlId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['data_version'] = Variable<String>(dataVersion);
    map['format_version'] = Variable<int>(formatVersion);
    if (!nullToAbsent || sourceDate != null) {
      map['source_date'] = Variable<String>(sourceDate);
    }
    map['source'] = Variable<String>(source);
    map['imported_at'] = Variable<DateTime>(importedAt);
    map['song_count'] = Variable<int>(songCount);
    map['chart_count'] = Variable<int>(chartCount);
    if (!nullToAbsent || currentVersionJpId != null) {
      map['current_version_jp_id'] = Variable<int>(currentVersionJpId);
    }
    if (!nullToAbsent || currentVersionIntlId != null) {
      map['current_version_intl_id'] = Variable<int>(currentVersionIntlId);
    }
    return map;
  }

  CatalogMetaCompanion toCompanion(bool nullToAbsent) {
    return CatalogMetaCompanion(
      id: Value(id),
      dataVersion: Value(dataVersion),
      formatVersion: Value(formatVersion),
      sourceDate: sourceDate == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceDate),
      source: Value(source),
      importedAt: Value(importedAt),
      songCount: Value(songCount),
      chartCount: Value(chartCount),
      currentVersionJpId: currentVersionJpId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentVersionJpId),
      currentVersionIntlId: currentVersionIntlId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentVersionIntlId),
    );
  }

  factory DbCatalogMeta.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbCatalogMeta(
      id: serializer.fromJson<int>(json['id']),
      dataVersion: serializer.fromJson<String>(json['dataVersion']),
      formatVersion: serializer.fromJson<int>(json['formatVersion']),
      sourceDate: serializer.fromJson<String?>(json['sourceDate']),
      source: serializer.fromJson<String>(json['source']),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
      songCount: serializer.fromJson<int>(json['songCount']),
      chartCount: serializer.fromJson<int>(json['chartCount']),
      currentVersionJpId: serializer.fromJson<int?>(json['currentVersionJpId']),
      currentVersionIntlId: serializer.fromJson<int?>(
        json['currentVersionIntlId'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'dataVersion': serializer.toJson<String>(dataVersion),
      'formatVersion': serializer.toJson<int>(formatVersion),
      'sourceDate': serializer.toJson<String?>(sourceDate),
      'source': serializer.toJson<String>(source),
      'importedAt': serializer.toJson<DateTime>(importedAt),
      'songCount': serializer.toJson<int>(songCount),
      'chartCount': serializer.toJson<int>(chartCount),
      'currentVersionJpId': serializer.toJson<int?>(currentVersionJpId),
      'currentVersionIntlId': serializer.toJson<int?>(currentVersionIntlId),
    };
  }

  DbCatalogMeta copyWith({
    int? id,
    String? dataVersion,
    int? formatVersion,
    Value<String?> sourceDate = const Value.absent(),
    String? source,
    DateTime? importedAt,
    int? songCount,
    int? chartCount,
    Value<int?> currentVersionJpId = const Value.absent(),
    Value<int?> currentVersionIntlId = const Value.absent(),
  }) => DbCatalogMeta(
    id: id ?? this.id,
    dataVersion: dataVersion ?? this.dataVersion,
    formatVersion: formatVersion ?? this.formatVersion,
    sourceDate: sourceDate.present ? sourceDate.value : this.sourceDate,
    source: source ?? this.source,
    importedAt: importedAt ?? this.importedAt,
    songCount: songCount ?? this.songCount,
    chartCount: chartCount ?? this.chartCount,
    currentVersionJpId: currentVersionJpId.present
        ? currentVersionJpId.value
        : this.currentVersionJpId,
    currentVersionIntlId: currentVersionIntlId.present
        ? currentVersionIntlId.value
        : this.currentVersionIntlId,
  );
  DbCatalogMeta copyWithCompanion(CatalogMetaCompanion data) {
    return DbCatalogMeta(
      id: data.id.present ? data.id.value : this.id,
      dataVersion: data.dataVersion.present
          ? data.dataVersion.value
          : this.dataVersion,
      formatVersion: data.formatVersion.present
          ? data.formatVersion.value
          : this.formatVersion,
      sourceDate: data.sourceDate.present
          ? data.sourceDate.value
          : this.sourceDate,
      source: data.source.present ? data.source.value : this.source,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      songCount: data.songCount.present ? data.songCount.value : this.songCount,
      chartCount: data.chartCount.present
          ? data.chartCount.value
          : this.chartCount,
      currentVersionJpId: data.currentVersionJpId.present
          ? data.currentVersionJpId.value
          : this.currentVersionJpId,
      currentVersionIntlId: data.currentVersionIntlId.present
          ? data.currentVersionIntlId.value
          : this.currentVersionIntlId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbCatalogMeta(')
          ..write('id: $id, ')
          ..write('dataVersion: $dataVersion, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('sourceDate: $sourceDate, ')
          ..write('source: $source, ')
          ..write('importedAt: $importedAt, ')
          ..write('songCount: $songCount, ')
          ..write('chartCount: $chartCount, ')
          ..write('currentVersionJpId: $currentVersionJpId, ')
          ..write('currentVersionIntlId: $currentVersionIntlId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dataVersion,
    formatVersion,
    sourceDate,
    source,
    importedAt,
    songCount,
    chartCount,
    currentVersionJpId,
    currentVersionIntlId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbCatalogMeta &&
          other.id == this.id &&
          other.dataVersion == this.dataVersion &&
          other.formatVersion == this.formatVersion &&
          other.sourceDate == this.sourceDate &&
          other.source == this.source &&
          other.importedAt == this.importedAt &&
          other.songCount == this.songCount &&
          other.chartCount == this.chartCount &&
          other.currentVersionJpId == this.currentVersionJpId &&
          other.currentVersionIntlId == this.currentVersionIntlId);
}

class CatalogMetaCompanion extends UpdateCompanion<DbCatalogMeta> {
  final Value<int> id;
  final Value<String> dataVersion;
  final Value<int> formatVersion;
  final Value<String?> sourceDate;
  final Value<String> source;
  final Value<DateTime> importedAt;
  final Value<int> songCount;
  final Value<int> chartCount;
  final Value<int?> currentVersionJpId;
  final Value<int?> currentVersionIntlId;
  const CatalogMetaCompanion({
    this.id = const Value.absent(),
    this.dataVersion = const Value.absent(),
    this.formatVersion = const Value.absent(),
    this.sourceDate = const Value.absent(),
    this.source = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.songCount = const Value.absent(),
    this.chartCount = const Value.absent(),
    this.currentVersionJpId = const Value.absent(),
    this.currentVersionIntlId = const Value.absent(),
  });
  CatalogMetaCompanion.insert({
    this.id = const Value.absent(),
    required String dataVersion,
    required int formatVersion,
    this.sourceDate = const Value.absent(),
    required String source,
    required DateTime importedAt,
    required int songCount,
    required int chartCount,
    this.currentVersionJpId = const Value.absent(),
    this.currentVersionIntlId = const Value.absent(),
  }) : dataVersion = Value(dataVersion),
       formatVersion = Value(formatVersion),
       source = Value(source),
       importedAt = Value(importedAt),
       songCount = Value(songCount),
       chartCount = Value(chartCount);
  static Insertable<DbCatalogMeta> custom({
    Expression<int>? id,
    Expression<String>? dataVersion,
    Expression<int>? formatVersion,
    Expression<String>? sourceDate,
    Expression<String>? source,
    Expression<DateTime>? importedAt,
    Expression<int>? songCount,
    Expression<int>? chartCount,
    Expression<int>? currentVersionJpId,
    Expression<int>? currentVersionIntlId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dataVersion != null) 'data_version': dataVersion,
      if (formatVersion != null) 'format_version': formatVersion,
      if (sourceDate != null) 'source_date': sourceDate,
      if (source != null) 'source': source,
      if (importedAt != null) 'imported_at': importedAt,
      if (songCount != null) 'song_count': songCount,
      if (chartCount != null) 'chart_count': chartCount,
      if (currentVersionJpId != null)
        'current_version_jp_id': currentVersionJpId,
      if (currentVersionIntlId != null)
        'current_version_intl_id': currentVersionIntlId,
    });
  }

  CatalogMetaCompanion copyWith({
    Value<int>? id,
    Value<String>? dataVersion,
    Value<int>? formatVersion,
    Value<String?>? sourceDate,
    Value<String>? source,
    Value<DateTime>? importedAt,
    Value<int>? songCount,
    Value<int>? chartCount,
    Value<int?>? currentVersionJpId,
    Value<int?>? currentVersionIntlId,
  }) {
    return CatalogMetaCompanion(
      id: id ?? this.id,
      dataVersion: dataVersion ?? this.dataVersion,
      formatVersion: formatVersion ?? this.formatVersion,
      sourceDate: sourceDate ?? this.sourceDate,
      source: source ?? this.source,
      importedAt: importedAt ?? this.importedAt,
      songCount: songCount ?? this.songCount,
      chartCount: chartCount ?? this.chartCount,
      currentVersionJpId: currentVersionJpId ?? this.currentVersionJpId,
      currentVersionIntlId: currentVersionIntlId ?? this.currentVersionIntlId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (dataVersion.present) {
      map['data_version'] = Variable<String>(dataVersion.value);
    }
    if (formatVersion.present) {
      map['format_version'] = Variable<int>(formatVersion.value);
    }
    if (sourceDate.present) {
      map['source_date'] = Variable<String>(sourceDate.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    if (songCount.present) {
      map['song_count'] = Variable<int>(songCount.value);
    }
    if (chartCount.present) {
      map['chart_count'] = Variable<int>(chartCount.value);
    }
    if (currentVersionJpId.present) {
      map['current_version_jp_id'] = Variable<int>(currentVersionJpId.value);
    }
    if (currentVersionIntlId.present) {
      map['current_version_intl_id'] = Variable<int>(
        currentVersionIntlId.value,
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CatalogMetaCompanion(')
          ..write('id: $id, ')
          ..write('dataVersion: $dataVersion, ')
          ..write('formatVersion: $formatVersion, ')
          ..write('sourceDate: $sourceDate, ')
          ..write('source: $source, ')
          ..write('importedAt: $importedAt, ')
          ..write('songCount: $songCount, ')
          ..write('chartCount: $chartCount, ')
          ..write('currentVersionJpId: $currentVersionJpId, ')
          ..write('currentVersionIntlId: $currentVersionIntlId')
          ..write(')'))
        .toString();
  }
}

class $BestRecordsTable extends BestRecords
    with TableInfo<$BestRecordsTable, DbBestRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BestRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songIdMeta = const VerificationMeta('songId');
  @override
  late final GeneratedColumn<String> songId = GeneratedColumn<String>(
    'song_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<String> difficulty = GeneratedColumn<String>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _achievementMeta = const VerificationMeta(
    'achievement',
  );
  @override
  late final GeneratedColumn<int> achievement = GeneratedColumn<int>(
    'achievement',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dxScoreMeta = const VerificationMeta(
    'dxScore',
  );
  @override
  late final GeneratedColumn<int> dxScore = GeneratedColumn<int>(
    'dx_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dxScoreMaxMeta = const VerificationMeta(
    'dxScoreMax',
  );
  @override
  late final GeneratedColumn<int> dxScoreMax = GeneratedColumn<int>(
    'dx_score_max',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fcMeta = const VerificationMeta('fc');
  @override
  late final GeneratedColumn<String> fc = GeneratedColumn<String>(
    'fc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fsMeta = const VerificationMeta('fs');
  @override
  late final GeneratedColumn<String> fs = GeneratedColumn<String>(
    'fs',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawTitleMeta = const VerificationMeta(
    'rawTitle',
  );
  @override
  late final GeneratedColumn<String> rawTitle = GeneratedColumn<String>(
    'raw_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawCategoryMeta = const VerificationMeta(
    'rawCategory',
  );
  @override
  late final GeneratedColumn<String> rawCategory = GeneratedColumn<String>(
    'raw_category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawLevelMeta = const VerificationMeta(
    'rawLevel',
  );
  @override
  late final GeneratedColumn<String> rawLevel = GeneratedColumn<String>(
    'raw_level',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawImageNameMeta = const VerificationMeta(
    'rawImageName',
  );
  @override
  late final GeneratedColumn<String> rawImageName = GeneratedColumn<String>(
    'raw_image_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    region,
    songId,
    type,
    difficulty,
    achievement,
    dxScore,
    dxScoreMax,
    fc,
    fs,
    rawTitle,
    rawCategory,
    rawLevel,
    rawImageName,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'best_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbBestRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('song_id')) {
      context.handle(
        _songIdMeta,
        songId.isAcceptableOrUnknown(data['song_id']!, _songIdMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    } else if (isInserting) {
      context.missing(_difficultyMeta);
    }
    if (data.containsKey('achievement')) {
      context.handle(
        _achievementMeta,
        achievement.isAcceptableOrUnknown(
          data['achievement']!,
          _achievementMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_achievementMeta);
    }
    if (data.containsKey('dx_score')) {
      context.handle(
        _dxScoreMeta,
        dxScore.isAcceptableOrUnknown(data['dx_score']!, _dxScoreMeta),
      );
    }
    if (data.containsKey('dx_score_max')) {
      context.handle(
        _dxScoreMaxMeta,
        dxScoreMax.isAcceptableOrUnknown(
          data['dx_score_max']!,
          _dxScoreMaxMeta,
        ),
      );
    }
    if (data.containsKey('fc')) {
      context.handle(_fcMeta, fc.isAcceptableOrUnknown(data['fc']!, _fcMeta));
    }
    if (data.containsKey('fs')) {
      context.handle(_fsMeta, fs.isAcceptableOrUnknown(data['fs']!, _fsMeta));
    }
    if (data.containsKey('raw_title')) {
      context.handle(
        _rawTitleMeta,
        rawTitle.isAcceptableOrUnknown(data['raw_title']!, _rawTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_rawTitleMeta);
    }
    if (data.containsKey('raw_category')) {
      context.handle(
        _rawCategoryMeta,
        rawCategory.isAcceptableOrUnknown(
          data['raw_category']!,
          _rawCategoryMeta,
        ),
      );
    }
    if (data.containsKey('raw_level')) {
      context.handle(
        _rawLevelMeta,
        rawLevel.isAcceptableOrUnknown(data['raw_level']!, _rawLevelMeta),
      );
    }
    if (data.containsKey('raw_image_name')) {
      context.handle(
        _rawImageNameMeta,
        rawImageName.isAcceptableOrUnknown(
          data['raw_image_name']!,
          _rawImageNameMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbBestRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbBestRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      songId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song_id'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}difficulty'],
      )!,
      achievement: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}achievement'],
      )!,
      dxScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dx_score'],
      ),
      dxScoreMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dx_score_max'],
      ),
      fc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fc'],
      ),
      fs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fs'],
      ),
      rawTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_title'],
      )!,
      rawCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_category'],
      ),
      rawLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_level'],
      ),
      rawImageName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_image_name'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $BestRecordsTable createAlias(String alias) {
    return $BestRecordsTable(attachedDatabase, alias);
  }
}

class DbBestRecord extends DataClass implements Insertable<DbBestRecord> {
  final int id;

  /// 哪一區的帳號（`NetRegion.name`）
  final String region;
  final String? songId;
  final String type;
  final String difficulty;

  /// 達成率 ×10000，例如 100.5113% → 1005113
  final int achievement;
  final int? dxScore;
  final int? dxScoreMax;

  /// `fc`／`fcp`／`ap`／`app`，null 表示沒有（官方圖示 `music_icon_<代碼>.png`，T14 確認）
  final String? fc;

  /// `sync`／`fs`／`fsp`／`fdx`／`fdxp`，null 表示沒有（官方圖示 `music_icon_<代碼>.png`，T14 確認）
  final String? fs;

  /// 原始曲名，不 trim
  final String rawTitle;
  final String? rawCategory;
  final String? rawLevel;

  /// 官方封面檔名（例如 `7cc92964b5148cca.png`），成績清單頁沒有
  final String? rawImageName;
  final DateTime updatedAt;
  const DbBestRecord({
    required this.id,
    required this.region,
    this.songId,
    required this.type,
    required this.difficulty,
    required this.achievement,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    required this.rawTitle,
    this.rawCategory,
    this.rawLevel,
    this.rawImageName,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['region'] = Variable<String>(region);
    if (!nullToAbsent || songId != null) {
      map['song_id'] = Variable<String>(songId);
    }
    map['type'] = Variable<String>(type);
    map['difficulty'] = Variable<String>(difficulty);
    map['achievement'] = Variable<int>(achievement);
    if (!nullToAbsent || dxScore != null) {
      map['dx_score'] = Variable<int>(dxScore);
    }
    if (!nullToAbsent || dxScoreMax != null) {
      map['dx_score_max'] = Variable<int>(dxScoreMax);
    }
    if (!nullToAbsent || fc != null) {
      map['fc'] = Variable<String>(fc);
    }
    if (!nullToAbsent || fs != null) {
      map['fs'] = Variable<String>(fs);
    }
    map['raw_title'] = Variable<String>(rawTitle);
    if (!nullToAbsent || rawCategory != null) {
      map['raw_category'] = Variable<String>(rawCategory);
    }
    if (!nullToAbsent || rawLevel != null) {
      map['raw_level'] = Variable<String>(rawLevel);
    }
    if (!nullToAbsent || rawImageName != null) {
      map['raw_image_name'] = Variable<String>(rawImageName);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  BestRecordsCompanion toCompanion(bool nullToAbsent) {
    return BestRecordsCompanion(
      id: Value(id),
      region: Value(region),
      songId: songId == null && nullToAbsent
          ? const Value.absent()
          : Value(songId),
      type: Value(type),
      difficulty: Value(difficulty),
      achievement: Value(achievement),
      dxScore: dxScore == null && nullToAbsent
          ? const Value.absent()
          : Value(dxScore),
      dxScoreMax: dxScoreMax == null && nullToAbsent
          ? const Value.absent()
          : Value(dxScoreMax),
      fc: fc == null && nullToAbsent ? const Value.absent() : Value(fc),
      fs: fs == null && nullToAbsent ? const Value.absent() : Value(fs),
      rawTitle: Value(rawTitle),
      rawCategory: rawCategory == null && nullToAbsent
          ? const Value.absent()
          : Value(rawCategory),
      rawLevel: rawLevel == null && nullToAbsent
          ? const Value.absent()
          : Value(rawLevel),
      rawImageName: rawImageName == null && nullToAbsent
          ? const Value.absent()
          : Value(rawImageName),
      updatedAt: Value(updatedAt),
    );
  }

  factory DbBestRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbBestRecord(
      id: serializer.fromJson<int>(json['id']),
      region: serializer.fromJson<String>(json['region']),
      songId: serializer.fromJson<String?>(json['songId']),
      type: serializer.fromJson<String>(json['type']),
      difficulty: serializer.fromJson<String>(json['difficulty']),
      achievement: serializer.fromJson<int>(json['achievement']),
      dxScore: serializer.fromJson<int?>(json['dxScore']),
      dxScoreMax: serializer.fromJson<int?>(json['dxScoreMax']),
      fc: serializer.fromJson<String?>(json['fc']),
      fs: serializer.fromJson<String?>(json['fs']),
      rawTitle: serializer.fromJson<String>(json['rawTitle']),
      rawCategory: serializer.fromJson<String?>(json['rawCategory']),
      rawLevel: serializer.fromJson<String?>(json['rawLevel']),
      rawImageName: serializer.fromJson<String?>(json['rawImageName']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'region': serializer.toJson<String>(region),
      'songId': serializer.toJson<String?>(songId),
      'type': serializer.toJson<String>(type),
      'difficulty': serializer.toJson<String>(difficulty),
      'achievement': serializer.toJson<int>(achievement),
      'dxScore': serializer.toJson<int?>(dxScore),
      'dxScoreMax': serializer.toJson<int?>(dxScoreMax),
      'fc': serializer.toJson<String?>(fc),
      'fs': serializer.toJson<String?>(fs),
      'rawTitle': serializer.toJson<String>(rawTitle),
      'rawCategory': serializer.toJson<String?>(rawCategory),
      'rawLevel': serializer.toJson<String?>(rawLevel),
      'rawImageName': serializer.toJson<String?>(rawImageName),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DbBestRecord copyWith({
    int? id,
    String? region,
    Value<String?> songId = const Value.absent(),
    String? type,
    String? difficulty,
    int? achievement,
    Value<int?> dxScore = const Value.absent(),
    Value<int?> dxScoreMax = const Value.absent(),
    Value<String?> fc = const Value.absent(),
    Value<String?> fs = const Value.absent(),
    String? rawTitle,
    Value<String?> rawCategory = const Value.absent(),
    Value<String?> rawLevel = const Value.absent(),
    Value<String?> rawImageName = const Value.absent(),
    DateTime? updatedAt,
  }) => DbBestRecord(
    id: id ?? this.id,
    region: region ?? this.region,
    songId: songId.present ? songId.value : this.songId,
    type: type ?? this.type,
    difficulty: difficulty ?? this.difficulty,
    achievement: achievement ?? this.achievement,
    dxScore: dxScore.present ? dxScore.value : this.dxScore,
    dxScoreMax: dxScoreMax.present ? dxScoreMax.value : this.dxScoreMax,
    fc: fc.present ? fc.value : this.fc,
    fs: fs.present ? fs.value : this.fs,
    rawTitle: rawTitle ?? this.rawTitle,
    rawCategory: rawCategory.present ? rawCategory.value : this.rawCategory,
    rawLevel: rawLevel.present ? rawLevel.value : this.rawLevel,
    rawImageName: rawImageName.present ? rawImageName.value : this.rawImageName,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DbBestRecord copyWithCompanion(BestRecordsCompanion data) {
    return DbBestRecord(
      id: data.id.present ? data.id.value : this.id,
      region: data.region.present ? data.region.value : this.region,
      songId: data.songId.present ? data.songId.value : this.songId,
      type: data.type.present ? data.type.value : this.type,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      achievement: data.achievement.present
          ? data.achievement.value
          : this.achievement,
      dxScore: data.dxScore.present ? data.dxScore.value : this.dxScore,
      dxScoreMax: data.dxScoreMax.present
          ? data.dxScoreMax.value
          : this.dxScoreMax,
      fc: data.fc.present ? data.fc.value : this.fc,
      fs: data.fs.present ? data.fs.value : this.fs,
      rawTitle: data.rawTitle.present ? data.rawTitle.value : this.rawTitle,
      rawCategory: data.rawCategory.present
          ? data.rawCategory.value
          : this.rawCategory,
      rawLevel: data.rawLevel.present ? data.rawLevel.value : this.rawLevel,
      rawImageName: data.rawImageName.present
          ? data.rawImageName.value
          : this.rawImageName,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbBestRecord(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('achievement: $achievement, ')
          ..write('dxScore: $dxScore, ')
          ..write('dxScoreMax: $dxScoreMax, ')
          ..write('fc: $fc, ')
          ..write('fs: $fs, ')
          ..write('rawTitle: $rawTitle, ')
          ..write('rawCategory: $rawCategory, ')
          ..write('rawLevel: $rawLevel, ')
          ..write('rawImageName: $rawImageName, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    region,
    songId,
    type,
    difficulty,
    achievement,
    dxScore,
    dxScoreMax,
    fc,
    fs,
    rawTitle,
    rawCategory,
    rawLevel,
    rawImageName,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbBestRecord &&
          other.id == this.id &&
          other.region == this.region &&
          other.songId == this.songId &&
          other.type == this.type &&
          other.difficulty == this.difficulty &&
          other.achievement == this.achievement &&
          other.dxScore == this.dxScore &&
          other.dxScoreMax == this.dxScoreMax &&
          other.fc == this.fc &&
          other.fs == this.fs &&
          other.rawTitle == this.rawTitle &&
          other.rawCategory == this.rawCategory &&
          other.rawLevel == this.rawLevel &&
          other.rawImageName == this.rawImageName &&
          other.updatedAt == this.updatedAt);
}

class BestRecordsCompanion extends UpdateCompanion<DbBestRecord> {
  final Value<int> id;
  final Value<String> region;
  final Value<String?> songId;
  final Value<String> type;
  final Value<String> difficulty;
  final Value<int> achievement;
  final Value<int?> dxScore;
  final Value<int?> dxScoreMax;
  final Value<String?> fc;
  final Value<String?> fs;
  final Value<String> rawTitle;
  final Value<String?> rawCategory;
  final Value<String?> rawLevel;
  final Value<String?> rawImageName;
  final Value<DateTime> updatedAt;
  const BestRecordsCompanion({
    this.id = const Value.absent(),
    this.region = const Value.absent(),
    this.songId = const Value.absent(),
    this.type = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.achievement = const Value.absent(),
    this.dxScore = const Value.absent(),
    this.dxScoreMax = const Value.absent(),
    this.fc = const Value.absent(),
    this.fs = const Value.absent(),
    this.rawTitle = const Value.absent(),
    this.rawCategory = const Value.absent(),
    this.rawLevel = const Value.absent(),
    this.rawImageName = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  BestRecordsCompanion.insert({
    this.id = const Value.absent(),
    required String region,
    this.songId = const Value.absent(),
    required String type,
    required String difficulty,
    required int achievement,
    this.dxScore = const Value.absent(),
    this.dxScoreMax = const Value.absent(),
    this.fc = const Value.absent(),
    this.fs = const Value.absent(),
    required String rawTitle,
    this.rawCategory = const Value.absent(),
    this.rawLevel = const Value.absent(),
    this.rawImageName = const Value.absent(),
    required DateTime updatedAt,
  }) : region = Value(region),
       type = Value(type),
       difficulty = Value(difficulty),
       achievement = Value(achievement),
       rawTitle = Value(rawTitle),
       updatedAt = Value(updatedAt);
  static Insertable<DbBestRecord> custom({
    Expression<int>? id,
    Expression<String>? region,
    Expression<String>? songId,
    Expression<String>? type,
    Expression<String>? difficulty,
    Expression<int>? achievement,
    Expression<int>? dxScore,
    Expression<int>? dxScoreMax,
    Expression<String>? fc,
    Expression<String>? fs,
    Expression<String>? rawTitle,
    Expression<String>? rawCategory,
    Expression<String>? rawLevel,
    Expression<String>? rawImageName,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (region != null) 'region': region,
      if (songId != null) 'song_id': songId,
      if (type != null) 'type': type,
      if (difficulty != null) 'difficulty': difficulty,
      if (achievement != null) 'achievement': achievement,
      if (dxScore != null) 'dx_score': dxScore,
      if (dxScoreMax != null) 'dx_score_max': dxScoreMax,
      if (fc != null) 'fc': fc,
      if (fs != null) 'fs': fs,
      if (rawTitle != null) 'raw_title': rawTitle,
      if (rawCategory != null) 'raw_category': rawCategory,
      if (rawLevel != null) 'raw_level': rawLevel,
      if (rawImageName != null) 'raw_image_name': rawImageName,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  BestRecordsCompanion copyWith({
    Value<int>? id,
    Value<String>? region,
    Value<String?>? songId,
    Value<String>? type,
    Value<String>? difficulty,
    Value<int>? achievement,
    Value<int?>? dxScore,
    Value<int?>? dxScoreMax,
    Value<String?>? fc,
    Value<String?>? fs,
    Value<String>? rawTitle,
    Value<String?>? rawCategory,
    Value<String?>? rawLevel,
    Value<String?>? rawImageName,
    Value<DateTime>? updatedAt,
  }) {
    return BestRecordsCompanion(
      id: id ?? this.id,
      region: region ?? this.region,
      songId: songId ?? this.songId,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      achievement: achievement ?? this.achievement,
      dxScore: dxScore ?? this.dxScore,
      dxScoreMax: dxScoreMax ?? this.dxScoreMax,
      fc: fc ?? this.fc,
      fs: fs ?? this.fs,
      rawTitle: rawTitle ?? this.rawTitle,
      rawCategory: rawCategory ?? this.rawCategory,
      rawLevel: rawLevel ?? this.rawLevel,
      rawImageName: rawImageName ?? this.rawImageName,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (songId.present) {
      map['song_id'] = Variable<String>(songId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<String>(difficulty.value);
    }
    if (achievement.present) {
      map['achievement'] = Variable<int>(achievement.value);
    }
    if (dxScore.present) {
      map['dx_score'] = Variable<int>(dxScore.value);
    }
    if (dxScoreMax.present) {
      map['dx_score_max'] = Variable<int>(dxScoreMax.value);
    }
    if (fc.present) {
      map['fc'] = Variable<String>(fc.value);
    }
    if (fs.present) {
      map['fs'] = Variable<String>(fs.value);
    }
    if (rawTitle.present) {
      map['raw_title'] = Variable<String>(rawTitle.value);
    }
    if (rawCategory.present) {
      map['raw_category'] = Variable<String>(rawCategory.value);
    }
    if (rawLevel.present) {
      map['raw_level'] = Variable<String>(rawLevel.value);
    }
    if (rawImageName.present) {
      map['raw_image_name'] = Variable<String>(rawImageName.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BestRecordsCompanion(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('achievement: $achievement, ')
          ..write('dxScore: $dxScore, ')
          ..write('dxScoreMax: $dxScoreMax, ')
          ..write('fc: $fc, ')
          ..write('fs: $fs, ')
          ..write('rawTitle: $rawTitle, ')
          ..write('rawCategory: $rawCategory, ')
          ..write('rawLevel: $rawLevel, ')
          ..write('rawImageName: $rawImageName, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $PlaysTable extends Plays with TableInfo<$PlaysTable, DbPlay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedAtMeta = const VerificationMeta(
    'playedAt',
  );
  @override
  late final GeneratedColumn<DateTime> playedAt = GeneratedColumn<DateTime>(
    'played_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackMeta = const VerificationMeta('track');
  @override
  late final GeneratedColumn<int> track = GeneratedColumn<int>(
    'track',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _songIdMeta = const VerificationMeta('songId');
  @override
  late final GeneratedColumn<String> songId = GeneratedColumn<String>(
    'song_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<String> difficulty = GeneratedColumn<String>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _achievementMeta = const VerificationMeta(
    'achievement',
  );
  @override
  late final GeneratedColumn<int> achievement = GeneratedColumn<int>(
    'achievement',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dxScoreMeta = const VerificationMeta(
    'dxScore',
  );
  @override
  late final GeneratedColumn<int> dxScore = GeneratedColumn<int>(
    'dx_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dxScoreMaxMeta = const VerificationMeta(
    'dxScoreMax',
  );
  @override
  late final GeneratedColumn<int> dxScoreMax = GeneratedColumn<int>(
    'dx_score_max',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fcMeta = const VerificationMeta('fc');
  @override
  late final GeneratedColumn<String> fc = GeneratedColumn<String>(
    'fc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fsMeta = const VerificationMeta('fs');
  @override
  late final GeneratedColumn<String> fs = GeneratedColumn<String>(
    'fs',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isNewBestMeta = const VerificationMeta(
    'isNewBest',
  );
  @override
  late final GeneratedColumn<bool> isNewBest = GeneratedColumn<bool>(
    'is_new_best',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_new_best" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _constantAtPlayMeta = const VerificationMeta(
    'constantAtPlay',
  );
  @override
  late final GeneratedColumn<double> constantAtPlay = GeneratedColumn<double>(
    'constant_at_play',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawTitleMeta = const VerificationMeta(
    'rawTitle',
  );
  @override
  late final GeneratedColumn<String> rawTitle = GeneratedColumn<String>(
    'raw_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawCategoryMeta = const VerificationMeta(
    'rawCategory',
  );
  @override
  late final GeneratedColumn<String> rawCategory = GeneratedColumn<String>(
    'raw_category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawLevelMeta = const VerificationMeta(
    'rawLevel',
  );
  @override
  late final GeneratedColumn<String> rawLevel = GeneratedColumn<String>(
    'raw_level',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rawImageNameMeta = const VerificationMeta(
    'rawImageName',
  );
  @override
  late final GeneratedColumn<String> rawImageName = GeneratedColumn<String>(
    'raw_image_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    region,
    playedAt,
    track,
    songId,
    type,
    difficulty,
    achievement,
    dxScore,
    dxScoreMax,
    fc,
    fs,
    isNewBest,
    constantAtPlay,
    rawTitle,
    rawCategory,
    rawLevel,
    rawImageName,
    importedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plays';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbPlay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('played_at')) {
      context.handle(
        _playedAtMeta,
        playedAt.isAcceptableOrUnknown(data['played_at']!, _playedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_playedAtMeta);
    }
    if (data.containsKey('track')) {
      context.handle(
        _trackMeta,
        track.isAcceptableOrUnknown(data['track']!, _trackMeta),
      );
    }
    if (data.containsKey('song_id')) {
      context.handle(
        _songIdMeta,
        songId.isAcceptableOrUnknown(data['song_id']!, _songIdMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    } else if (isInserting) {
      context.missing(_difficultyMeta);
    }
    if (data.containsKey('achievement')) {
      context.handle(
        _achievementMeta,
        achievement.isAcceptableOrUnknown(
          data['achievement']!,
          _achievementMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_achievementMeta);
    }
    if (data.containsKey('dx_score')) {
      context.handle(
        _dxScoreMeta,
        dxScore.isAcceptableOrUnknown(data['dx_score']!, _dxScoreMeta),
      );
    }
    if (data.containsKey('dx_score_max')) {
      context.handle(
        _dxScoreMaxMeta,
        dxScoreMax.isAcceptableOrUnknown(
          data['dx_score_max']!,
          _dxScoreMaxMeta,
        ),
      );
    }
    if (data.containsKey('fc')) {
      context.handle(_fcMeta, fc.isAcceptableOrUnknown(data['fc']!, _fcMeta));
    }
    if (data.containsKey('fs')) {
      context.handle(_fsMeta, fs.isAcceptableOrUnknown(data['fs']!, _fsMeta));
    }
    if (data.containsKey('is_new_best')) {
      context.handle(
        _isNewBestMeta,
        isNewBest.isAcceptableOrUnknown(data['is_new_best']!, _isNewBestMeta),
      );
    }
    if (data.containsKey('constant_at_play')) {
      context.handle(
        _constantAtPlayMeta,
        constantAtPlay.isAcceptableOrUnknown(
          data['constant_at_play']!,
          _constantAtPlayMeta,
        ),
      );
    }
    if (data.containsKey('raw_title')) {
      context.handle(
        _rawTitleMeta,
        rawTitle.isAcceptableOrUnknown(data['raw_title']!, _rawTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_rawTitleMeta);
    }
    if (data.containsKey('raw_category')) {
      context.handle(
        _rawCategoryMeta,
        rawCategory.isAcceptableOrUnknown(
          data['raw_category']!,
          _rawCategoryMeta,
        ),
      );
    }
    if (data.containsKey('raw_level')) {
      context.handle(
        _rawLevelMeta,
        rawLevel.isAcceptableOrUnknown(data['raw_level']!, _rawLevelMeta),
      );
    }
    if (data.containsKey('raw_image_name')) {
      context.handle(
        _rawImageNameMeta,
        rawImageName.isAcceptableOrUnknown(
          data['raw_image_name']!,
          _rawImageNameMeta,
        ),
      );
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbPlay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbPlay(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      playedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}played_at'],
      )!,
      track: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track'],
      )!,
      songId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song_id'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}difficulty'],
      )!,
      achievement: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}achievement'],
      )!,
      dxScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dx_score'],
      ),
      dxScoreMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dx_score_max'],
      ),
      fc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fc'],
      ),
      fs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fs'],
      ),
      isNewBest: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_new_best'],
      )!,
      constantAtPlay: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}constant_at_play'],
      ),
      rawTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_title'],
      )!,
      rawCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_category'],
      ),
      rawLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_level'],
      ),
      rawImageName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_image_name'],
      ),
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
    );
  }

  @override
  $PlaysTable createAlias(String alias) {
    return $PlaysTable(attachedDatabase, alias);
  }
}

class DbPlay extends DataClass implements Insertable<DbPlay> {
  final int id;

  /// 哪一區的帳號（`NetRegion.name`）
  final String region;

  /// 遊玩時間（官方清單頁 `idx` 裡的 unix 秒，頁面上顯示的只到分）。讀回來是
  /// 裝置時區。
  final DateTime playedAt;

  /// TRACK 01～04；頁面上拿不到時存 0
  final int track;
  final String? songId;
  final String type;
  final String difficulty;

  /// 達成率 ×10000
  final int achievement;
  final int? dxScore;
  final int? dxScoreMax;
  final String? fc;
  final String? fs;

  /// 這次刷新了這個譜面的最佳達成率（官方頁面達成率旁的 NEW RECORD，v3 加的）
  final bool isNewBest;

  /// 遊玩當時的定數（可不填）。之後定數調整了，還能顯示當時的 rating
  final double? constantAtPlay;
  final String rawTitle;
  final String? rawCategory;
  final String? rawLevel;

  /// 官方封面檔名；對同名歌用（`catalogImageName`）
  final String? rawImageName;
  final DateTime importedAt;
  const DbPlay({
    required this.id,
    required this.region,
    required this.playedAt,
    required this.track,
    this.songId,
    required this.type,
    required this.difficulty,
    required this.achievement,
    this.dxScore,
    this.dxScoreMax,
    this.fc,
    this.fs,
    required this.isNewBest,
    this.constantAtPlay,
    required this.rawTitle,
    this.rawCategory,
    this.rawLevel,
    this.rawImageName,
    required this.importedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['region'] = Variable<String>(region);
    map['played_at'] = Variable<DateTime>(playedAt);
    map['track'] = Variable<int>(track);
    if (!nullToAbsent || songId != null) {
      map['song_id'] = Variable<String>(songId);
    }
    map['type'] = Variable<String>(type);
    map['difficulty'] = Variable<String>(difficulty);
    map['achievement'] = Variable<int>(achievement);
    if (!nullToAbsent || dxScore != null) {
      map['dx_score'] = Variable<int>(dxScore);
    }
    if (!nullToAbsent || dxScoreMax != null) {
      map['dx_score_max'] = Variable<int>(dxScoreMax);
    }
    if (!nullToAbsent || fc != null) {
      map['fc'] = Variable<String>(fc);
    }
    if (!nullToAbsent || fs != null) {
      map['fs'] = Variable<String>(fs);
    }
    map['is_new_best'] = Variable<bool>(isNewBest);
    if (!nullToAbsent || constantAtPlay != null) {
      map['constant_at_play'] = Variable<double>(constantAtPlay);
    }
    map['raw_title'] = Variable<String>(rawTitle);
    if (!nullToAbsent || rawCategory != null) {
      map['raw_category'] = Variable<String>(rawCategory);
    }
    if (!nullToAbsent || rawLevel != null) {
      map['raw_level'] = Variable<String>(rawLevel);
    }
    if (!nullToAbsent || rawImageName != null) {
      map['raw_image_name'] = Variable<String>(rawImageName);
    }
    map['imported_at'] = Variable<DateTime>(importedAt);
    return map;
  }

  PlaysCompanion toCompanion(bool nullToAbsent) {
    return PlaysCompanion(
      id: Value(id),
      region: Value(region),
      playedAt: Value(playedAt),
      track: Value(track),
      songId: songId == null && nullToAbsent
          ? const Value.absent()
          : Value(songId),
      type: Value(type),
      difficulty: Value(difficulty),
      achievement: Value(achievement),
      dxScore: dxScore == null && nullToAbsent
          ? const Value.absent()
          : Value(dxScore),
      dxScoreMax: dxScoreMax == null && nullToAbsent
          ? const Value.absent()
          : Value(dxScoreMax),
      fc: fc == null && nullToAbsent ? const Value.absent() : Value(fc),
      fs: fs == null && nullToAbsent ? const Value.absent() : Value(fs),
      isNewBest: Value(isNewBest),
      constantAtPlay: constantAtPlay == null && nullToAbsent
          ? const Value.absent()
          : Value(constantAtPlay),
      rawTitle: Value(rawTitle),
      rawCategory: rawCategory == null && nullToAbsent
          ? const Value.absent()
          : Value(rawCategory),
      rawLevel: rawLevel == null && nullToAbsent
          ? const Value.absent()
          : Value(rawLevel),
      rawImageName: rawImageName == null && nullToAbsent
          ? const Value.absent()
          : Value(rawImageName),
      importedAt: Value(importedAt),
    );
  }

  factory DbPlay.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbPlay(
      id: serializer.fromJson<int>(json['id']),
      region: serializer.fromJson<String>(json['region']),
      playedAt: serializer.fromJson<DateTime>(json['playedAt']),
      track: serializer.fromJson<int>(json['track']),
      songId: serializer.fromJson<String?>(json['songId']),
      type: serializer.fromJson<String>(json['type']),
      difficulty: serializer.fromJson<String>(json['difficulty']),
      achievement: serializer.fromJson<int>(json['achievement']),
      dxScore: serializer.fromJson<int?>(json['dxScore']),
      dxScoreMax: serializer.fromJson<int?>(json['dxScoreMax']),
      fc: serializer.fromJson<String?>(json['fc']),
      fs: serializer.fromJson<String?>(json['fs']),
      isNewBest: serializer.fromJson<bool>(json['isNewBest']),
      constantAtPlay: serializer.fromJson<double?>(json['constantAtPlay']),
      rawTitle: serializer.fromJson<String>(json['rawTitle']),
      rawCategory: serializer.fromJson<String?>(json['rawCategory']),
      rawLevel: serializer.fromJson<String?>(json['rawLevel']),
      rawImageName: serializer.fromJson<String?>(json['rawImageName']),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'region': serializer.toJson<String>(region),
      'playedAt': serializer.toJson<DateTime>(playedAt),
      'track': serializer.toJson<int>(track),
      'songId': serializer.toJson<String?>(songId),
      'type': serializer.toJson<String>(type),
      'difficulty': serializer.toJson<String>(difficulty),
      'achievement': serializer.toJson<int>(achievement),
      'dxScore': serializer.toJson<int?>(dxScore),
      'dxScoreMax': serializer.toJson<int?>(dxScoreMax),
      'fc': serializer.toJson<String?>(fc),
      'fs': serializer.toJson<String?>(fs),
      'isNewBest': serializer.toJson<bool>(isNewBest),
      'constantAtPlay': serializer.toJson<double?>(constantAtPlay),
      'rawTitle': serializer.toJson<String>(rawTitle),
      'rawCategory': serializer.toJson<String?>(rawCategory),
      'rawLevel': serializer.toJson<String?>(rawLevel),
      'rawImageName': serializer.toJson<String?>(rawImageName),
      'importedAt': serializer.toJson<DateTime>(importedAt),
    };
  }

  DbPlay copyWith({
    int? id,
    String? region,
    DateTime? playedAt,
    int? track,
    Value<String?> songId = const Value.absent(),
    String? type,
    String? difficulty,
    int? achievement,
    Value<int?> dxScore = const Value.absent(),
    Value<int?> dxScoreMax = const Value.absent(),
    Value<String?> fc = const Value.absent(),
    Value<String?> fs = const Value.absent(),
    bool? isNewBest,
    Value<double?> constantAtPlay = const Value.absent(),
    String? rawTitle,
    Value<String?> rawCategory = const Value.absent(),
    Value<String?> rawLevel = const Value.absent(),
    Value<String?> rawImageName = const Value.absent(),
    DateTime? importedAt,
  }) => DbPlay(
    id: id ?? this.id,
    region: region ?? this.region,
    playedAt: playedAt ?? this.playedAt,
    track: track ?? this.track,
    songId: songId.present ? songId.value : this.songId,
    type: type ?? this.type,
    difficulty: difficulty ?? this.difficulty,
    achievement: achievement ?? this.achievement,
    dxScore: dxScore.present ? dxScore.value : this.dxScore,
    dxScoreMax: dxScoreMax.present ? dxScoreMax.value : this.dxScoreMax,
    fc: fc.present ? fc.value : this.fc,
    fs: fs.present ? fs.value : this.fs,
    isNewBest: isNewBest ?? this.isNewBest,
    constantAtPlay: constantAtPlay.present
        ? constantAtPlay.value
        : this.constantAtPlay,
    rawTitle: rawTitle ?? this.rawTitle,
    rawCategory: rawCategory.present ? rawCategory.value : this.rawCategory,
    rawLevel: rawLevel.present ? rawLevel.value : this.rawLevel,
    rawImageName: rawImageName.present ? rawImageName.value : this.rawImageName,
    importedAt: importedAt ?? this.importedAt,
  );
  DbPlay copyWithCompanion(PlaysCompanion data) {
    return DbPlay(
      id: data.id.present ? data.id.value : this.id,
      region: data.region.present ? data.region.value : this.region,
      playedAt: data.playedAt.present ? data.playedAt.value : this.playedAt,
      track: data.track.present ? data.track.value : this.track,
      songId: data.songId.present ? data.songId.value : this.songId,
      type: data.type.present ? data.type.value : this.type,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      achievement: data.achievement.present
          ? data.achievement.value
          : this.achievement,
      dxScore: data.dxScore.present ? data.dxScore.value : this.dxScore,
      dxScoreMax: data.dxScoreMax.present
          ? data.dxScoreMax.value
          : this.dxScoreMax,
      fc: data.fc.present ? data.fc.value : this.fc,
      fs: data.fs.present ? data.fs.value : this.fs,
      isNewBest: data.isNewBest.present ? data.isNewBest.value : this.isNewBest,
      constantAtPlay: data.constantAtPlay.present
          ? data.constantAtPlay.value
          : this.constantAtPlay,
      rawTitle: data.rawTitle.present ? data.rawTitle.value : this.rawTitle,
      rawCategory: data.rawCategory.present
          ? data.rawCategory.value
          : this.rawCategory,
      rawLevel: data.rawLevel.present ? data.rawLevel.value : this.rawLevel,
      rawImageName: data.rawImageName.present
          ? data.rawImageName.value
          : this.rawImageName,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbPlay(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('playedAt: $playedAt, ')
          ..write('track: $track, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('achievement: $achievement, ')
          ..write('dxScore: $dxScore, ')
          ..write('dxScoreMax: $dxScoreMax, ')
          ..write('fc: $fc, ')
          ..write('fs: $fs, ')
          ..write('isNewBest: $isNewBest, ')
          ..write('constantAtPlay: $constantAtPlay, ')
          ..write('rawTitle: $rawTitle, ')
          ..write('rawCategory: $rawCategory, ')
          ..write('rawLevel: $rawLevel, ')
          ..write('rawImageName: $rawImageName, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    region,
    playedAt,
    track,
    songId,
    type,
    difficulty,
    achievement,
    dxScore,
    dxScoreMax,
    fc,
    fs,
    isNewBest,
    constantAtPlay,
    rawTitle,
    rawCategory,
    rawLevel,
    rawImageName,
    importedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbPlay &&
          other.id == this.id &&
          other.region == this.region &&
          other.playedAt == this.playedAt &&
          other.track == this.track &&
          other.songId == this.songId &&
          other.type == this.type &&
          other.difficulty == this.difficulty &&
          other.achievement == this.achievement &&
          other.dxScore == this.dxScore &&
          other.dxScoreMax == this.dxScoreMax &&
          other.fc == this.fc &&
          other.fs == this.fs &&
          other.isNewBest == this.isNewBest &&
          other.constantAtPlay == this.constantAtPlay &&
          other.rawTitle == this.rawTitle &&
          other.rawCategory == this.rawCategory &&
          other.rawLevel == this.rawLevel &&
          other.rawImageName == this.rawImageName &&
          other.importedAt == this.importedAt);
}

class PlaysCompanion extends UpdateCompanion<DbPlay> {
  final Value<int> id;
  final Value<String> region;
  final Value<DateTime> playedAt;
  final Value<int> track;
  final Value<String?> songId;
  final Value<String> type;
  final Value<String> difficulty;
  final Value<int> achievement;
  final Value<int?> dxScore;
  final Value<int?> dxScoreMax;
  final Value<String?> fc;
  final Value<String?> fs;
  final Value<bool> isNewBest;
  final Value<double?> constantAtPlay;
  final Value<String> rawTitle;
  final Value<String?> rawCategory;
  final Value<String?> rawLevel;
  final Value<String?> rawImageName;
  final Value<DateTime> importedAt;
  const PlaysCompanion({
    this.id = const Value.absent(),
    this.region = const Value.absent(),
    this.playedAt = const Value.absent(),
    this.track = const Value.absent(),
    this.songId = const Value.absent(),
    this.type = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.achievement = const Value.absent(),
    this.dxScore = const Value.absent(),
    this.dxScoreMax = const Value.absent(),
    this.fc = const Value.absent(),
    this.fs = const Value.absent(),
    this.isNewBest = const Value.absent(),
    this.constantAtPlay = const Value.absent(),
    this.rawTitle = const Value.absent(),
    this.rawCategory = const Value.absent(),
    this.rawLevel = const Value.absent(),
    this.rawImageName = const Value.absent(),
    this.importedAt = const Value.absent(),
  });
  PlaysCompanion.insert({
    this.id = const Value.absent(),
    required String region,
    required DateTime playedAt,
    this.track = const Value.absent(),
    this.songId = const Value.absent(),
    required String type,
    required String difficulty,
    required int achievement,
    this.dxScore = const Value.absent(),
    this.dxScoreMax = const Value.absent(),
    this.fc = const Value.absent(),
    this.fs = const Value.absent(),
    this.isNewBest = const Value.absent(),
    this.constantAtPlay = const Value.absent(),
    required String rawTitle,
    this.rawCategory = const Value.absent(),
    this.rawLevel = const Value.absent(),
    this.rawImageName = const Value.absent(),
    required DateTime importedAt,
  }) : region = Value(region),
       playedAt = Value(playedAt),
       type = Value(type),
       difficulty = Value(difficulty),
       achievement = Value(achievement),
       rawTitle = Value(rawTitle),
       importedAt = Value(importedAt);
  static Insertable<DbPlay> custom({
    Expression<int>? id,
    Expression<String>? region,
    Expression<DateTime>? playedAt,
    Expression<int>? track,
    Expression<String>? songId,
    Expression<String>? type,
    Expression<String>? difficulty,
    Expression<int>? achievement,
    Expression<int>? dxScore,
    Expression<int>? dxScoreMax,
    Expression<String>? fc,
    Expression<String>? fs,
    Expression<bool>? isNewBest,
    Expression<double>? constantAtPlay,
    Expression<String>? rawTitle,
    Expression<String>? rawCategory,
    Expression<String>? rawLevel,
    Expression<String>? rawImageName,
    Expression<DateTime>? importedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (region != null) 'region': region,
      if (playedAt != null) 'played_at': playedAt,
      if (track != null) 'track': track,
      if (songId != null) 'song_id': songId,
      if (type != null) 'type': type,
      if (difficulty != null) 'difficulty': difficulty,
      if (achievement != null) 'achievement': achievement,
      if (dxScore != null) 'dx_score': dxScore,
      if (dxScoreMax != null) 'dx_score_max': dxScoreMax,
      if (fc != null) 'fc': fc,
      if (fs != null) 'fs': fs,
      if (isNewBest != null) 'is_new_best': isNewBest,
      if (constantAtPlay != null) 'constant_at_play': constantAtPlay,
      if (rawTitle != null) 'raw_title': rawTitle,
      if (rawCategory != null) 'raw_category': rawCategory,
      if (rawLevel != null) 'raw_level': rawLevel,
      if (rawImageName != null) 'raw_image_name': rawImageName,
      if (importedAt != null) 'imported_at': importedAt,
    });
  }

  PlaysCompanion copyWith({
    Value<int>? id,
    Value<String>? region,
    Value<DateTime>? playedAt,
    Value<int>? track,
    Value<String?>? songId,
    Value<String>? type,
    Value<String>? difficulty,
    Value<int>? achievement,
    Value<int?>? dxScore,
    Value<int?>? dxScoreMax,
    Value<String?>? fc,
    Value<String?>? fs,
    Value<bool>? isNewBest,
    Value<double?>? constantAtPlay,
    Value<String>? rawTitle,
    Value<String?>? rawCategory,
    Value<String?>? rawLevel,
    Value<String?>? rawImageName,
    Value<DateTime>? importedAt,
  }) {
    return PlaysCompanion(
      id: id ?? this.id,
      region: region ?? this.region,
      playedAt: playedAt ?? this.playedAt,
      track: track ?? this.track,
      songId: songId ?? this.songId,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      achievement: achievement ?? this.achievement,
      dxScore: dxScore ?? this.dxScore,
      dxScoreMax: dxScoreMax ?? this.dxScoreMax,
      fc: fc ?? this.fc,
      fs: fs ?? this.fs,
      isNewBest: isNewBest ?? this.isNewBest,
      constantAtPlay: constantAtPlay ?? this.constantAtPlay,
      rawTitle: rawTitle ?? this.rawTitle,
      rawCategory: rawCategory ?? this.rawCategory,
      rawLevel: rawLevel ?? this.rawLevel,
      rawImageName: rawImageName ?? this.rawImageName,
      importedAt: importedAt ?? this.importedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (playedAt.present) {
      map['played_at'] = Variable<DateTime>(playedAt.value);
    }
    if (track.present) {
      map['track'] = Variable<int>(track.value);
    }
    if (songId.present) {
      map['song_id'] = Variable<String>(songId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<String>(difficulty.value);
    }
    if (achievement.present) {
      map['achievement'] = Variable<int>(achievement.value);
    }
    if (dxScore.present) {
      map['dx_score'] = Variable<int>(dxScore.value);
    }
    if (dxScoreMax.present) {
      map['dx_score_max'] = Variable<int>(dxScoreMax.value);
    }
    if (fc.present) {
      map['fc'] = Variable<String>(fc.value);
    }
    if (fs.present) {
      map['fs'] = Variable<String>(fs.value);
    }
    if (isNewBest.present) {
      map['is_new_best'] = Variable<bool>(isNewBest.value);
    }
    if (constantAtPlay.present) {
      map['constant_at_play'] = Variable<double>(constantAtPlay.value);
    }
    if (rawTitle.present) {
      map['raw_title'] = Variable<String>(rawTitle.value);
    }
    if (rawCategory.present) {
      map['raw_category'] = Variable<String>(rawCategory.value);
    }
    if (rawLevel.present) {
      map['raw_level'] = Variable<String>(rawLevel.value);
    }
    if (rawImageName.present) {
      map['raw_image_name'] = Variable<String>(rawImageName.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaysCompanion(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('playedAt: $playedAt, ')
          ..write('track: $track, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('achievement: $achievement, ')
          ..write('dxScore: $dxScore, ')
          ..write('dxScoreMax: $dxScoreMax, ')
          ..write('fc: $fc, ')
          ..write('fs: $fs, ')
          ..write('isNewBest: $isNewBest, ')
          ..write('constantAtPlay: $constantAtPlay, ')
          ..write('rawTitle: $rawTitle, ')
          ..write('rawCategory: $rawCategory, ')
          ..write('rawLevel: $rawLevel, ')
          ..write('rawImageName: $rawImageName, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }
}

class $PlayDetailsTable extends PlayDetails
    with TableInfo<$PlayDetailsTable, DbPlayDetail> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlayDetailsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playIdMeta = const VerificationMeta('playId');
  @override
  late final GeneratedColumn<int> playId = GeneratedColumn<int>(
    'play_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tapMeta = const VerificationMeta('tap');
  @override
  late final GeneratedColumn<String> tap = GeneratedColumn<String>(
    'tap',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _holdMeta = const VerificationMeta('hold');
  @override
  late final GeneratedColumn<String> hold = GeneratedColumn<String>(
    'hold',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _slideMeta = const VerificationMeta('slide');
  @override
  late final GeneratedColumn<String> slide = GeneratedColumn<String>(
    'slide',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _touchMeta = const VerificationMeta('touch');
  @override
  late final GeneratedColumn<String> touch = GeneratedColumn<String>(
    'touch',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _breaksMeta = const VerificationMeta('breaks');
  @override
  late final GeneratedColumn<String> breaks = GeneratedColumn<String>(
    'breaks',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fastMeta = const VerificationMeta('fast');
  @override
  late final GeneratedColumn<int> fast = GeneratedColumn<int>(
    'fast',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lateMeta = const VerificationMeta('late');
  @override
  late final GeneratedColumn<int> late = GeneratedColumn<int>(
    'late',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxComboMeta = const VerificationMeta(
    'maxCombo',
  );
  @override
  late final GeneratedColumn<int> maxCombo = GeneratedColumn<int>(
    'max_combo',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxComboTotalMeta = const VerificationMeta(
    'maxComboTotal',
  );
  @override
  late final GeneratedColumn<int> maxComboTotal = GeneratedColumn<int>(
    'max_combo_total',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxSyncMeta = const VerificationMeta(
    'maxSync',
  );
  @override
  late final GeneratedColumn<int> maxSync = GeneratedColumn<int>(
    'max_sync',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxSyncTotalMeta = const VerificationMeta(
    'maxSyncTotal',
  );
  @override
  late final GeneratedColumn<int> maxSyncTotal = GeneratedColumn<int>(
    'max_sync_total',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    playId,
    tap,
    hold,
    slide,
    touch,
    breaks,
    fast,
    late,
    maxCombo,
    maxComboTotal,
    maxSync,
    maxSyncTotal,
    fetchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'play_details';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbPlayDetail> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('play_id')) {
      context.handle(
        _playIdMeta,
        playId.isAcceptableOrUnknown(data['play_id']!, _playIdMeta),
      );
    }
    if (data.containsKey('tap')) {
      context.handle(
        _tapMeta,
        tap.isAcceptableOrUnknown(data['tap']!, _tapMeta),
      );
    }
    if (data.containsKey('hold')) {
      context.handle(
        _holdMeta,
        hold.isAcceptableOrUnknown(data['hold']!, _holdMeta),
      );
    }
    if (data.containsKey('slide')) {
      context.handle(
        _slideMeta,
        slide.isAcceptableOrUnknown(data['slide']!, _slideMeta),
      );
    }
    if (data.containsKey('touch')) {
      context.handle(
        _touchMeta,
        touch.isAcceptableOrUnknown(data['touch']!, _touchMeta),
      );
    }
    if (data.containsKey('breaks')) {
      context.handle(
        _breaksMeta,
        breaks.isAcceptableOrUnknown(data['breaks']!, _breaksMeta),
      );
    }
    if (data.containsKey('fast')) {
      context.handle(
        _fastMeta,
        fast.isAcceptableOrUnknown(data['fast']!, _fastMeta),
      );
    }
    if (data.containsKey('late')) {
      context.handle(
        _lateMeta,
        late.isAcceptableOrUnknown(data['late']!, _lateMeta),
      );
    }
    if (data.containsKey('max_combo')) {
      context.handle(
        _maxComboMeta,
        maxCombo.isAcceptableOrUnknown(data['max_combo']!, _maxComboMeta),
      );
    }
    if (data.containsKey('max_combo_total')) {
      context.handle(
        _maxComboTotalMeta,
        maxComboTotal.isAcceptableOrUnknown(
          data['max_combo_total']!,
          _maxComboTotalMeta,
        ),
      );
    }
    if (data.containsKey('max_sync')) {
      context.handle(
        _maxSyncMeta,
        maxSync.isAcceptableOrUnknown(data['max_sync']!, _maxSyncMeta),
      );
    }
    if (data.containsKey('max_sync_total')) {
      context.handle(
        _maxSyncTotalMeta,
        maxSyncTotal.isAcceptableOrUnknown(
          data['max_sync_total']!,
          _maxSyncTotalMeta,
        ),
      );
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playId};
  @override
  DbPlayDetail map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbPlayDetail(
      playId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_id'],
      )!,
      tap: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tap'],
      ),
      hold: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hold'],
      ),
      slide: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slide'],
      ),
      touch: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}touch'],
      ),
      breaks: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}breaks'],
      ),
      fast: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fast'],
      ),
      late: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}late'],
      ),
      maxCombo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_combo'],
      ),
      maxComboTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_combo_total'],
      ),
      maxSync: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_sync'],
      ),
      maxSyncTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_sync_total'],
      ),
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $PlayDetailsTable createAlias(String alias) {
    return $PlayDetailsTable(attachedDatabase, alias);
  }
}

class DbPlayDetail extends DataClass implements Insertable<DbPlayDetail> {
  /// `plays.id`
  final int playId;

  /// 五種音符各一欄，存 `CP,P,GREAT,GOOD,MISS`，例如 `156,127,24,2,3`；
  /// 譜面沒有這種音符是 null
  final String? tap;
  final String? hold;
  final String? slide;
  final String? touch;
  final String? breaks;
  final int? fast;
  final int? late;
  final int? maxCombo;
  final int? maxComboTotal;

  /// 一個人玩的時候沒有
  final int? maxSync;
  final int? maxSyncTotal;
  final DateTime fetchedAt;
  const DbPlayDetail({
    required this.playId,
    this.tap,
    this.hold,
    this.slide,
    this.touch,
    this.breaks,
    this.fast,
    this.late,
    this.maxCombo,
    this.maxComboTotal,
    this.maxSync,
    this.maxSyncTotal,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['play_id'] = Variable<int>(playId);
    if (!nullToAbsent || tap != null) {
      map['tap'] = Variable<String>(tap);
    }
    if (!nullToAbsent || hold != null) {
      map['hold'] = Variable<String>(hold);
    }
    if (!nullToAbsent || slide != null) {
      map['slide'] = Variable<String>(slide);
    }
    if (!nullToAbsent || touch != null) {
      map['touch'] = Variable<String>(touch);
    }
    if (!nullToAbsent || breaks != null) {
      map['breaks'] = Variable<String>(breaks);
    }
    if (!nullToAbsent || fast != null) {
      map['fast'] = Variable<int>(fast);
    }
    if (!nullToAbsent || late != null) {
      map['late'] = Variable<int>(late);
    }
    if (!nullToAbsent || maxCombo != null) {
      map['max_combo'] = Variable<int>(maxCombo);
    }
    if (!nullToAbsent || maxComboTotal != null) {
      map['max_combo_total'] = Variable<int>(maxComboTotal);
    }
    if (!nullToAbsent || maxSync != null) {
      map['max_sync'] = Variable<int>(maxSync);
    }
    if (!nullToAbsent || maxSyncTotal != null) {
      map['max_sync_total'] = Variable<int>(maxSyncTotal);
    }
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  PlayDetailsCompanion toCompanion(bool nullToAbsent) {
    return PlayDetailsCompanion(
      playId: Value(playId),
      tap: tap == null && nullToAbsent ? const Value.absent() : Value(tap),
      hold: hold == null && nullToAbsent ? const Value.absent() : Value(hold),
      slide: slide == null && nullToAbsent
          ? const Value.absent()
          : Value(slide),
      touch: touch == null && nullToAbsent
          ? const Value.absent()
          : Value(touch),
      breaks: breaks == null && nullToAbsent
          ? const Value.absent()
          : Value(breaks),
      fast: fast == null && nullToAbsent ? const Value.absent() : Value(fast),
      late: late == null && nullToAbsent ? const Value.absent() : Value(late),
      maxCombo: maxCombo == null && nullToAbsent
          ? const Value.absent()
          : Value(maxCombo),
      maxComboTotal: maxComboTotal == null && nullToAbsent
          ? const Value.absent()
          : Value(maxComboTotal),
      maxSync: maxSync == null && nullToAbsent
          ? const Value.absent()
          : Value(maxSync),
      maxSyncTotal: maxSyncTotal == null && nullToAbsent
          ? const Value.absent()
          : Value(maxSyncTotal),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory DbPlayDetail.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbPlayDetail(
      playId: serializer.fromJson<int>(json['playId']),
      tap: serializer.fromJson<String?>(json['tap']),
      hold: serializer.fromJson<String?>(json['hold']),
      slide: serializer.fromJson<String?>(json['slide']),
      touch: serializer.fromJson<String?>(json['touch']),
      breaks: serializer.fromJson<String?>(json['breaks']),
      fast: serializer.fromJson<int?>(json['fast']),
      late: serializer.fromJson<int?>(json['late']),
      maxCombo: serializer.fromJson<int?>(json['maxCombo']),
      maxComboTotal: serializer.fromJson<int?>(json['maxComboTotal']),
      maxSync: serializer.fromJson<int?>(json['maxSync']),
      maxSyncTotal: serializer.fromJson<int?>(json['maxSyncTotal']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playId': serializer.toJson<int>(playId),
      'tap': serializer.toJson<String?>(tap),
      'hold': serializer.toJson<String?>(hold),
      'slide': serializer.toJson<String?>(slide),
      'touch': serializer.toJson<String?>(touch),
      'breaks': serializer.toJson<String?>(breaks),
      'fast': serializer.toJson<int?>(fast),
      'late': serializer.toJson<int?>(late),
      'maxCombo': serializer.toJson<int?>(maxCombo),
      'maxComboTotal': serializer.toJson<int?>(maxComboTotal),
      'maxSync': serializer.toJson<int?>(maxSync),
      'maxSyncTotal': serializer.toJson<int?>(maxSyncTotal),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  DbPlayDetail copyWith({
    int? playId,
    Value<String?> tap = const Value.absent(),
    Value<String?> hold = const Value.absent(),
    Value<String?> slide = const Value.absent(),
    Value<String?> touch = const Value.absent(),
    Value<String?> breaks = const Value.absent(),
    Value<int?> fast = const Value.absent(),
    Value<int?> late = const Value.absent(),
    Value<int?> maxCombo = const Value.absent(),
    Value<int?> maxComboTotal = const Value.absent(),
    Value<int?> maxSync = const Value.absent(),
    Value<int?> maxSyncTotal = const Value.absent(),
    DateTime? fetchedAt,
  }) => DbPlayDetail(
    playId: playId ?? this.playId,
    tap: tap.present ? tap.value : this.tap,
    hold: hold.present ? hold.value : this.hold,
    slide: slide.present ? slide.value : this.slide,
    touch: touch.present ? touch.value : this.touch,
    breaks: breaks.present ? breaks.value : this.breaks,
    fast: fast.present ? fast.value : this.fast,
    late: late.present ? late.value : this.late,
    maxCombo: maxCombo.present ? maxCombo.value : this.maxCombo,
    maxComboTotal: maxComboTotal.present
        ? maxComboTotal.value
        : this.maxComboTotal,
    maxSync: maxSync.present ? maxSync.value : this.maxSync,
    maxSyncTotal: maxSyncTotal.present ? maxSyncTotal.value : this.maxSyncTotal,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  DbPlayDetail copyWithCompanion(PlayDetailsCompanion data) {
    return DbPlayDetail(
      playId: data.playId.present ? data.playId.value : this.playId,
      tap: data.tap.present ? data.tap.value : this.tap,
      hold: data.hold.present ? data.hold.value : this.hold,
      slide: data.slide.present ? data.slide.value : this.slide,
      touch: data.touch.present ? data.touch.value : this.touch,
      breaks: data.breaks.present ? data.breaks.value : this.breaks,
      fast: data.fast.present ? data.fast.value : this.fast,
      late: data.late.present ? data.late.value : this.late,
      maxCombo: data.maxCombo.present ? data.maxCombo.value : this.maxCombo,
      maxComboTotal: data.maxComboTotal.present
          ? data.maxComboTotal.value
          : this.maxComboTotal,
      maxSync: data.maxSync.present ? data.maxSync.value : this.maxSync,
      maxSyncTotal: data.maxSyncTotal.present
          ? data.maxSyncTotal.value
          : this.maxSyncTotal,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbPlayDetail(')
          ..write('playId: $playId, ')
          ..write('tap: $tap, ')
          ..write('hold: $hold, ')
          ..write('slide: $slide, ')
          ..write('touch: $touch, ')
          ..write('breaks: $breaks, ')
          ..write('fast: $fast, ')
          ..write('late: $late, ')
          ..write('maxCombo: $maxCombo, ')
          ..write('maxComboTotal: $maxComboTotal, ')
          ..write('maxSync: $maxSync, ')
          ..write('maxSyncTotal: $maxSyncTotal, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    playId,
    tap,
    hold,
    slide,
    touch,
    breaks,
    fast,
    late,
    maxCombo,
    maxComboTotal,
    maxSync,
    maxSyncTotal,
    fetchedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbPlayDetail &&
          other.playId == this.playId &&
          other.tap == this.tap &&
          other.hold == this.hold &&
          other.slide == this.slide &&
          other.touch == this.touch &&
          other.breaks == this.breaks &&
          other.fast == this.fast &&
          other.late == this.late &&
          other.maxCombo == this.maxCombo &&
          other.maxComboTotal == this.maxComboTotal &&
          other.maxSync == this.maxSync &&
          other.maxSyncTotal == this.maxSyncTotal &&
          other.fetchedAt == this.fetchedAt);
}

class PlayDetailsCompanion extends UpdateCompanion<DbPlayDetail> {
  final Value<int> playId;
  final Value<String?> tap;
  final Value<String?> hold;
  final Value<String?> slide;
  final Value<String?> touch;
  final Value<String?> breaks;
  final Value<int?> fast;
  final Value<int?> late;
  final Value<int?> maxCombo;
  final Value<int?> maxComboTotal;
  final Value<int?> maxSync;
  final Value<int?> maxSyncTotal;
  final Value<DateTime> fetchedAt;
  const PlayDetailsCompanion({
    this.playId = const Value.absent(),
    this.tap = const Value.absent(),
    this.hold = const Value.absent(),
    this.slide = const Value.absent(),
    this.touch = const Value.absent(),
    this.breaks = const Value.absent(),
    this.fast = const Value.absent(),
    this.late = const Value.absent(),
    this.maxCombo = const Value.absent(),
    this.maxComboTotal = const Value.absent(),
    this.maxSync = const Value.absent(),
    this.maxSyncTotal = const Value.absent(),
    this.fetchedAt = const Value.absent(),
  });
  PlayDetailsCompanion.insert({
    this.playId = const Value.absent(),
    this.tap = const Value.absent(),
    this.hold = const Value.absent(),
    this.slide = const Value.absent(),
    this.touch = const Value.absent(),
    this.breaks = const Value.absent(),
    this.fast = const Value.absent(),
    this.late = const Value.absent(),
    this.maxCombo = const Value.absent(),
    this.maxComboTotal = const Value.absent(),
    this.maxSync = const Value.absent(),
    this.maxSyncTotal = const Value.absent(),
    required DateTime fetchedAt,
  }) : fetchedAt = Value(fetchedAt);
  static Insertable<DbPlayDetail> custom({
    Expression<int>? playId,
    Expression<String>? tap,
    Expression<String>? hold,
    Expression<String>? slide,
    Expression<String>? touch,
    Expression<String>? breaks,
    Expression<int>? fast,
    Expression<int>? late,
    Expression<int>? maxCombo,
    Expression<int>? maxComboTotal,
    Expression<int>? maxSync,
    Expression<int>? maxSyncTotal,
    Expression<DateTime>? fetchedAt,
  }) {
    return RawValuesInsertable({
      if (playId != null) 'play_id': playId,
      if (tap != null) 'tap': tap,
      if (hold != null) 'hold': hold,
      if (slide != null) 'slide': slide,
      if (touch != null) 'touch': touch,
      if (breaks != null) 'breaks': breaks,
      if (fast != null) 'fast': fast,
      if (late != null) 'late': late,
      if (maxCombo != null) 'max_combo': maxCombo,
      if (maxComboTotal != null) 'max_combo_total': maxComboTotal,
      if (maxSync != null) 'max_sync': maxSync,
      if (maxSyncTotal != null) 'max_sync_total': maxSyncTotal,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
    });
  }

  PlayDetailsCompanion copyWith({
    Value<int>? playId,
    Value<String?>? tap,
    Value<String?>? hold,
    Value<String?>? slide,
    Value<String?>? touch,
    Value<String?>? breaks,
    Value<int?>? fast,
    Value<int?>? late,
    Value<int?>? maxCombo,
    Value<int?>? maxComboTotal,
    Value<int?>? maxSync,
    Value<int?>? maxSyncTotal,
    Value<DateTime>? fetchedAt,
  }) {
    return PlayDetailsCompanion(
      playId: playId ?? this.playId,
      tap: tap ?? this.tap,
      hold: hold ?? this.hold,
      slide: slide ?? this.slide,
      touch: touch ?? this.touch,
      breaks: breaks ?? this.breaks,
      fast: fast ?? this.fast,
      late: late ?? this.late,
      maxCombo: maxCombo ?? this.maxCombo,
      maxComboTotal: maxComboTotal ?? this.maxComboTotal,
      maxSync: maxSync ?? this.maxSync,
      maxSyncTotal: maxSyncTotal ?? this.maxSyncTotal,
      fetchedAt: fetchedAt ?? this.fetchedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playId.present) {
      map['play_id'] = Variable<int>(playId.value);
    }
    if (tap.present) {
      map['tap'] = Variable<String>(tap.value);
    }
    if (hold.present) {
      map['hold'] = Variable<String>(hold.value);
    }
    if (slide.present) {
      map['slide'] = Variable<String>(slide.value);
    }
    if (touch.present) {
      map['touch'] = Variable<String>(touch.value);
    }
    if (breaks.present) {
      map['breaks'] = Variable<String>(breaks.value);
    }
    if (fast.present) {
      map['fast'] = Variable<int>(fast.value);
    }
    if (late.present) {
      map['late'] = Variable<int>(late.value);
    }
    if (maxCombo.present) {
      map['max_combo'] = Variable<int>(maxCombo.value);
    }
    if (maxComboTotal.present) {
      map['max_combo_total'] = Variable<int>(maxComboTotal.value);
    }
    if (maxSync.present) {
      map['max_sync'] = Variable<int>(maxSync.value);
    }
    if (maxSyncTotal.present) {
      map['max_sync_total'] = Variable<int>(maxSyncTotal.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlayDetailsCompanion(')
          ..write('playId: $playId, ')
          ..write('tap: $tap, ')
          ..write('hold: $hold, ')
          ..write('slide: $slide, ')
          ..write('touch: $touch, ')
          ..write('breaks: $breaks, ')
          ..write('fast: $fast, ')
          ..write('late: $late, ')
          ..write('maxCombo: $maxCombo, ')
          ..write('maxComboTotal: $maxComboTotal, ')
          ..write('maxSync: $maxSync, ')
          ..write('maxSyncTotal: $maxSyncTotal, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }
}

class $RatingSnapshotsTable extends RatingSnapshots
    with TableInfo<$RatingSnapshotsTable, DbRatingSnapshot> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RatingSnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _takenAtMeta = const VerificationMeta(
    'takenAt',
  );
  @override
  late final GeneratedColumn<DateTime> takenAt = GeneratedColumn<DateTime>(
    'taken_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalMeta = const VerificationMeta('total');
  @override
  late final GeneratedColumn<int> total = GeneratedColumn<int>(
    'total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _newTotalMeta = const VerificationMeta(
    'newTotal',
  );
  @override
  late final GeneratedColumn<int> newTotal = GeneratedColumn<int>(
    'new_total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _oldTotalMeta = const VerificationMeta(
    'oldTotal',
  );
  @override
  late final GeneratedColumn<int> oldTotal = GeneratedColumn<int>(
    'old_total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _officialRatingMeta = const VerificationMeta(
    'officialRating',
  );
  @override
  late final GeneratedColumn<int> officialRating = GeneratedColumn<int>(
    'official_rating',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _catalogDataVersionMeta =
      const VerificationMeta('catalogDataVersion');
  @override
  late final GeneratedColumn<String> catalogDataVersion =
      GeneratedColumn<String>(
        'catalog_data_version',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    region,
    takenAt,
    total,
    newTotal,
    oldTotal,
    officialRating,
    catalogDataVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rating_snapshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbRatingSnapshot> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('taken_at')) {
      context.handle(
        _takenAtMeta,
        takenAt.isAcceptableOrUnknown(data['taken_at']!, _takenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_takenAtMeta);
    }
    if (data.containsKey('total')) {
      context.handle(
        _totalMeta,
        total.isAcceptableOrUnknown(data['total']!, _totalMeta),
      );
    } else if (isInserting) {
      context.missing(_totalMeta);
    }
    if (data.containsKey('new_total')) {
      context.handle(
        _newTotalMeta,
        newTotal.isAcceptableOrUnknown(data['new_total']!, _newTotalMeta),
      );
    } else if (isInserting) {
      context.missing(_newTotalMeta);
    }
    if (data.containsKey('old_total')) {
      context.handle(
        _oldTotalMeta,
        oldTotal.isAcceptableOrUnknown(data['old_total']!, _oldTotalMeta),
      );
    } else if (isInserting) {
      context.missing(_oldTotalMeta);
    }
    if (data.containsKey('official_rating')) {
      context.handle(
        _officialRatingMeta,
        officialRating.isAcceptableOrUnknown(
          data['official_rating']!,
          _officialRatingMeta,
        ),
      );
    }
    if (data.containsKey('catalog_data_version')) {
      context.handle(
        _catalogDataVersionMeta,
        catalogDataVersion.isAcceptableOrUnknown(
          data['catalog_data_version']!,
          _catalogDataVersionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DbRatingSnapshot map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbRatingSnapshot(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      takenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}taken_at'],
      )!,
      total: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total'],
      )!,
      newTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}new_total'],
      )!,
      oldTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}old_total'],
      )!,
      officialRating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}official_rating'],
      ),
      catalogDataVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catalog_data_version'],
      ),
    );
  }

  @override
  $RatingSnapshotsTable createAlias(String alias) {
    return $RatingSnapshotsTable(attachedDatabase, alias);
  }
}

class DbRatingSnapshot extends DataClass
    implements Insertable<DbRatingSnapshot> {
  final int id;

  /// 哪一區的帳號（`NetRegion.name`）
  final String region;
  final DateTime takenAt;
  final int total;
  final int newTotal;
  final int oldTotal;

  /// 官方頁面顯示的 Rating（拿來核對，可不填）
  final int? officialRating;

  /// 計算時用的目錄版本（`catalog_meta.data_version`）
  final String? catalogDataVersion;
  const DbRatingSnapshot({
    required this.id,
    required this.region,
    required this.takenAt,
    required this.total,
    required this.newTotal,
    required this.oldTotal,
    this.officialRating,
    this.catalogDataVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['region'] = Variable<String>(region);
    map['taken_at'] = Variable<DateTime>(takenAt);
    map['total'] = Variable<int>(total);
    map['new_total'] = Variable<int>(newTotal);
    map['old_total'] = Variable<int>(oldTotal);
    if (!nullToAbsent || officialRating != null) {
      map['official_rating'] = Variable<int>(officialRating);
    }
    if (!nullToAbsent || catalogDataVersion != null) {
      map['catalog_data_version'] = Variable<String>(catalogDataVersion);
    }
    return map;
  }

  RatingSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return RatingSnapshotsCompanion(
      id: Value(id),
      region: Value(region),
      takenAt: Value(takenAt),
      total: Value(total),
      newTotal: Value(newTotal),
      oldTotal: Value(oldTotal),
      officialRating: officialRating == null && nullToAbsent
          ? const Value.absent()
          : Value(officialRating),
      catalogDataVersion: catalogDataVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(catalogDataVersion),
    );
  }

  factory DbRatingSnapshot.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbRatingSnapshot(
      id: serializer.fromJson<int>(json['id']),
      region: serializer.fromJson<String>(json['region']),
      takenAt: serializer.fromJson<DateTime>(json['takenAt']),
      total: serializer.fromJson<int>(json['total']),
      newTotal: serializer.fromJson<int>(json['newTotal']),
      oldTotal: serializer.fromJson<int>(json['oldTotal']),
      officialRating: serializer.fromJson<int?>(json['officialRating']),
      catalogDataVersion: serializer.fromJson<String?>(
        json['catalogDataVersion'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'region': serializer.toJson<String>(region),
      'takenAt': serializer.toJson<DateTime>(takenAt),
      'total': serializer.toJson<int>(total),
      'newTotal': serializer.toJson<int>(newTotal),
      'oldTotal': serializer.toJson<int>(oldTotal),
      'officialRating': serializer.toJson<int?>(officialRating),
      'catalogDataVersion': serializer.toJson<String?>(catalogDataVersion),
    };
  }

  DbRatingSnapshot copyWith({
    int? id,
    String? region,
    DateTime? takenAt,
    int? total,
    int? newTotal,
    int? oldTotal,
    Value<int?> officialRating = const Value.absent(),
    Value<String?> catalogDataVersion = const Value.absent(),
  }) => DbRatingSnapshot(
    id: id ?? this.id,
    region: region ?? this.region,
    takenAt: takenAt ?? this.takenAt,
    total: total ?? this.total,
    newTotal: newTotal ?? this.newTotal,
    oldTotal: oldTotal ?? this.oldTotal,
    officialRating: officialRating.present
        ? officialRating.value
        : this.officialRating,
    catalogDataVersion: catalogDataVersion.present
        ? catalogDataVersion.value
        : this.catalogDataVersion,
  );
  DbRatingSnapshot copyWithCompanion(RatingSnapshotsCompanion data) {
    return DbRatingSnapshot(
      id: data.id.present ? data.id.value : this.id,
      region: data.region.present ? data.region.value : this.region,
      takenAt: data.takenAt.present ? data.takenAt.value : this.takenAt,
      total: data.total.present ? data.total.value : this.total,
      newTotal: data.newTotal.present ? data.newTotal.value : this.newTotal,
      oldTotal: data.oldTotal.present ? data.oldTotal.value : this.oldTotal,
      officialRating: data.officialRating.present
          ? data.officialRating.value
          : this.officialRating,
      catalogDataVersion: data.catalogDataVersion.present
          ? data.catalogDataVersion.value
          : this.catalogDataVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbRatingSnapshot(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('takenAt: $takenAt, ')
          ..write('total: $total, ')
          ..write('newTotal: $newTotal, ')
          ..write('oldTotal: $oldTotal, ')
          ..write('officialRating: $officialRating, ')
          ..write('catalogDataVersion: $catalogDataVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    region,
    takenAt,
    total,
    newTotal,
    oldTotal,
    officialRating,
    catalogDataVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbRatingSnapshot &&
          other.id == this.id &&
          other.region == this.region &&
          other.takenAt == this.takenAt &&
          other.total == this.total &&
          other.newTotal == this.newTotal &&
          other.oldTotal == this.oldTotal &&
          other.officialRating == this.officialRating &&
          other.catalogDataVersion == this.catalogDataVersion);
}

class RatingSnapshotsCompanion extends UpdateCompanion<DbRatingSnapshot> {
  final Value<int> id;
  final Value<String> region;
  final Value<DateTime> takenAt;
  final Value<int> total;
  final Value<int> newTotal;
  final Value<int> oldTotal;
  final Value<int?> officialRating;
  final Value<String?> catalogDataVersion;
  const RatingSnapshotsCompanion({
    this.id = const Value.absent(),
    this.region = const Value.absent(),
    this.takenAt = const Value.absent(),
    this.total = const Value.absent(),
    this.newTotal = const Value.absent(),
    this.oldTotal = const Value.absent(),
    this.officialRating = const Value.absent(),
    this.catalogDataVersion = const Value.absent(),
  });
  RatingSnapshotsCompanion.insert({
    this.id = const Value.absent(),
    required String region,
    required DateTime takenAt,
    required int total,
    required int newTotal,
    required int oldTotal,
    this.officialRating = const Value.absent(),
    this.catalogDataVersion = const Value.absent(),
  }) : region = Value(region),
       takenAt = Value(takenAt),
       total = Value(total),
       newTotal = Value(newTotal),
       oldTotal = Value(oldTotal);
  static Insertable<DbRatingSnapshot> custom({
    Expression<int>? id,
    Expression<String>? region,
    Expression<DateTime>? takenAt,
    Expression<int>? total,
    Expression<int>? newTotal,
    Expression<int>? oldTotal,
    Expression<int>? officialRating,
    Expression<String>? catalogDataVersion,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (region != null) 'region': region,
      if (takenAt != null) 'taken_at': takenAt,
      if (total != null) 'total': total,
      if (newTotal != null) 'new_total': newTotal,
      if (oldTotal != null) 'old_total': oldTotal,
      if (officialRating != null) 'official_rating': officialRating,
      if (catalogDataVersion != null)
        'catalog_data_version': catalogDataVersion,
    });
  }

  RatingSnapshotsCompanion copyWith({
    Value<int>? id,
    Value<String>? region,
    Value<DateTime>? takenAt,
    Value<int>? total,
    Value<int>? newTotal,
    Value<int>? oldTotal,
    Value<int?>? officialRating,
    Value<String?>? catalogDataVersion,
  }) {
    return RatingSnapshotsCompanion(
      id: id ?? this.id,
      region: region ?? this.region,
      takenAt: takenAt ?? this.takenAt,
      total: total ?? this.total,
      newTotal: newTotal ?? this.newTotal,
      oldTotal: oldTotal ?? this.oldTotal,
      officialRating: officialRating ?? this.officialRating,
      catalogDataVersion: catalogDataVersion ?? this.catalogDataVersion,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (takenAt.present) {
      map['taken_at'] = Variable<DateTime>(takenAt.value);
    }
    if (total.present) {
      map['total'] = Variable<int>(total.value);
    }
    if (newTotal.present) {
      map['new_total'] = Variable<int>(newTotal.value);
    }
    if (oldTotal.present) {
      map['old_total'] = Variable<int>(oldTotal.value);
    }
    if (officialRating.present) {
      map['official_rating'] = Variable<int>(officialRating.value);
    }
    if (catalogDataVersion.present) {
      map['catalog_data_version'] = Variable<String>(catalogDataVersion.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RatingSnapshotsCompanion(')
          ..write('id: $id, ')
          ..write('region: $region, ')
          ..write('takenAt: $takenAt, ')
          ..write('total: $total, ')
          ..write('newTotal: $newTotal, ')
          ..write('oldTotal: $oldTotal, ')
          ..write('officialRating: $officialRating, ')
          ..write('catalogDataVersion: $catalogDataVersion')
          ..write(')'))
        .toString();
  }
}

class $PlayerProfilesTable extends PlayerProfiles
    with TableInfo<$PlayerProfilesTable, DbPlayerProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlayerProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _officialRatingMeta = const VerificationMeta(
    'officialRating',
  );
  @override
  late final GeneratedColumn<int> officialRating = GeneratedColumn<int>(
    'official_rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    region,
    name,
    title,
    officialRating,
    fetchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'player_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbPlayerProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('official_rating')) {
      context.handle(
        _officialRatingMeta,
        officialRating.isAcceptableOrUnknown(
          data['official_rating']!,
          _officialRatingMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_officialRatingMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {region};
  @override
  DbPlayerProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbPlayerProfile(
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      officialRating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}official_rating'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $PlayerProfilesTable createAlias(String alias) {
    return $PlayerProfilesTable(attachedDatabase, alias);
  }
}

class DbPlayerProfile extends DataClass implements Insertable<DbPlayerProfile> {
  /// 哪一區的帳號（`NetRegion.name`）
  final String region;
  final String name;

  /// 稱號，頁面上讀不到是 null
  final String? title;

  /// 官方頁面顯示的 Rating
  final int officialRating;
  final DateTime fetchedAt;
  const DbPlayerProfile({
    required this.region,
    required this.name,
    this.title,
    required this.officialRating,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['region'] = Variable<String>(region);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['official_rating'] = Variable<int>(officialRating);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  PlayerProfilesCompanion toCompanion(bool nullToAbsent) {
    return PlayerProfilesCompanion(
      region: Value(region),
      name: Value(name),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      officialRating: Value(officialRating),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory DbPlayerProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbPlayerProfile(
      region: serializer.fromJson<String>(json['region']),
      name: serializer.fromJson<String>(json['name']),
      title: serializer.fromJson<String?>(json['title']),
      officialRating: serializer.fromJson<int>(json['officialRating']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'region': serializer.toJson<String>(region),
      'name': serializer.toJson<String>(name),
      'title': serializer.toJson<String?>(title),
      'officialRating': serializer.toJson<int>(officialRating),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  DbPlayerProfile copyWith({
    String? region,
    String? name,
    Value<String?> title = const Value.absent(),
    int? officialRating,
    DateTime? fetchedAt,
  }) => DbPlayerProfile(
    region: region ?? this.region,
    name: name ?? this.name,
    title: title.present ? title.value : this.title,
    officialRating: officialRating ?? this.officialRating,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  DbPlayerProfile copyWithCompanion(PlayerProfilesCompanion data) {
    return DbPlayerProfile(
      region: data.region.present ? data.region.value : this.region,
      name: data.name.present ? data.name.value : this.name,
      title: data.title.present ? data.title.value : this.title,
      officialRating: data.officialRating.present
          ? data.officialRating.value
          : this.officialRating,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbPlayerProfile(')
          ..write('region: $region, ')
          ..write('name: $name, ')
          ..write('title: $title, ')
          ..write('officialRating: $officialRating, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(region, name, title, officialRating, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbPlayerProfile &&
          other.region == this.region &&
          other.name == this.name &&
          other.title == this.title &&
          other.officialRating == this.officialRating &&
          other.fetchedAt == this.fetchedAt);
}

class PlayerProfilesCompanion extends UpdateCompanion<DbPlayerProfile> {
  final Value<String> region;
  final Value<String> name;
  final Value<String?> title;
  final Value<int> officialRating;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const PlayerProfilesCompanion({
    this.region = const Value.absent(),
    this.name = const Value.absent(),
    this.title = const Value.absent(),
    this.officialRating = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlayerProfilesCompanion.insert({
    required String region,
    required String name,
    this.title = const Value.absent(),
    required int officialRating,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : region = Value(region),
       name = Value(name),
       officialRating = Value(officialRating),
       fetchedAt = Value(fetchedAt);
  static Insertable<DbPlayerProfile> custom({
    Expression<String>? region,
    Expression<String>? name,
    Expression<String>? title,
    Expression<int>? officialRating,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (region != null) 'region': region,
      if (name != null) 'name': name,
      if (title != null) 'title': title,
      if (officialRating != null) 'official_rating': officialRating,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlayerProfilesCompanion copyWith({
    Value<String>? region,
    Value<String>? name,
    Value<String?>? title,
    Value<int>? officialRating,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return PlayerProfilesCompanion(
      region: region ?? this.region,
      name: name ?? this.name,
      title: title ?? this.title,
      officialRating: officialRating ?? this.officialRating,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (officialRating.present) {
      map['official_rating'] = Variable<int>(officialRating.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlayerProfilesCompanion(')
          ..write('region: $region, ')
          ..write('name: $name, ')
          ..write('title: $title, ')
          ..write('officialRating: $officialRating, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChartPlayStatsTable extends ChartPlayStats
    with TableInfo<$ChartPlayStatsTable, DbChartPlayStats> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChartPlayStatsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songIdMeta = const VerificationMeta('songId');
  @override
  late final GeneratedColumn<String> songId = GeneratedColumn<String>(
    'song_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<String> difficulty = GeneratedColumn<String>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playCountMeta = const VerificationMeta(
    'playCount',
  );
  @override
  late final GeneratedColumn<int> playCount = GeneratedColumn<int>(
    'play_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    region,
    songId,
    type,
    difficulty,
    playCount,
    lastPlayedAt,
    fetchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chart_play_stats';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbChartPlayStats> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('song_id')) {
      context.handle(
        _songIdMeta,
        songId.isAcceptableOrUnknown(data['song_id']!, _songIdMeta),
      );
    } else if (isInserting) {
      context.missing(_songIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    } else if (isInserting) {
      context.missing(_difficultyMeta);
    }
    if (data.containsKey('play_count')) {
      context.handle(
        _playCountMeta,
        playCount.isAcceptableOrUnknown(data['play_count']!, _playCountMeta),
      );
    } else if (isInserting) {
      context.missing(_playCountMeta);
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastPlayedAtMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {region, songId, type, difficulty};
  @override
  DbChartPlayStats map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbChartPlayStats(
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      songId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}difficulty'],
      )!,
      playCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_count'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $ChartPlayStatsTable createAlias(String alias) {
    return $ChartPlayStatsTable(attachedDatabase, alias);
  }
}

class DbChartPlayStats extends DataClass
    implements Insertable<DbChartPlayStats> {
  /// 哪一區的帳號（`NetRegion.name`）
  final String region;
  final String songId;
  final String type;
  final String difficulty;

  /// 官方的 PLAY COUNT。有成績也可能是 0（官方沒計到），實機看過
  final int playCount;

  /// 官方的最後遊玩時間，只到分；是整道結束的時間，比 [Plays.playedAt] 晚幾分鐘
  final DateTime lastPlayedAt;
  final DateTime fetchedAt;
  const DbChartPlayStats({
    required this.region,
    required this.songId,
    required this.type,
    required this.difficulty,
    required this.playCount,
    required this.lastPlayedAt,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['region'] = Variable<String>(region);
    map['song_id'] = Variable<String>(songId);
    map['type'] = Variable<String>(type);
    map['difficulty'] = Variable<String>(difficulty);
    map['play_count'] = Variable<int>(playCount);
    map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  ChartPlayStatsCompanion toCompanion(bool nullToAbsent) {
    return ChartPlayStatsCompanion(
      region: Value(region),
      songId: Value(songId),
      type: Value(type),
      difficulty: Value(difficulty),
      playCount: Value(playCount),
      lastPlayedAt: Value(lastPlayedAt),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory DbChartPlayStats.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbChartPlayStats(
      region: serializer.fromJson<String>(json['region']),
      songId: serializer.fromJson<String>(json['songId']),
      type: serializer.fromJson<String>(json['type']),
      difficulty: serializer.fromJson<String>(json['difficulty']),
      playCount: serializer.fromJson<int>(json['playCount']),
      lastPlayedAt: serializer.fromJson<DateTime>(json['lastPlayedAt']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'region': serializer.toJson<String>(region),
      'songId': serializer.toJson<String>(songId),
      'type': serializer.toJson<String>(type),
      'difficulty': serializer.toJson<String>(difficulty),
      'playCount': serializer.toJson<int>(playCount),
      'lastPlayedAt': serializer.toJson<DateTime>(lastPlayedAt),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  DbChartPlayStats copyWith({
    String? region,
    String? songId,
    String? type,
    String? difficulty,
    int? playCount,
    DateTime? lastPlayedAt,
    DateTime? fetchedAt,
  }) => DbChartPlayStats(
    region: region ?? this.region,
    songId: songId ?? this.songId,
    type: type ?? this.type,
    difficulty: difficulty ?? this.difficulty,
    playCount: playCount ?? this.playCount,
    lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  DbChartPlayStats copyWithCompanion(ChartPlayStatsCompanion data) {
    return DbChartPlayStats(
      region: data.region.present ? data.region.value : this.region,
      songId: data.songId.present ? data.songId.value : this.songId,
      type: data.type.present ? data.type.value : this.type,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      playCount: data.playCount.present ? data.playCount.value : this.playCount,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbChartPlayStats(')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    region,
    songId,
    type,
    difficulty,
    playCount,
    lastPlayedAt,
    fetchedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbChartPlayStats &&
          other.region == this.region &&
          other.songId == this.songId &&
          other.type == this.type &&
          other.difficulty == this.difficulty &&
          other.playCount == this.playCount &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.fetchedAt == this.fetchedAt);
}

class ChartPlayStatsCompanion extends UpdateCompanion<DbChartPlayStats> {
  final Value<String> region;
  final Value<String> songId;
  final Value<String> type;
  final Value<String> difficulty;
  final Value<int> playCount;
  final Value<DateTime> lastPlayedAt;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const ChartPlayStatsCompanion({
    this.region = const Value.absent(),
    this.songId = const Value.absent(),
    this.type = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChartPlayStatsCompanion.insert({
    required String region,
    required String songId,
    required String type,
    required String difficulty,
    required int playCount,
    required DateTime lastPlayedAt,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : region = Value(region),
       songId = Value(songId),
       type = Value(type),
       difficulty = Value(difficulty),
       playCount = Value(playCount),
       lastPlayedAt = Value(lastPlayedAt),
       fetchedAt = Value(fetchedAt);
  static Insertable<DbChartPlayStats> custom({
    Expression<String>? region,
    Expression<String>? songId,
    Expression<String>? type,
    Expression<String>? difficulty,
    Expression<int>? playCount,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (region != null) 'region': region,
      if (songId != null) 'song_id': songId,
      if (type != null) 'type': type,
      if (difficulty != null) 'difficulty': difficulty,
      if (playCount != null) 'play_count': playCount,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChartPlayStatsCompanion copyWith({
    Value<String>? region,
    Value<String>? songId,
    Value<String>? type,
    Value<String>? difficulty,
    Value<int>? playCount,
    Value<DateTime>? lastPlayedAt,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return ChartPlayStatsCompanion(
      region: region ?? this.region,
      songId: songId ?? this.songId,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (songId.present) {
      map['song_id'] = Variable<String>(songId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<String>(difficulty.value);
    }
    if (playCount.present) {
      map['play_count'] = Variable<int>(playCount.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChartPlayStatsCompanion(')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('difficulty: $difficulty, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MusicDetailPagesTable extends MusicDetailPages
    with TableInfo<$MusicDetailPagesTable, DbMusicDetailPage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MusicDetailPagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
    'region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songIdMeta = const VerificationMeta('songId');
  @override
  late final GeneratedColumn<String> songId = GeneratedColumn<String>(
    'song_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreChangedMeta = const VerificationMeta(
    'scoreChanged',
  );
  @override
  late final GeneratedColumn<bool> scoreChanged = GeneratedColumn<bool>(
    'score_changed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("score_changed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _skippedAtMeta = const VerificationMeta(
    'skippedAt',
  );
  @override
  late final GeneratedColumn<DateTime> skippedAt = GeneratedColumn<DateTime>(
    'skipped_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    region,
    songId,
    type,
    fetchedAt,
    scoreChanged,
    skippedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'music_detail_pages';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbMusicDetailPage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('region')) {
      context.handle(
        _regionMeta,
        region.isAcceptableOrUnknown(data['region']!, _regionMeta),
      );
    } else if (isInserting) {
      context.missing(_regionMeta);
    }
    if (data.containsKey('song_id')) {
      context.handle(
        _songIdMeta,
        songId.isAcceptableOrUnknown(data['song_id']!, _songIdMeta),
      );
    } else if (isInserting) {
      context.missing(_songIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    }
    if (data.containsKey('score_changed')) {
      context.handle(
        _scoreChangedMeta,
        scoreChanged.isAcceptableOrUnknown(
          data['score_changed']!,
          _scoreChangedMeta,
        ),
      );
    }
    if (data.containsKey('skipped_at')) {
      context.handle(
        _skippedAtMeta,
        skippedAt.isAcceptableOrUnknown(data['skipped_at']!, _skippedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {region, songId, type};
  @override
  DbMusicDetailPage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbMusicDetailPage(
      region: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region'],
      )!,
      songId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      ),
      scoreChanged: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}score_changed'],
      )!,
      skippedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}skipped_at'],
      ),
    );
  }

  @override
  $MusicDetailPagesTable createAlias(String alias) {
    return $MusicDetailPagesTable(attachedDatabase, alias);
  }
}

class DbMusicDetailPage extends DataClass
    implements Insertable<DbMusicDetailPage> {
  /// 哪一區的帳號（`NetRegion.name`）
  final String region;
  final String songId;
  final String type;

  /// 上次讀成功的時間；null 是還沒成功過
  final DateTime? fetchedAt;

  /// 上次讀成功之後，同步到的成績變過（又玩過了），要再抓一次
  final bool scoreChanged;

  /// 上次跳過的時間：讀不懂，或官方清單裡沒有這首。讀成功就清掉
  final DateTime? skippedAt;
  const DbMusicDetailPage({
    required this.region,
    required this.songId,
    required this.type,
    this.fetchedAt,
    required this.scoreChanged,
    this.skippedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['region'] = Variable<String>(region);
    map['song_id'] = Variable<String>(songId);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || fetchedAt != null) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt);
    }
    map['score_changed'] = Variable<bool>(scoreChanged);
    if (!nullToAbsent || skippedAt != null) {
      map['skipped_at'] = Variable<DateTime>(skippedAt);
    }
    return map;
  }

  MusicDetailPagesCompanion toCompanion(bool nullToAbsent) {
    return MusicDetailPagesCompanion(
      region: Value(region),
      songId: Value(songId),
      type: Value(type),
      fetchedAt: fetchedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(fetchedAt),
      scoreChanged: Value(scoreChanged),
      skippedAt: skippedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(skippedAt),
    );
  }

  factory DbMusicDetailPage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbMusicDetailPage(
      region: serializer.fromJson<String>(json['region']),
      songId: serializer.fromJson<String>(json['songId']),
      type: serializer.fromJson<String>(json['type']),
      fetchedAt: serializer.fromJson<DateTime?>(json['fetchedAt']),
      scoreChanged: serializer.fromJson<bool>(json['scoreChanged']),
      skippedAt: serializer.fromJson<DateTime?>(json['skippedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'region': serializer.toJson<String>(region),
      'songId': serializer.toJson<String>(songId),
      'type': serializer.toJson<String>(type),
      'fetchedAt': serializer.toJson<DateTime?>(fetchedAt),
      'scoreChanged': serializer.toJson<bool>(scoreChanged),
      'skippedAt': serializer.toJson<DateTime?>(skippedAt),
    };
  }

  DbMusicDetailPage copyWith({
    String? region,
    String? songId,
    String? type,
    Value<DateTime?> fetchedAt = const Value.absent(),
    bool? scoreChanged,
    Value<DateTime?> skippedAt = const Value.absent(),
  }) => DbMusicDetailPage(
    region: region ?? this.region,
    songId: songId ?? this.songId,
    type: type ?? this.type,
    fetchedAt: fetchedAt.present ? fetchedAt.value : this.fetchedAt,
    scoreChanged: scoreChanged ?? this.scoreChanged,
    skippedAt: skippedAt.present ? skippedAt.value : this.skippedAt,
  );
  DbMusicDetailPage copyWithCompanion(MusicDetailPagesCompanion data) {
    return DbMusicDetailPage(
      region: data.region.present ? data.region.value : this.region,
      songId: data.songId.present ? data.songId.value : this.songId,
      type: data.type.present ? data.type.value : this.type,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      scoreChanged: data.scoreChanged.present
          ? data.scoreChanged.value
          : this.scoreChanged,
      skippedAt: data.skippedAt.present ? data.skippedAt.value : this.skippedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbMusicDetailPage(')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('scoreChanged: $scoreChanged, ')
          ..write('skippedAt: $skippedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(region, songId, type, fetchedAt, scoreChanged, skippedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbMusicDetailPage &&
          other.region == this.region &&
          other.songId == this.songId &&
          other.type == this.type &&
          other.fetchedAt == this.fetchedAt &&
          other.scoreChanged == this.scoreChanged &&
          other.skippedAt == this.skippedAt);
}

class MusicDetailPagesCompanion extends UpdateCompanion<DbMusicDetailPage> {
  final Value<String> region;
  final Value<String> songId;
  final Value<String> type;
  final Value<DateTime?> fetchedAt;
  final Value<bool> scoreChanged;
  final Value<DateTime?> skippedAt;
  final Value<int> rowid;
  const MusicDetailPagesCompanion({
    this.region = const Value.absent(),
    this.songId = const Value.absent(),
    this.type = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.scoreChanged = const Value.absent(),
    this.skippedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MusicDetailPagesCompanion.insert({
    required String region,
    required String songId,
    required String type,
    this.fetchedAt = const Value.absent(),
    this.scoreChanged = const Value.absent(),
    this.skippedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : region = Value(region),
       songId = Value(songId),
       type = Value(type);
  static Insertable<DbMusicDetailPage> custom({
    Expression<String>? region,
    Expression<String>? songId,
    Expression<String>? type,
    Expression<DateTime>? fetchedAt,
    Expression<bool>? scoreChanged,
    Expression<DateTime>? skippedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (region != null) 'region': region,
      if (songId != null) 'song_id': songId,
      if (type != null) 'type': type,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (scoreChanged != null) 'score_changed': scoreChanged,
      if (skippedAt != null) 'skipped_at': skippedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MusicDetailPagesCompanion copyWith({
    Value<String>? region,
    Value<String>? songId,
    Value<String>? type,
    Value<DateTime?>? fetchedAt,
    Value<bool>? scoreChanged,
    Value<DateTime?>? skippedAt,
    Value<int>? rowid,
  }) {
    return MusicDetailPagesCompanion(
      region: region ?? this.region,
      songId: songId ?? this.songId,
      type: type ?? this.type,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      scoreChanged: scoreChanged ?? this.scoreChanged,
      skippedAt: skippedAt ?? this.skippedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (songId.present) {
      map['song_id'] = Variable<String>(songId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (scoreChanged.present) {
      map['score_changed'] = Variable<bool>(scoreChanged.value);
    }
    if (skippedAt.present) {
      map['skipped_at'] = Variable<DateTime>(skippedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MusicDetailPagesCompanion(')
          ..write('region: $region, ')
          ..write('songId: $songId, ')
          ..write('type: $type, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('scoreChanged: $scoreChanged, ')
          ..write('skippedAt: $skippedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, DbAppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<DbAppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  DbAppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DbAppSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class DbAppSetting extends DataClass implements Insertable<DbAppSetting> {
  final String key;
  final String value;
  const DbAppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory DbAppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DbAppSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  DbAppSetting copyWith({String? key, String? value}) =>
      DbAppSetting(key: key ?? this.key, value: value ?? this.value);
  DbAppSetting copyWithCompanion(AppSettingsCompanion data) {
    return DbAppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DbAppSetting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DbAppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<DbAppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<DbAppSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SongsTable songs = $SongsTable(this);
  late final $ChartsTable charts = $ChartsTable(this);
  late final $VersionsTable versions = $VersionsTable(this);
  late final $CatalogMetaTable catalogMeta = $CatalogMetaTable(this);
  late final $BestRecordsTable bestRecords = $BestRecordsTable(this);
  late final $PlaysTable plays = $PlaysTable(this);
  late final $PlayDetailsTable playDetails = $PlayDetailsTable(this);
  late final $RatingSnapshotsTable ratingSnapshots = $RatingSnapshotsTable(
    this,
  );
  late final $PlayerProfilesTable playerProfiles = $PlayerProfilesTable(this);
  late final $ChartPlayStatsTable chartPlayStats = $ChartPlayStatsTable(this);
  late final $MusicDetailPagesTable musicDetailPages = $MusicDetailPagesTable(
    this,
  );
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final Index songsTitle = Index(
    'songs_title',
    'CREATE INDEX songs_title ON songs (title)',
  );
  late final Index songsImageName = Index(
    'songs_image_name',
    'CREATE INDEX songs_image_name ON songs (image_name)',
  );
  late final Index bestRecordsChart = Index(
    'best_records_chart',
    'CREATE UNIQUE INDEX best_records_chart ON best_records (region, song_id, type, difficulty)',
  );
  late final Index bestRecordsRawTitle = Index(
    'best_records_raw_title',
    'CREATE INDEX best_records_raw_title ON best_records (region, raw_title)',
  );
  late final Index playsDedup = Index(
    'plays_dedup',
    'CREATE UNIQUE INDEX plays_dedup ON plays (region, played_at, track, raw_title, type, difficulty)',
  );
  late final Index playsChart = Index(
    'plays_chart',
    'CREATE INDEX plays_chart ON plays (region, song_id, type, difficulty)',
  );
  late final Index playsPlayedAt = Index(
    'plays_played_at',
    'CREATE INDEX plays_played_at ON plays (region, played_at)',
  );
  late final Index ratingSnapshotsTakenAt = Index(
    'rating_snapshots_taken_at',
    'CREATE INDEX rating_snapshots_taken_at ON rating_snapshots (region, taken_at)',
  );
  late final CatalogDao catalogDao = CatalogDao(this as AppDatabase);
  late final RecordsDao recordsDao = RecordsDao(this as AppDatabase);
  late final UserDao userDao = UserDao(this as AppDatabase);
  late final PlayStatsDao playStatsDao = PlayStatsDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    songs,
    charts,
    versions,
    catalogMeta,
    bestRecords,
    plays,
    playDetails,
    ratingSnapshots,
    playerProfiles,
    chartPlayStats,
    musicDetailPages,
    appSettings,
    songsTitle,
    songsImageName,
    bestRecordsChart,
    bestRecordsRawTitle,
    playsDedup,
    playsChart,
    playsPlayedAt,
    ratingSnapshotsTakenAt,
  ];
}

typedef $$SongsTableCreateCompanionBuilder = SongsCompanion Function({
  required String id,
  required String title,
  required String artist,
  required String category,
  Value<int?> bpm,
  required String imageName,
  Value<int?> versionId,
  Value<String?> releaseDate,
  Value<bool> isLocked,
  Value<bool> isUtage,
  Value<String?> comment,
  Value<bool> removed,
  Value<int> rowid,
});
typedef $$SongsTableUpdateCompanionBuilder = SongsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> artist,
  Value<String> category,
  Value<int?> bpm,
  Value<String> imageName,
  Value<int?> versionId,
  Value<String?> releaseDate,
  Value<bool> isLocked,
  Value<bool> isUtage,
  Value<String?> comment,
  Value<bool> removed,
  Value<int> rowid,
});

class $$SongsTableFilterComposer extends Composer<_$AppDatabase, $SongsTable> {
  $$SongsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bpm => $composableBuilder(
    column: $table.bpm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageName => $composableBuilder(
    column: $table.imageName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isLocked => $composableBuilder(
    column: $table.isLocked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUtage => $composableBuilder(
    column: $table.isUtage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SongsTableOrderingComposer
    extends Composer<_$AppDatabase, $SongsTable> {
  $$SongsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bpm => $composableBuilder(
    column: $table.bpm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageName => $composableBuilder(
    column: $table.imageName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionId => $composableBuilder(
    column: $table.versionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isLocked => $composableBuilder(
    column: $table.isLocked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUtage => $composableBuilder(
    column: $table.isUtage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SongsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SongsTable> {
  $$SongsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get bpm =>
      $composableBuilder(column: $table.bpm, builder: (column) => column);

  GeneratedColumn<String> get imageName =>
      $composableBuilder(column: $table.imageName, builder: (column) => column);

  GeneratedColumn<int> get versionId =>
      $composableBuilder(column: $table.versionId, builder: (column) => column);

  GeneratedColumn<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isLocked =>
      $composableBuilder(column: $table.isLocked, builder: (column) => column);

  GeneratedColumn<bool> get isUtage =>
      $composableBuilder(column: $table.isUtage, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => column);
}

class $$SongsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SongsTable,
          DbSong,
          $$SongsTableFilterComposer,
          $$SongsTableOrderingComposer,
          $$SongsTableAnnotationComposer,
          $$SongsTableCreateCompanionBuilder,
          $$SongsTableUpdateCompanionBuilder,
          (DbSong, BaseReferences<_$AppDatabase, $SongsTable, DbSong>),
          DbSong,
          PrefetchHooks Function()
        > {
  $$SongsTableTableManager(_$AppDatabase db, $SongsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SongsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SongsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SongsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int?> bpm = const Value.absent(),
                Value<String> imageName = const Value.absent(),
                Value<int?> versionId = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
                Value<bool> isLocked = const Value.absent(),
                Value<bool> isUtage = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SongsCompanion(
                id: id,
                title: title,
                artist: artist,
                category: category,
                bpm: bpm,
                imageName: imageName,
                versionId: versionId,
                releaseDate: releaseDate,
                isLocked: isLocked,
                isUtage: isUtage,
                comment: comment,
                removed: removed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String artist,
                required String category,
                Value<int?> bpm = const Value.absent(),
                required String imageName,
                Value<int?> versionId = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
                Value<bool> isLocked = const Value.absent(),
                Value<bool> isUtage = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SongsCompanion.insert(
                id: id,
                title: title,
                artist: artist,
                category: category,
                bpm: bpm,
                imageName: imageName,
                versionId: versionId,
                releaseDate: releaseDate,
                isLocked: isLocked,
                isUtage: isUtage,
                comment: comment,
                removed: removed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SongsTable, DbSong>(table),
                  BaseReferences<_$AppDatabase, $SongsTable, DbSong>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SongsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SongsTable,
      DbSong,
      $$SongsTableFilterComposer,
      $$SongsTableOrderingComposer,
      $$SongsTableAnnotationComposer,
      $$SongsTableCreateCompanionBuilder,
      $$SongsTableUpdateCompanionBuilder,
      (DbSong, BaseReferences<_$AppDatabase, $SongsTable, DbSong>),
      DbSong,
      PrefetchHooks Function()
    >;
typedef $$ChartsTableCreateCompanionBuilder = ChartsCompanion Function({
  required String songId,
  required String type,
  required String difficulty,
  required String levelJp,
  Value<double?> constantJp,
  Value<int?> versionJpId,
  required bool inJp,
  required String levelIntl,
  Value<double?> constantIntl,
  Value<int?> versionIntlId,
  required bool inIntl,
  Value<bool> isNewJp,
  Value<bool> isNewIntl,
  Value<String?> notes,
  Value<bool> removed,
  Value<int> rowid,
});
typedef $$ChartsTableUpdateCompanionBuilder = ChartsCompanion Function({
  Value<String> songId,
  Value<String> type,
  Value<String> difficulty,
  Value<String> levelJp,
  Value<double?> constantJp,
  Value<int?> versionJpId,
  Value<bool> inJp,
  Value<String> levelIntl,
  Value<double?> constantIntl,
  Value<int?> versionIntlId,
  Value<bool> inIntl,
  Value<bool> isNewJp,
  Value<bool> isNewIntl,
  Value<String?> notes,
  Value<bool> removed,
  Value<int> rowid,
});

class $$ChartsTableFilterComposer
    extends Composer<_$AppDatabase, $ChartsTable> {
  $$ChartsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get levelJp => $composableBuilder(
    column: $table.levelJp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get constantJp => $composableBuilder(
    column: $table.constantJp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionJpId => $composableBuilder(
    column: $table.versionJpId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get inJp => $composableBuilder(
    column: $table.inJp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get levelIntl => $composableBuilder(
    column: $table.levelIntl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get constantIntl => $composableBuilder(
    column: $table.constantIntl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get versionIntlId => $composableBuilder(
    column: $table.versionIntlId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get inIntl => $composableBuilder(
    column: $table.inIntl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNewJp => $composableBuilder(
    column: $table.isNewJp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNewIntl => $composableBuilder(
    column: $table.isNewIntl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChartsTableOrderingComposer
    extends Composer<_$AppDatabase, $ChartsTable> {
  $$ChartsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get levelJp => $composableBuilder(
    column: $table.levelJp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get constantJp => $composableBuilder(
    column: $table.constantJp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionJpId => $composableBuilder(
    column: $table.versionJpId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inJp => $composableBuilder(
    column: $table.inJp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get levelIntl => $composableBuilder(
    column: $table.levelIntl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get constantIntl => $composableBuilder(
    column: $table.constantIntl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get versionIntlId => $composableBuilder(
    column: $table.versionIntlId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inIntl => $composableBuilder(
    column: $table.inIntl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNewJp => $composableBuilder(
    column: $table.isNewJp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNewIntl => $composableBuilder(
    column: $table.isNewIntl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get removed => $composableBuilder(
    column: $table.removed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChartsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChartsTable> {
  $$ChartsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get songId =>
      $composableBuilder(column: $table.songId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get levelJp =>
      $composableBuilder(column: $table.levelJp, builder: (column) => column);

  GeneratedColumn<double> get constantJp => $composableBuilder(
    column: $table.constantJp,
    builder: (column) => column,
  );

  GeneratedColumn<int> get versionJpId => $composableBuilder(
    column: $table.versionJpId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get inJp =>
      $composableBuilder(column: $table.inJp, builder: (column) => column);

  GeneratedColumn<String> get levelIntl =>
      $composableBuilder(column: $table.levelIntl, builder: (column) => column);

  GeneratedColumn<double> get constantIntl => $composableBuilder(
    column: $table.constantIntl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get versionIntlId => $composableBuilder(
    column: $table.versionIntlId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get inIntl =>
      $composableBuilder(column: $table.inIntl, builder: (column) => column);

  GeneratedColumn<bool> get isNewJp =>
      $composableBuilder(column: $table.isNewJp, builder: (column) => column);

  GeneratedColumn<bool> get isNewIntl =>
      $composableBuilder(column: $table.isNewIntl, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => column);
}

class $$ChartsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChartsTable,
          DbChart,
          $$ChartsTableFilterComposer,
          $$ChartsTableOrderingComposer,
          $$ChartsTableAnnotationComposer,
          $$ChartsTableCreateCompanionBuilder,
          $$ChartsTableUpdateCompanionBuilder,
          (DbChart, BaseReferences<_$AppDatabase, $ChartsTable, DbChart>),
          DbChart,
          PrefetchHooks Function()
        > {
  $$ChartsTableTableManager(_$AppDatabase db, $ChartsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChartsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChartsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChartsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> songId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<String> levelJp = const Value.absent(),
                Value<double?> constantJp = const Value.absent(),
                Value<int?> versionJpId = const Value.absent(),
                Value<bool> inJp = const Value.absent(),
                Value<String> levelIntl = const Value.absent(),
                Value<double?> constantIntl = const Value.absent(),
                Value<int?> versionIntlId = const Value.absent(),
                Value<bool> inIntl = const Value.absent(),
                Value<bool> isNewJp = const Value.absent(),
                Value<bool> isNewIntl = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartsCompanion(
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
                isNewJp: isNewJp,
                isNewIntl: isNewIntl,
                notes: notes,
                removed: removed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String songId,
                required String type,
                required String difficulty,
                required String levelJp,
                Value<double?> constantJp = const Value.absent(),
                Value<int?> versionJpId = const Value.absent(),
                required bool inJp,
                required String levelIntl,
                Value<double?> constantIntl = const Value.absent(),
                Value<int?> versionIntlId = const Value.absent(),
                required bool inIntl,
                Value<bool> isNewJp = const Value.absent(),
                Value<bool> isNewIntl = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartsCompanion.insert(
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
                isNewJp: isNewJp,
                isNewIntl: isNewIntl,
                notes: notes,
                removed: removed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChartsTable, DbChart>(table),
                  BaseReferences<_$AppDatabase, $ChartsTable, DbChart>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChartsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChartsTable,
      DbChart,
      $$ChartsTableFilterComposer,
      $$ChartsTableOrderingComposer,
      $$ChartsTableAnnotationComposer,
      $$ChartsTableCreateCompanionBuilder,
      $$ChartsTableUpdateCompanionBuilder,
      (DbChart, BaseReferences<_$AppDatabase, $ChartsTable, DbChart>),
      DbChart,
      PrefetchHooks Function()
    >;
typedef $$VersionsTableCreateCompanionBuilder = VersionsCompanion Function({
  Value<int> id,
  required String name,
  Value<String?> abbr,
  Value<String?> releaseDate,
});
typedef $$VersionsTableUpdateCompanionBuilder = VersionsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String?> abbr,
  Value<String?> releaseDate,
});

class $$VersionsTableFilterComposer
    extends Composer<_$AppDatabase, $VersionsTable> {
  $$VersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get abbr => $composableBuilder(
    column: $table.abbr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VersionsTableOrderingComposer
    extends Composer<_$AppDatabase, $VersionsTable> {
  $$VersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get abbr => $composableBuilder(
    column: $table.abbr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VersionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $VersionsTable> {
  $$VersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get abbr =>
      $composableBuilder(column: $table.abbr, builder: (column) => column);

  GeneratedColumn<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => column,
  );
}

class $$VersionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VersionsTable,
          DbVersion,
          $$VersionsTableFilterComposer,
          $$VersionsTableOrderingComposer,
          $$VersionsTableAnnotationComposer,
          $$VersionsTableCreateCompanionBuilder,
          $$VersionsTableUpdateCompanionBuilder,
          (DbVersion, BaseReferences<_$AppDatabase, $VersionsTable, DbVersion>),
          DbVersion,
          PrefetchHooks Function()
        > {
  $$VersionsTableTableManager(_$AppDatabase db, $VersionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VersionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VersionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VersionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> abbr = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
              }) => VersionsCompanion(
                id: id,
                name: name,
                abbr: abbr,
                releaseDate: releaseDate,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String?> abbr = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
              }) => VersionsCompanion.insert(
                id: id,
                name: name,
                abbr: abbr,
                releaseDate: releaseDate,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VersionsTable, DbVersion>(table),
                  BaseReferences<_$AppDatabase, $VersionsTable, DbVersion>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VersionsTable,
      DbVersion,
      $$VersionsTableFilterComposer,
      $$VersionsTableOrderingComposer,
      $$VersionsTableAnnotationComposer,
      $$VersionsTableCreateCompanionBuilder,
      $$VersionsTableUpdateCompanionBuilder,
      (DbVersion, BaseReferences<_$AppDatabase, $VersionsTable, DbVersion>),
      DbVersion,
      PrefetchHooks Function()
    >;
typedef $$CatalogMetaTableCreateCompanionBuilder =
    CatalogMetaCompanion Function({
      Value<int> id,
      required String dataVersion,
      required int formatVersion,
      Value<String?> sourceDate,
      required String source,
      required DateTime importedAt,
      required int songCount,
      required int chartCount,
      Value<int?> currentVersionJpId,
      Value<int?> currentVersionIntlId,
    });
typedef $$CatalogMetaTableUpdateCompanionBuilder =
    CatalogMetaCompanion Function({
      Value<int> id,
      Value<String> dataVersion,
      Value<int> formatVersion,
      Value<String?> sourceDate,
      Value<String> source,
      Value<DateTime> importedAt,
      Value<int> songCount,
      Value<int> chartCount,
      Value<int?> currentVersionJpId,
      Value<int?> currentVersionIntlId,
    });

class $$CatalogMetaTableFilterComposer
    extends Composer<_$AppDatabase, $CatalogMetaTable> {
  $$CatalogMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dataVersion => $composableBuilder(
    column: $table.dataVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceDate => $composableBuilder(
    column: $table.sourceDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get songCount => $composableBuilder(
    column: $table.songCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chartCount => $composableBuilder(
    column: $table.chartCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentVersionJpId => $composableBuilder(
    column: $table.currentVersionJpId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentVersionIntlId => $composableBuilder(
    column: $table.currentVersionIntlId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CatalogMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $CatalogMetaTable> {
  $$CatalogMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dataVersion => $composableBuilder(
    column: $table.dataVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceDate => $composableBuilder(
    column: $table.sourceDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get songCount => $composableBuilder(
    column: $table.songCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chartCount => $composableBuilder(
    column: $table.chartCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentVersionJpId => $composableBuilder(
    column: $table.currentVersionJpId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentVersionIntlId => $composableBuilder(
    column: $table.currentVersionIntlId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CatalogMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $CatalogMetaTable> {
  $$CatalogMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dataVersion => $composableBuilder(
    column: $table.dataVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get formatVersion => $composableBuilder(
    column: $table.formatVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceDate => $composableBuilder(
    column: $table.sourceDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get songCount =>
      $composableBuilder(column: $table.songCount, builder: (column) => column);

  GeneratedColumn<int> get chartCount => $composableBuilder(
    column: $table.chartCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentVersionJpId => $composableBuilder(
    column: $table.currentVersionJpId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentVersionIntlId => $composableBuilder(
    column: $table.currentVersionIntlId,
    builder: (column) => column,
  );
}

class $$CatalogMetaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CatalogMetaTable,
          DbCatalogMeta,
          $$CatalogMetaTableFilterComposer,
          $$CatalogMetaTableOrderingComposer,
          $$CatalogMetaTableAnnotationComposer,
          $$CatalogMetaTableCreateCompanionBuilder,
          $$CatalogMetaTableUpdateCompanionBuilder,
          (
            DbCatalogMeta,
            BaseReferences<_$AppDatabase, $CatalogMetaTable, DbCatalogMeta>,
          ),
          DbCatalogMeta,
          PrefetchHooks Function()
        > {
  $$CatalogMetaTableTableManager(_$AppDatabase db, $CatalogMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CatalogMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CatalogMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CatalogMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> dataVersion = const Value.absent(),
                Value<int> formatVersion = const Value.absent(),
                Value<String?> sourceDate = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
                Value<int> songCount = const Value.absent(),
                Value<int> chartCount = const Value.absent(),
                Value<int?> currentVersionJpId = const Value.absent(),
                Value<int?> currentVersionIntlId = const Value.absent(),
              }) => CatalogMetaCompanion(
                id: id,
                dataVersion: dataVersion,
                formatVersion: formatVersion,
                sourceDate: sourceDate,
                source: source,
                importedAt: importedAt,
                songCount: songCount,
                chartCount: chartCount,
                currentVersionJpId: currentVersionJpId,
                currentVersionIntlId: currentVersionIntlId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String dataVersion,
                required int formatVersion,
                Value<String?> sourceDate = const Value.absent(),
                required String source,
                required DateTime importedAt,
                required int songCount,
                required int chartCount,
                Value<int?> currentVersionJpId = const Value.absent(),
                Value<int?> currentVersionIntlId = const Value.absent(),
              }) => CatalogMetaCompanion.insert(
                id: id,
                dataVersion: dataVersion,
                formatVersion: formatVersion,
                sourceDate: sourceDate,
                source: source,
                importedAt: importedAt,
                songCount: songCount,
                chartCount: chartCount,
                currentVersionJpId: currentVersionJpId,
                currentVersionIntlId: currentVersionIntlId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CatalogMetaTable, DbCatalogMeta>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CatalogMetaTable,
                    DbCatalogMeta
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatalogMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CatalogMetaTable,
      DbCatalogMeta,
      $$CatalogMetaTableFilterComposer,
      $$CatalogMetaTableOrderingComposer,
      $$CatalogMetaTableAnnotationComposer,
      $$CatalogMetaTableCreateCompanionBuilder,
      $$CatalogMetaTableUpdateCompanionBuilder,
      (
        DbCatalogMeta,
        BaseReferences<_$AppDatabase, $CatalogMetaTable, DbCatalogMeta>,
      ),
      DbCatalogMeta,
      PrefetchHooks Function()
    >;
typedef $$BestRecordsTableCreateCompanionBuilder =
    BestRecordsCompanion Function({
      Value<int> id,
      required String region,
      Value<String?> songId,
      required String type,
      required String difficulty,
      required int achievement,
      Value<int?> dxScore,
      Value<int?> dxScoreMax,
      Value<String?> fc,
      Value<String?> fs,
      required String rawTitle,
      Value<String?> rawCategory,
      Value<String?> rawLevel,
      Value<String?> rawImageName,
      required DateTime updatedAt,
    });
typedef $$BestRecordsTableUpdateCompanionBuilder =
    BestRecordsCompanion Function({
      Value<int> id,
      Value<String> region,
      Value<String?> songId,
      Value<String> type,
      Value<String> difficulty,
      Value<int> achievement,
      Value<int?> dxScore,
      Value<int?> dxScoreMax,
      Value<String?> fc,
      Value<String?> fs,
      Value<String> rawTitle,
      Value<String?> rawCategory,
      Value<String?> rawLevel,
      Value<String?> rawImageName,
      Value<DateTime> updatedAt,
    });

class $$BestRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $BestRecordsTable> {
  $$BestRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dxScore => $composableBuilder(
    column: $table.dxScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fc => $composableBuilder(
    column: $table.fc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fs => $composableBuilder(
    column: $table.fs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawTitle => $composableBuilder(
    column: $table.rawTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawLevel => $composableBuilder(
    column: $table.rawLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BestRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $BestRecordsTable> {
  $$BestRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dxScore => $composableBuilder(
    column: $table.dxScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fc => $composableBuilder(
    column: $table.fc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fs => $composableBuilder(
    column: $table.fs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawTitle => $composableBuilder(
    column: $table.rawTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawLevel => $composableBuilder(
    column: $table.rawLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BestRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BestRecordsTable> {
  $$BestRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<String> get songId =>
      $composableBuilder(column: $table.songId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dxScore =>
      $composableBuilder(column: $table.dxScore, builder: (column) => column);

  GeneratedColumn<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fc =>
      $composableBuilder(column: $table.fc, builder: (column) => column);

  GeneratedColumn<String> get fs =>
      $composableBuilder(column: $table.fs, builder: (column) => column);

  GeneratedColumn<String> get rawTitle =>
      $composableBuilder(column: $table.rawTitle, builder: (column) => column);

  GeneratedColumn<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawLevel =>
      $composableBuilder(column: $table.rawLevel, builder: (column) => column);

  GeneratedColumn<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$BestRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BestRecordsTable,
          DbBestRecord,
          $$BestRecordsTableFilterComposer,
          $$BestRecordsTableOrderingComposer,
          $$BestRecordsTableAnnotationComposer,
          $$BestRecordsTableCreateCompanionBuilder,
          $$BestRecordsTableUpdateCompanionBuilder,
          (
            DbBestRecord,
            BaseReferences<_$AppDatabase, $BestRecordsTable, DbBestRecord>,
          ),
          DbBestRecord,
          PrefetchHooks Function()
        > {
  $$BestRecordsTableTableManager(_$AppDatabase db, $BestRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BestRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BestRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BestRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> region = const Value.absent(),
                Value<String?> songId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<int> achievement = const Value.absent(),
                Value<int?> dxScore = const Value.absent(),
                Value<int?> dxScoreMax = const Value.absent(),
                Value<String?> fc = const Value.absent(),
                Value<String?> fs = const Value.absent(),
                Value<String> rawTitle = const Value.absent(),
                Value<String?> rawCategory = const Value.absent(),
                Value<String?> rawLevel = const Value.absent(),
                Value<String?> rawImageName = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => BestRecordsCompanion(
                id: id,
                region: region,
                songId: songId,
                type: type,
                difficulty: difficulty,
                achievement: achievement,
                dxScore: dxScore,
                dxScoreMax: dxScoreMax,
                fc: fc,
                fs: fs,
                rawTitle: rawTitle,
                rawCategory: rawCategory,
                rawLevel: rawLevel,
                rawImageName: rawImageName,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String region,
                Value<String?> songId = const Value.absent(),
                required String type,
                required String difficulty,
                required int achievement,
                Value<int?> dxScore = const Value.absent(),
                Value<int?> dxScoreMax = const Value.absent(),
                Value<String?> fc = const Value.absent(),
                Value<String?> fs = const Value.absent(),
                required String rawTitle,
                Value<String?> rawCategory = const Value.absent(),
                Value<String?> rawLevel = const Value.absent(),
                Value<String?> rawImageName = const Value.absent(),
                required DateTime updatedAt,
              }) => BestRecordsCompanion.insert(
                id: id,
                region: region,
                songId: songId,
                type: type,
                difficulty: difficulty,
                achievement: achievement,
                dxScore: dxScore,
                dxScoreMax: dxScoreMax,
                fc: fc,
                fs: fs,
                rawTitle: rawTitle,
                rawCategory: rawCategory,
                rawLevel: rawLevel,
                rawImageName: rawImageName,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BestRecordsTable, DbBestRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BestRecordsTable,
                    DbBestRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BestRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BestRecordsTable,
      DbBestRecord,
      $$BestRecordsTableFilterComposer,
      $$BestRecordsTableOrderingComposer,
      $$BestRecordsTableAnnotationComposer,
      $$BestRecordsTableCreateCompanionBuilder,
      $$BestRecordsTableUpdateCompanionBuilder,
      (
        DbBestRecord,
        BaseReferences<_$AppDatabase, $BestRecordsTable, DbBestRecord>,
      ),
      DbBestRecord,
      PrefetchHooks Function()
    >;
typedef $$PlaysTableCreateCompanionBuilder = PlaysCompanion Function({
  Value<int> id,
  required String region,
  required DateTime playedAt,
  Value<int> track,
  Value<String?> songId,
  required String type,
  required String difficulty,
  required int achievement,
  Value<int?> dxScore,
  Value<int?> dxScoreMax,
  Value<String?> fc,
  Value<String?> fs,
  Value<bool> isNewBest,
  Value<double?> constantAtPlay,
  required String rawTitle,
  Value<String?> rawCategory,
  Value<String?> rawLevel,
  Value<String?> rawImageName,
  required DateTime importedAt,
});
typedef $$PlaysTableUpdateCompanionBuilder = PlaysCompanion Function({
  Value<int> id,
  Value<String> region,
  Value<DateTime> playedAt,
  Value<int> track,
  Value<String?> songId,
  Value<String> type,
  Value<String> difficulty,
  Value<int> achievement,
  Value<int?> dxScore,
  Value<int?> dxScoreMax,
  Value<String?> fc,
  Value<String?> fs,
  Value<bool> isNewBest,
  Value<double?> constantAtPlay,
  Value<String> rawTitle,
  Value<String?> rawCategory,
  Value<String?> rawLevel,
  Value<String?> rawImageName,
  Value<DateTime> importedAt,
});

class $$PlaysTableFilterComposer extends Composer<_$AppDatabase, $PlaysTable> {
  $$PlaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get track => $composableBuilder(
    column: $table.track,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dxScore => $composableBuilder(
    column: $table.dxScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fc => $composableBuilder(
    column: $table.fc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fs => $composableBuilder(
    column: $table.fs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNewBest => $composableBuilder(
    column: $table.isNewBest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get constantAtPlay => $composableBuilder(
    column: $table.constantAtPlay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawTitle => $composableBuilder(
    column: $table.rawTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawLevel => $composableBuilder(
    column: $table.rawLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaysTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaysTable> {
  $$PlaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get track => $composableBuilder(
    column: $table.track,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dxScore => $composableBuilder(
    column: $table.dxScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fc => $composableBuilder(
    column: $table.fc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fs => $composableBuilder(
    column: $table.fs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNewBest => $composableBuilder(
    column: $table.isNewBest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get constantAtPlay => $composableBuilder(
    column: $table.constantAtPlay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawTitle => $composableBuilder(
    column: $table.rawTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawLevel => $composableBuilder(
    column: $table.rawLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaysTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaysTable> {
  $$PlaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<DateTime> get playedAt =>
      $composableBuilder(column: $table.playedAt, builder: (column) => column);

  GeneratedColumn<int> get track =>
      $composableBuilder(column: $table.track, builder: (column) => column);

  GeneratedColumn<String> get songId =>
      $composableBuilder(column: $table.songId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get achievement => $composableBuilder(
    column: $table.achievement,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dxScore =>
      $composableBuilder(column: $table.dxScore, builder: (column) => column);

  GeneratedColumn<int> get dxScoreMax => $composableBuilder(
    column: $table.dxScoreMax,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fc =>
      $composableBuilder(column: $table.fc, builder: (column) => column);

  GeneratedColumn<String> get fs =>
      $composableBuilder(column: $table.fs, builder: (column) => column);

  GeneratedColumn<bool> get isNewBest =>
      $composableBuilder(column: $table.isNewBest, builder: (column) => column);

  GeneratedColumn<double> get constantAtPlay => $composableBuilder(
    column: $table.constantAtPlay,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawTitle =>
      $composableBuilder(column: $table.rawTitle, builder: (column) => column);

  GeneratedColumn<String> get rawCategory => $composableBuilder(
    column: $table.rawCategory,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawLevel =>
      $composableBuilder(column: $table.rawLevel, builder: (column) => column);

  GeneratedColumn<String> get rawImageName => $composableBuilder(
    column: $table.rawImageName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );
}

class $$PlaysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaysTable,
          DbPlay,
          $$PlaysTableFilterComposer,
          $$PlaysTableOrderingComposer,
          $$PlaysTableAnnotationComposer,
          $$PlaysTableCreateCompanionBuilder,
          $$PlaysTableUpdateCompanionBuilder,
          (DbPlay, BaseReferences<_$AppDatabase, $PlaysTable, DbPlay>),
          DbPlay,
          PrefetchHooks Function()
        > {
  $$PlaysTableTableManager(_$AppDatabase db, $PlaysTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> region = const Value.absent(),
                Value<DateTime> playedAt = const Value.absent(),
                Value<int> track = const Value.absent(),
                Value<String?> songId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<int> achievement = const Value.absent(),
                Value<int?> dxScore = const Value.absent(),
                Value<int?> dxScoreMax = const Value.absent(),
                Value<String?> fc = const Value.absent(),
                Value<String?> fs = const Value.absent(),
                Value<bool> isNewBest = const Value.absent(),
                Value<double?> constantAtPlay = const Value.absent(),
                Value<String> rawTitle = const Value.absent(),
                Value<String?> rawCategory = const Value.absent(),
                Value<String?> rawLevel = const Value.absent(),
                Value<String?> rawImageName = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
              }) => PlaysCompanion(
                id: id,
                region: region,
                playedAt: playedAt,
                track: track,
                songId: songId,
                type: type,
                difficulty: difficulty,
                achievement: achievement,
                dxScore: dxScore,
                dxScoreMax: dxScoreMax,
                fc: fc,
                fs: fs,
                isNewBest: isNewBest,
                constantAtPlay: constantAtPlay,
                rawTitle: rawTitle,
                rawCategory: rawCategory,
                rawLevel: rawLevel,
                rawImageName: rawImageName,
                importedAt: importedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String region,
                required DateTime playedAt,
                Value<int> track = const Value.absent(),
                Value<String?> songId = const Value.absent(),
                required String type,
                required String difficulty,
                required int achievement,
                Value<int?> dxScore = const Value.absent(),
                Value<int?> dxScoreMax = const Value.absent(),
                Value<String?> fc = const Value.absent(),
                Value<String?> fs = const Value.absent(),
                Value<bool> isNewBest = const Value.absent(),
                Value<double?> constantAtPlay = const Value.absent(),
                required String rawTitle,
                Value<String?> rawCategory = const Value.absent(),
                Value<String?> rawLevel = const Value.absent(),
                Value<String?> rawImageName = const Value.absent(),
                required DateTime importedAt,
              }) => PlaysCompanion.insert(
                id: id,
                region: region,
                playedAt: playedAt,
                track: track,
                songId: songId,
                type: type,
                difficulty: difficulty,
                achievement: achievement,
                dxScore: dxScore,
                dxScoreMax: dxScoreMax,
                fc: fc,
                fs: fs,
                isNewBest: isNewBest,
                constantAtPlay: constantAtPlay,
                rawTitle: rawTitle,
                rawCategory: rawCategory,
                rawLevel: rawLevel,
                rawImageName: rawImageName,
                importedAt: importedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaysTable, DbPlay>(table),
                  BaseReferences<_$AppDatabase, $PlaysTable, DbPlay>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaysTable,
      DbPlay,
      $$PlaysTableFilterComposer,
      $$PlaysTableOrderingComposer,
      $$PlaysTableAnnotationComposer,
      $$PlaysTableCreateCompanionBuilder,
      $$PlaysTableUpdateCompanionBuilder,
      (DbPlay, BaseReferences<_$AppDatabase, $PlaysTable, DbPlay>),
      DbPlay,
      PrefetchHooks Function()
    >;
typedef $$PlayDetailsTableCreateCompanionBuilder =
    PlayDetailsCompanion Function({
      Value<int> playId,
      Value<String?> tap,
      Value<String?> hold,
      Value<String?> slide,
      Value<String?> touch,
      Value<String?> breaks,
      Value<int?> fast,
      Value<int?> late,
      Value<int?> maxCombo,
      Value<int?> maxComboTotal,
      Value<int?> maxSync,
      Value<int?> maxSyncTotal,
      required DateTime fetchedAt,
    });
typedef $$PlayDetailsTableUpdateCompanionBuilder =
    PlayDetailsCompanion Function({
      Value<int> playId,
      Value<String?> tap,
      Value<String?> hold,
      Value<String?> slide,
      Value<String?> touch,
      Value<String?> breaks,
      Value<int?> fast,
      Value<int?> late,
      Value<int?> maxCombo,
      Value<int?> maxComboTotal,
      Value<int?> maxSync,
      Value<int?> maxSyncTotal,
      Value<DateTime> fetchedAt,
    });

class $$PlayDetailsTableFilterComposer
    extends Composer<_$AppDatabase, $PlayDetailsTable> {
  $$PlayDetailsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get playId => $composableBuilder(
    column: $table.playId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tap => $composableBuilder(
    column: $table.tap,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hold => $composableBuilder(
    column: $table.hold,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slide => $composableBuilder(
    column: $table.slide,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get touch => $composableBuilder(
    column: $table.touch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get breaks => $composableBuilder(
    column: $table.breaks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fast => $composableBuilder(
    column: $table.fast,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get late => $composableBuilder(
    column: $table.late,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxCombo => $composableBuilder(
    column: $table.maxCombo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxComboTotal => $composableBuilder(
    column: $table.maxComboTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxSync => $composableBuilder(
    column: $table.maxSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxSyncTotal => $composableBuilder(
    column: $table.maxSyncTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlayDetailsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlayDetailsTable> {
  $$PlayDetailsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get playId => $composableBuilder(
    column: $table.playId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tap => $composableBuilder(
    column: $table.tap,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hold => $composableBuilder(
    column: $table.hold,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slide => $composableBuilder(
    column: $table.slide,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get touch => $composableBuilder(
    column: $table.touch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get breaks => $composableBuilder(
    column: $table.breaks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fast => $composableBuilder(
    column: $table.fast,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get late => $composableBuilder(
    column: $table.late,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxCombo => $composableBuilder(
    column: $table.maxCombo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxComboTotal => $composableBuilder(
    column: $table.maxComboTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxSync => $composableBuilder(
    column: $table.maxSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxSyncTotal => $composableBuilder(
    column: $table.maxSyncTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlayDetailsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlayDetailsTable> {
  $$PlayDetailsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get playId =>
      $composableBuilder(column: $table.playId, builder: (column) => column);

  GeneratedColumn<String> get tap =>
      $composableBuilder(column: $table.tap, builder: (column) => column);

  GeneratedColumn<String> get hold =>
      $composableBuilder(column: $table.hold, builder: (column) => column);

  GeneratedColumn<String> get slide =>
      $composableBuilder(column: $table.slide, builder: (column) => column);

  GeneratedColumn<String> get touch =>
      $composableBuilder(column: $table.touch, builder: (column) => column);

  GeneratedColumn<String> get breaks =>
      $composableBuilder(column: $table.breaks, builder: (column) => column);

  GeneratedColumn<int> get fast =>
      $composableBuilder(column: $table.fast, builder: (column) => column);

  GeneratedColumn<int> get late =>
      $composableBuilder(column: $table.late, builder: (column) => column);

  GeneratedColumn<int> get maxCombo =>
      $composableBuilder(column: $table.maxCombo, builder: (column) => column);

  GeneratedColumn<int> get maxComboTotal => $composableBuilder(
    column: $table.maxComboTotal,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxSync =>
      $composableBuilder(column: $table.maxSync, builder: (column) => column);

  GeneratedColumn<int> get maxSyncTotal => $composableBuilder(
    column: $table.maxSyncTotal,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$PlayDetailsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlayDetailsTable,
          DbPlayDetail,
          $$PlayDetailsTableFilterComposer,
          $$PlayDetailsTableOrderingComposer,
          $$PlayDetailsTableAnnotationComposer,
          $$PlayDetailsTableCreateCompanionBuilder,
          $$PlayDetailsTableUpdateCompanionBuilder,
          (
            DbPlayDetail,
            BaseReferences<_$AppDatabase, $PlayDetailsTable, DbPlayDetail>,
          ),
          DbPlayDetail,
          PrefetchHooks Function()
        > {
  $$PlayDetailsTableTableManager(_$AppDatabase db, $PlayDetailsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlayDetailsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlayDetailsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlayDetailsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> playId = const Value.absent(),
                Value<String?> tap = const Value.absent(),
                Value<String?> hold = const Value.absent(),
                Value<String?> slide = const Value.absent(),
                Value<String?> touch = const Value.absent(),
                Value<String?> breaks = const Value.absent(),
                Value<int?> fast = const Value.absent(),
                Value<int?> late = const Value.absent(),
                Value<int?> maxCombo = const Value.absent(),
                Value<int?> maxComboTotal = const Value.absent(),
                Value<int?> maxSync = const Value.absent(),
                Value<int?> maxSyncTotal = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
              }) => PlayDetailsCompanion(
                playId: playId,
                tap: tap,
                hold: hold,
                slide: slide,
                touch: touch,
                breaks: breaks,
                fast: fast,
                late: late,
                maxCombo: maxCombo,
                maxComboTotal: maxComboTotal,
                maxSync: maxSync,
                maxSyncTotal: maxSyncTotal,
                fetchedAt: fetchedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> playId = const Value.absent(),
                Value<String?> tap = const Value.absent(),
                Value<String?> hold = const Value.absent(),
                Value<String?> slide = const Value.absent(),
                Value<String?> touch = const Value.absent(),
                Value<String?> breaks = const Value.absent(),
                Value<int?> fast = const Value.absent(),
                Value<int?> late = const Value.absent(),
                Value<int?> maxCombo = const Value.absent(),
                Value<int?> maxComboTotal = const Value.absent(),
                Value<int?> maxSync = const Value.absent(),
                Value<int?> maxSyncTotal = const Value.absent(),
                required DateTime fetchedAt,
              }) => PlayDetailsCompanion.insert(
                playId: playId,
                tap: tap,
                hold: hold,
                slide: slide,
                touch: touch,
                breaks: breaks,
                fast: fast,
                late: late,
                maxCombo: maxCombo,
                maxComboTotal: maxComboTotal,
                maxSync: maxSync,
                maxSyncTotal: maxSyncTotal,
                fetchedAt: fetchedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlayDetailsTable, DbPlayDetail>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlayDetailsTable,
                    DbPlayDetail
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlayDetailsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlayDetailsTable,
      DbPlayDetail,
      $$PlayDetailsTableFilterComposer,
      $$PlayDetailsTableOrderingComposer,
      $$PlayDetailsTableAnnotationComposer,
      $$PlayDetailsTableCreateCompanionBuilder,
      $$PlayDetailsTableUpdateCompanionBuilder,
      (
        DbPlayDetail,
        BaseReferences<_$AppDatabase, $PlayDetailsTable, DbPlayDetail>,
      ),
      DbPlayDetail,
      PrefetchHooks Function()
    >;
typedef $$RatingSnapshotsTableCreateCompanionBuilder =
    RatingSnapshotsCompanion Function({
      Value<int> id,
      required String region,
      required DateTime takenAt,
      required int total,
      required int newTotal,
      required int oldTotal,
      Value<int?> officialRating,
      Value<String?> catalogDataVersion,
    });
typedef $$RatingSnapshotsTableUpdateCompanionBuilder =
    RatingSnapshotsCompanion Function({
      Value<int> id,
      Value<String> region,
      Value<DateTime> takenAt,
      Value<int> total,
      Value<int> newTotal,
      Value<int> oldTotal,
      Value<int?> officialRating,
      Value<String?> catalogDataVersion,
    });

class $$RatingSnapshotsTableFilterComposer
    extends Composer<_$AppDatabase, $RatingSnapshotsTable> {
  $$RatingSnapshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get newTotal => $composableBuilder(
    column: $table.newTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get oldTotal => $composableBuilder(
    column: $table.oldTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catalogDataVersion => $composableBuilder(
    column: $table.catalogDataVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RatingSnapshotsTableOrderingComposer
    extends Composer<_$AppDatabase, $RatingSnapshotsTable> {
  $$RatingSnapshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get takenAt => $composableBuilder(
    column: $table.takenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get newTotal => $composableBuilder(
    column: $table.newTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get oldTotal => $composableBuilder(
    column: $table.oldTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catalogDataVersion => $composableBuilder(
    column: $table.catalogDataVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RatingSnapshotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RatingSnapshotsTable> {
  $$RatingSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<DateTime> get takenAt =>
      $composableBuilder(column: $table.takenAt, builder: (column) => column);

  GeneratedColumn<int> get total =>
      $composableBuilder(column: $table.total, builder: (column) => column);

  GeneratedColumn<int> get newTotal =>
      $composableBuilder(column: $table.newTotal, builder: (column) => column);

  GeneratedColumn<int> get oldTotal =>
      $composableBuilder(column: $table.oldTotal, builder: (column) => column);

  GeneratedColumn<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => column,
  );

  GeneratedColumn<String> get catalogDataVersion => $composableBuilder(
    column: $table.catalogDataVersion,
    builder: (column) => column,
  );
}

class $$RatingSnapshotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RatingSnapshotsTable,
          DbRatingSnapshot,
          $$RatingSnapshotsTableFilterComposer,
          $$RatingSnapshotsTableOrderingComposer,
          $$RatingSnapshotsTableAnnotationComposer,
          $$RatingSnapshotsTableCreateCompanionBuilder,
          $$RatingSnapshotsTableUpdateCompanionBuilder,
          (
            DbRatingSnapshot,
            BaseReferences<
              _$AppDatabase,
              $RatingSnapshotsTable,
              DbRatingSnapshot
            >,
          ),
          DbRatingSnapshot,
          PrefetchHooks Function()
        > {
  $$RatingSnapshotsTableTableManager(
    _$AppDatabase db,
    $RatingSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RatingSnapshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RatingSnapshotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RatingSnapshotsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> region = const Value.absent(),
                Value<DateTime> takenAt = const Value.absent(),
                Value<int> total = const Value.absent(),
                Value<int> newTotal = const Value.absent(),
                Value<int> oldTotal = const Value.absent(),
                Value<int?> officialRating = const Value.absent(),
                Value<String?> catalogDataVersion = const Value.absent(),
              }) => RatingSnapshotsCompanion(
                id: id,
                region: region,
                takenAt: takenAt,
                total: total,
                newTotal: newTotal,
                oldTotal: oldTotal,
                officialRating: officialRating,
                catalogDataVersion: catalogDataVersion,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String region,
                required DateTime takenAt,
                required int total,
                required int newTotal,
                required int oldTotal,
                Value<int?> officialRating = const Value.absent(),
                Value<String?> catalogDataVersion = const Value.absent(),
              }) => RatingSnapshotsCompanion.insert(
                id: id,
                region: region,
                takenAt: takenAt,
                total: total,
                newTotal: newTotal,
                oldTotal: oldTotal,
                officialRating: officialRating,
                catalogDataVersion: catalogDataVersion,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RatingSnapshotsTable, DbRatingSnapshot>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RatingSnapshotsTable,
                    DbRatingSnapshot
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RatingSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RatingSnapshotsTable,
      DbRatingSnapshot,
      $$RatingSnapshotsTableFilterComposer,
      $$RatingSnapshotsTableOrderingComposer,
      $$RatingSnapshotsTableAnnotationComposer,
      $$RatingSnapshotsTableCreateCompanionBuilder,
      $$RatingSnapshotsTableUpdateCompanionBuilder,
      (
        DbRatingSnapshot,
        BaseReferences<_$AppDatabase, $RatingSnapshotsTable, DbRatingSnapshot>,
      ),
      DbRatingSnapshot,
      PrefetchHooks Function()
    >;
typedef $$PlayerProfilesTableCreateCompanionBuilder =
    PlayerProfilesCompanion Function({
      required String region,
      required String name,
      Value<String?> title,
      required int officialRating,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$PlayerProfilesTableUpdateCompanionBuilder =
    PlayerProfilesCompanion Function({
      Value<String> region,
      Value<String> name,
      Value<String?> title,
      Value<int> officialRating,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$PlayerProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $PlayerProfilesTable> {
  $$PlayerProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlayerProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlayerProfilesTable> {
  $$PlayerProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlayerProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlayerProfilesTable> {
  $$PlayerProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get officialRating => $composableBuilder(
    column: $table.officialRating,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$PlayerProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlayerProfilesTable,
          DbPlayerProfile,
          $$PlayerProfilesTableFilterComposer,
          $$PlayerProfilesTableOrderingComposer,
          $$PlayerProfilesTableAnnotationComposer,
          $$PlayerProfilesTableCreateCompanionBuilder,
          $$PlayerProfilesTableUpdateCompanionBuilder,
          (
            DbPlayerProfile,
            BaseReferences<
              _$AppDatabase,
              $PlayerProfilesTable,
              DbPlayerProfile
            >,
          ),
          DbPlayerProfile,
          PrefetchHooks Function()
        > {
  $$PlayerProfilesTableTableManager(
    _$AppDatabase db,
    $PlayerProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlayerProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlayerProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlayerProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> region = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int> officialRating = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlayerProfilesCompanion(
                region: region,
                name: name,
                title: title,
                officialRating: officialRating,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String region,
                required String name,
                Value<String?> title = const Value.absent(),
                required int officialRating,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlayerProfilesCompanion.insert(
                region: region,
                name: name,
                title: title,
                officialRating: officialRating,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlayerProfilesTable, DbPlayerProfile>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlayerProfilesTable,
                    DbPlayerProfile
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlayerProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlayerProfilesTable,
      DbPlayerProfile,
      $$PlayerProfilesTableFilterComposer,
      $$PlayerProfilesTableOrderingComposer,
      $$PlayerProfilesTableAnnotationComposer,
      $$PlayerProfilesTableCreateCompanionBuilder,
      $$PlayerProfilesTableUpdateCompanionBuilder,
      (
        DbPlayerProfile,
        BaseReferences<_$AppDatabase, $PlayerProfilesTable, DbPlayerProfile>,
      ),
      DbPlayerProfile,
      PrefetchHooks Function()
    >;
typedef $$ChartPlayStatsTableCreateCompanionBuilder =
    ChartPlayStatsCompanion Function({
      required String region,
      required String songId,
      required String type,
      required String difficulty,
      required int playCount,
      required DateTime lastPlayedAt,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$ChartPlayStatsTableUpdateCompanionBuilder =
    ChartPlayStatsCompanion Function({
      Value<String> region,
      Value<String> songId,
      Value<String> type,
      Value<String> difficulty,
      Value<int> playCount,
      Value<DateTime> lastPlayedAt,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$ChartPlayStatsTableFilterComposer
    extends Composer<_$AppDatabase, $ChartPlayStatsTable> {
  $$ChartPlayStatsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChartPlayStatsTableOrderingComposer
    extends Composer<_$AppDatabase, $ChartPlayStatsTable> {
  $$ChartPlayStatsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChartPlayStatsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChartPlayStatsTable> {
  $$ChartPlayStatsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<String> get songId =>
      $composableBuilder(column: $table.songId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get playCount =>
      $composableBuilder(column: $table.playCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$ChartPlayStatsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChartPlayStatsTable,
          DbChartPlayStats,
          $$ChartPlayStatsTableFilterComposer,
          $$ChartPlayStatsTableOrderingComposer,
          $$ChartPlayStatsTableAnnotationComposer,
          $$ChartPlayStatsTableCreateCompanionBuilder,
          $$ChartPlayStatsTableUpdateCompanionBuilder,
          (
            DbChartPlayStats,
            BaseReferences<
              _$AppDatabase,
              $ChartPlayStatsTable,
              DbChartPlayStats
            >,
          ),
          DbChartPlayStats,
          PrefetchHooks Function()
        > {
  $$ChartPlayStatsTableTableManager(
    _$AppDatabase db,
    $ChartPlayStatsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChartPlayStatsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChartPlayStatsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChartPlayStatsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> region = const Value.absent(),
                Value<String> songId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> difficulty = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime> lastPlayedAt = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartPlayStatsCompanion(
                region: region,
                songId: songId,
                type: type,
                difficulty: difficulty,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String region,
                required String songId,
                required String type,
                required String difficulty,
                required int playCount,
                required DateTime lastPlayedAt,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChartPlayStatsCompanion.insert(
                region: region,
                songId: songId,
                type: type,
                difficulty: difficulty,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChartPlayStatsTable, DbChartPlayStats>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ChartPlayStatsTable,
                    DbChartPlayStats
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChartPlayStatsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChartPlayStatsTable,
      DbChartPlayStats,
      $$ChartPlayStatsTableFilterComposer,
      $$ChartPlayStatsTableOrderingComposer,
      $$ChartPlayStatsTableAnnotationComposer,
      $$ChartPlayStatsTableCreateCompanionBuilder,
      $$ChartPlayStatsTableUpdateCompanionBuilder,
      (
        DbChartPlayStats,
        BaseReferences<_$AppDatabase, $ChartPlayStatsTable, DbChartPlayStats>,
      ),
      DbChartPlayStats,
      PrefetchHooks Function()
    >;
typedef $$MusicDetailPagesTableCreateCompanionBuilder =
    MusicDetailPagesCompanion Function({
      required String region,
      required String songId,
      required String type,
      Value<DateTime?> fetchedAt,
      Value<bool> scoreChanged,
      Value<DateTime?> skippedAt,
      Value<int> rowid,
    });
typedef $$MusicDetailPagesTableUpdateCompanionBuilder =
    MusicDetailPagesCompanion Function({
      Value<String> region,
      Value<String> songId,
      Value<String> type,
      Value<DateTime?> fetchedAt,
      Value<bool> scoreChanged,
      Value<DateTime?> skippedAt,
      Value<int> rowid,
    });

class $$MusicDetailPagesTableFilterComposer
    extends Composer<_$AppDatabase, $MusicDetailPagesTable> {
  $$MusicDetailPagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get scoreChanged => $composableBuilder(
    column: $table.scoreChanged,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get skippedAt => $composableBuilder(
    column: $table.skippedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MusicDetailPagesTableOrderingComposer
    extends Composer<_$AppDatabase, $MusicDetailPagesTable> {
  $$MusicDetailPagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get region => $composableBuilder(
    column: $table.region,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get songId => $composableBuilder(
    column: $table.songId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get scoreChanged => $composableBuilder(
    column: $table.scoreChanged,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get skippedAt => $composableBuilder(
    column: $table.skippedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MusicDetailPagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MusicDetailPagesTable> {
  $$MusicDetailPagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<String> get songId =>
      $composableBuilder(column: $table.songId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumn<bool> get scoreChanged => $composableBuilder(
    column: $table.scoreChanged,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get skippedAt =>
      $composableBuilder(column: $table.skippedAt, builder: (column) => column);
}

class $$MusicDetailPagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MusicDetailPagesTable,
          DbMusicDetailPage,
          $$MusicDetailPagesTableFilterComposer,
          $$MusicDetailPagesTableOrderingComposer,
          $$MusicDetailPagesTableAnnotationComposer,
          $$MusicDetailPagesTableCreateCompanionBuilder,
          $$MusicDetailPagesTableUpdateCompanionBuilder,
          (
            DbMusicDetailPage,
            BaseReferences<
              _$AppDatabase,
              $MusicDetailPagesTable,
              DbMusicDetailPage
            >,
          ),
          DbMusicDetailPage,
          PrefetchHooks Function()
        > {
  $$MusicDetailPagesTableTableManager(
    _$AppDatabase db,
    $MusicDetailPagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MusicDetailPagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MusicDetailPagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MusicDetailPagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> region = const Value.absent(),
                Value<String> songId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<DateTime?> fetchedAt = const Value.absent(),
                Value<bool> scoreChanged = const Value.absent(),
                Value<DateTime?> skippedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicDetailPagesCompanion(
                region: region,
                songId: songId,
                type: type,
                fetchedAt: fetchedAt,
                scoreChanged: scoreChanged,
                skippedAt: skippedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String region,
                required String songId,
                required String type,
                Value<DateTime?> fetchedAt = const Value.absent(),
                Value<bool> scoreChanged = const Value.absent(),
                Value<DateTime?> skippedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicDetailPagesCompanion.insert(
                region: region,
                songId: songId,
                type: type,
                fetchedAt: fetchedAt,
                scoreChanged: scoreChanged,
                skippedAt: skippedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MusicDetailPagesTable, DbMusicDetailPage>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MusicDetailPagesTable,
                    DbMusicDetailPage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MusicDetailPagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MusicDetailPagesTable,
      DbMusicDetailPage,
      $$MusicDetailPagesTableFilterComposer,
      $$MusicDetailPagesTableOrderingComposer,
      $$MusicDetailPagesTableAnnotationComposer,
      $$MusicDetailPagesTableCreateCompanionBuilder,
      $$MusicDetailPagesTableUpdateCompanionBuilder,
      (
        DbMusicDetailPage,
        BaseReferences<
          _$AppDatabase,
          $MusicDetailPagesTable,
          DbMusicDetailPage
        >,
      ),
      DbMusicDetailPage,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          DbAppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            DbAppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, DbAppSetting>,
          ),
          DbAppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, DbAppSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    DbAppSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      DbAppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        DbAppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, DbAppSetting>,
      ),
      DbAppSetting,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SongsTableTableManager get songs =>
      $$SongsTableTableManager(_db, _db.songs);
  $$ChartsTableTableManager get charts =>
      $$ChartsTableTableManager(_db, _db.charts);
  $$VersionsTableTableManager get versions =>
      $$VersionsTableTableManager(_db, _db.versions);
  $$CatalogMetaTableTableManager get catalogMeta =>
      $$CatalogMetaTableTableManager(_db, _db.catalogMeta);
  $$BestRecordsTableTableManager get bestRecords =>
      $$BestRecordsTableTableManager(_db, _db.bestRecords);
  $$PlaysTableTableManager get plays =>
      $$PlaysTableTableManager(_db, _db.plays);
  $$PlayDetailsTableTableManager get playDetails =>
      $$PlayDetailsTableTableManager(_db, _db.playDetails);
  $$RatingSnapshotsTableTableManager get ratingSnapshots =>
      $$RatingSnapshotsTableTableManager(_db, _db.ratingSnapshots);
  $$PlayerProfilesTableTableManager get playerProfiles =>
      $$PlayerProfilesTableTableManager(_db, _db.playerProfiles);
  $$ChartPlayStatsTableTableManager get chartPlayStats =>
      $$ChartPlayStatsTableTableManager(_db, _db.chartPlayStats);
  $$MusicDetailPagesTableTableManager get musicDetailPages =>
      $$MusicDetailPagesTableTableManager(_db, _db.musicDetailPages);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
