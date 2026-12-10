// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $FoldersTable extends Folders with TableInfo<$FoldersTable, Folder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FoldersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<int> parentId = GeneratedColumn<int>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (parent_id IS NULL OR parent_id <> id)',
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
  static const VerificationMeta _pathRelMeta = const VerificationMeta(
    'pathRel',
  );
  @override
  late final GeneratedColumn<String> pathRel = GeneratedColumn<String>(
    'path_rel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    parentId,
    name,
    pathRel,
    sortOrder,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<Folder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('path_rel')) {
      context.handle(
        _pathRelMeta,
        pathRel.isAcceptableOrUnknown(data['path_rel']!, _pathRelMeta),
      );
    } else if (isInserting) {
      context.missing(_pathRelMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
  Folder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Folder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parent_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      pathRel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path_rel'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FoldersTable createAlias(String alias) {
    return $FoldersTable(attachedDatabase, alias);
  }
}

class Folder extends DataClass implements Insertable<Folder> {
  final int id;
  final int? parentId;
  final String name;
  final String pathRel;
  final int sortOrder;
  final int createdAt;
  final int updatedAt;
  const Folder({
    required this.id,
    this.parentId,
    required this.name,
    required this.pathRel,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<int>(parentId);
    }
    map['name'] = Variable<String>(name);
    map['path_rel'] = Variable<String>(pathRel);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  FoldersCompanion toCompanion(bool nullToAbsent) {
    return FoldersCompanion(
      id: Value(id),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      name: Value(name),
      pathRel: Value(pathRel),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Folder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Folder(
      id: serializer.fromJson<int>(json['id']),
      parentId: serializer.fromJson<int?>(json['parentId']),
      name: serializer.fromJson<String>(json['name']),
      pathRel: serializer.fromJson<String>(json['pathRel']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'parentId': serializer.toJson<int?>(parentId),
      'name': serializer.toJson<String>(name),
      'pathRel': serializer.toJson<String>(pathRel),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Folder copyWith({
    int? id,
    Value<int?> parentId = const Value.absent(),
    String? name,
    String? pathRel,
    int? sortOrder,
    int? createdAt,
    int? updatedAt,
  }) => Folder(
    id: id ?? this.id,
    parentId: parentId.present ? parentId.value : this.parentId,
    name: name ?? this.name,
    pathRel: pathRel ?? this.pathRel,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Folder copyWithCompanion(FoldersCompanion data) {
    return Folder(
      id: data.id.present ? data.id.value : this.id,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      name: data.name.present ? data.name.value : this.name,
      pathRel: data.pathRel.present ? data.pathRel.value : this.pathRel,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Folder(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('pathRel: $pathRel, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, parentId, name, pathRel, sortOrder, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Folder &&
          other.id == this.id &&
          other.parentId == this.parentId &&
          other.name == this.name &&
          other.pathRel == this.pathRel &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class FoldersCompanion extends UpdateCompanion<Folder> {
  final Value<int> id;
  final Value<int?> parentId;
  final Value<String> name;
  final Value<String> pathRel;
  final Value<int> sortOrder;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  const FoldersCompanion({
    this.id = const Value.absent(),
    this.parentId = const Value.absent(),
    this.name = const Value.absent(),
    this.pathRel = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  FoldersCompanion.insert({
    this.id = const Value.absent(),
    this.parentId = const Value.absent(),
    required String name,
    required String pathRel,
    this.sortOrder = const Value.absent(),
    required int createdAt,
    required int updatedAt,
  }) : name = Value(name),
       pathRel = Value(pathRel),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Folder> custom({
    Expression<int>? id,
    Expression<int>? parentId,
    Expression<String>? name,
    Expression<String>? pathRel,
    Expression<int>? sortOrder,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (parentId != null) 'parent_id': parentId,
      if (name != null) 'name': name,
      if (pathRel != null) 'path_rel': pathRel,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  FoldersCompanion copyWith({
    Value<int>? id,
    Value<int?>? parentId,
    Value<String>? name,
    Value<String>? pathRel,
    Value<int>? sortOrder,
    Value<int>? createdAt,
    Value<int>? updatedAt,
  }) {
    return FoldersCompanion(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      pathRel: pathRel ?? this.pathRel,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<int>(parentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (pathRel.present) {
      map['path_rel'] = Variable<String>(pathRel.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FoldersCompanion(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('pathRel: $pathRel, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $TracksTable extends Tracks with TableInfo<$TracksTable, Track> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TracksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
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
  static const VerificationMeta _titleNormMeta = const VerificationMeta(
    'titleNorm',
  );
  @override
  late final GeneratedColumn<String> titleNorm = GeneratedColumn<String>(
    'title_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishedAtMeta = const VerificationMeta(
    'publishedAt',
  );
  @override
  late final GeneratedColumn<String> publishedAt = GeneratedColumn<String>(
    'published_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<int> folderId = GeneratedColumn<int>(
    'folder_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES folders (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userEditedAtMeta = const VerificationMeta(
    'userEditedAt',
  );
  @override
  late final GeneratedColumn<int> userEditedAt = GeneratedColumn<int>(
    'user_edited_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ftsDirtyMeta = const VerificationMeta(
    'ftsDirty',
  );
  @override
  late final GeneratedColumn<int> ftsDirty = GeneratedColumn<int>(
    'fts_dirty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _completenessDirtyMeta = const VerificationMeta(
    'completenessDirty',
  );
  @override
  late final GeneratedColumn<int> completenessDirty = GeneratedColumn<int>(
    'completeness_dirty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    title,
    titleNorm,
    channel,
    durationMs,
    publishedAt,
    folderId,
    createdAt,
    updatedAt,
    userEditedAt,
    deletedAt,
    ftsDirty,
    completenessDirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Track> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('title_norm')) {
      context.handle(
        _titleNormMeta,
        titleNorm.isAcceptableOrUnknown(data['title_norm']!, _titleNormMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('published_at')) {
      context.handle(
        _publishedAtMeta,
        publishedAt.isAcceptableOrUnknown(
          data['published_at']!,
          _publishedAtMeta,
        ),
      );
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('user_edited_at')) {
      context.handle(
        _userEditedAtMeta,
        userEditedAt.isAcceptableOrUnknown(
          data['user_edited_at']!,
          _userEditedAtMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('fts_dirty')) {
      context.handle(
        _ftsDirtyMeta,
        ftsDirty.isAcceptableOrUnknown(data['fts_dirty']!, _ftsDirtyMeta),
      );
    }
    if (data.containsKey('completeness_dirty')) {
      context.handle(
        _completenessDirtyMeta,
        completenessDirty.isAcceptableOrUnknown(
          data['completeness_dirty']!,
          _completenessDirtyMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Track map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Track(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      titleNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_norm'],
      )!,
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      publishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}published_at'],
      ),
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}folder_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      userEditedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_edited_at'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      ftsDirty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fts_dirty'],
      )!,
      completenessDirty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completeness_dirty'],
      )!,
    );
  }

  @override
  $TracksTable createAlias(String alias) {
    return $TracksTable(attachedDatabase, alias);
  }
}

class Track extends DataClass implements Insertable<Track> {
  final int id;
  final String trackId;
  final String title;
  final String titleNorm;
  final String? channel;
  final int? durationMs;
  final String? publishedAt;
  final int? folderId;
  final int createdAt;
  final int updatedAt;
  final int? userEditedAt;
  final int? deletedAt;
  final int ftsDirty;
  final int completenessDirty;
  const Track({
    required this.id,
    required this.trackId,
    required this.title,
    required this.titleNorm,
    this.channel,
    this.durationMs,
    this.publishedAt,
    this.folderId,
    required this.createdAt,
    required this.updatedAt,
    this.userEditedAt,
    this.deletedAt,
    required this.ftsDirty,
    required this.completenessDirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['track_id'] = Variable<String>(trackId);
    map['title'] = Variable<String>(title);
    map['title_norm'] = Variable<String>(titleNorm);
    if (!nullToAbsent || channel != null) {
      map['channel'] = Variable<String>(channel);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || publishedAt != null) {
      map['published_at'] = Variable<String>(publishedAt);
    }
    if (!nullToAbsent || folderId != null) {
      map['folder_id'] = Variable<int>(folderId);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || userEditedAt != null) {
      map['user_edited_at'] = Variable<int>(userEditedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['fts_dirty'] = Variable<int>(ftsDirty);
    map['completeness_dirty'] = Variable<int>(completenessDirty);
    return map;
  }

  TracksCompanion toCompanion(bool nullToAbsent) {
    return TracksCompanion(
      id: Value(id),
      trackId: Value(trackId),
      title: Value(title),
      titleNorm: Value(titleNorm),
      channel: channel == null && nullToAbsent
          ? const Value.absent()
          : Value(channel),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      publishedAt: publishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedAt),
      folderId: folderId == null && nullToAbsent
          ? const Value.absent()
          : Value(folderId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      userEditedAt: userEditedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(userEditedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ftsDirty: Value(ftsDirty),
      completenessDirty: Value(completenessDirty),
    );
  }

  factory Track.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Track(
      id: serializer.fromJson<int>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      title: serializer.fromJson<String>(json['title']),
      titleNorm: serializer.fromJson<String>(json['titleNorm']),
      channel: serializer.fromJson<String?>(json['channel']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      publishedAt: serializer.fromJson<String?>(json['publishedAt']),
      folderId: serializer.fromJson<int?>(json['folderId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      userEditedAt: serializer.fromJson<int?>(json['userEditedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      ftsDirty: serializer.fromJson<int>(json['ftsDirty']),
      completenessDirty: serializer.fromJson<int>(json['completenessDirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'trackId': serializer.toJson<String>(trackId),
      'title': serializer.toJson<String>(title),
      'titleNorm': serializer.toJson<String>(titleNorm),
      'channel': serializer.toJson<String?>(channel),
      'durationMs': serializer.toJson<int?>(durationMs),
      'publishedAt': serializer.toJson<String?>(publishedAt),
      'folderId': serializer.toJson<int?>(folderId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'userEditedAt': serializer.toJson<int?>(userEditedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'ftsDirty': serializer.toJson<int>(ftsDirty),
      'completenessDirty': serializer.toJson<int>(completenessDirty),
    };
  }

  Track copyWith({
    int? id,
    String? trackId,
    String? title,
    String? titleNorm,
    Value<String?> channel = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<String?> publishedAt = const Value.absent(),
    Value<int?> folderId = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> userEditedAt = const Value.absent(),
    Value<int?> deletedAt = const Value.absent(),
    int? ftsDirty,
    int? completenessDirty,
  }) => Track(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    title: title ?? this.title,
    titleNorm: titleNorm ?? this.titleNorm,
    channel: channel.present ? channel.value : this.channel,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    publishedAt: publishedAt.present ? publishedAt.value : this.publishedAt,
    folderId: folderId.present ? folderId.value : this.folderId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    userEditedAt: userEditedAt.present ? userEditedAt.value : this.userEditedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ftsDirty: ftsDirty ?? this.ftsDirty,
    completenessDirty: completenessDirty ?? this.completenessDirty,
  );
  Track copyWithCompanion(TracksCompanion data) {
    return Track(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      title: data.title.present ? data.title.value : this.title,
      titleNorm: data.titleNorm.present ? data.titleNorm.value : this.titleNorm,
      channel: data.channel.present ? data.channel.value : this.channel,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      publishedAt: data.publishedAt.present
          ? data.publishedAt.value
          : this.publishedAt,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      userEditedAt: data.userEditedAt.present
          ? data.userEditedAt.value
          : this.userEditedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ftsDirty: data.ftsDirty.present ? data.ftsDirty.value : this.ftsDirty,
      completenessDirty: data.completenessDirty.present
          ? data.completenessDirty.value
          : this.completenessDirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Track(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('titleNorm: $titleNorm, ')
          ..write('channel: $channel, ')
          ..write('durationMs: $durationMs, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('folderId: $folderId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('userEditedAt: $userEditedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ftsDirty: $ftsDirty, ')
          ..write('completenessDirty: $completenessDirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    title,
    titleNorm,
    channel,
    durationMs,
    publishedAt,
    folderId,
    createdAt,
    updatedAt,
    userEditedAt,
    deletedAt,
    ftsDirty,
    completenessDirty,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Track &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.title == this.title &&
          other.titleNorm == this.titleNorm &&
          other.channel == this.channel &&
          other.durationMs == this.durationMs &&
          other.publishedAt == this.publishedAt &&
          other.folderId == this.folderId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.userEditedAt == this.userEditedAt &&
          other.deletedAt == this.deletedAt &&
          other.ftsDirty == this.ftsDirty &&
          other.completenessDirty == this.completenessDirty);
}

class TracksCompanion extends UpdateCompanion<Track> {
  final Value<int> id;
  final Value<String> trackId;
  final Value<String> title;
  final Value<String> titleNorm;
  final Value<String?> channel;
  final Value<int?> durationMs;
  final Value<String?> publishedAt;
  final Value<int?> folderId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> userEditedAt;
  final Value<int?> deletedAt;
  final Value<int> ftsDirty;
  final Value<int> completenessDirty;
  const TracksCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.title = const Value.absent(),
    this.titleNorm = const Value.absent(),
    this.channel = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.folderId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.userEditedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ftsDirty = const Value.absent(),
    this.completenessDirty = const Value.absent(),
  });
  TracksCompanion.insert({
    this.id = const Value.absent(),
    required String trackId,
    required String title,
    this.titleNorm = const Value.absent(),
    this.channel = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.folderId = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.userEditedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ftsDirty = const Value.absent(),
    this.completenessDirty = const Value.absent(),
  }) : trackId = Value(trackId),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Track> custom({
    Expression<int>? id,
    Expression<String>? trackId,
    Expression<String>? title,
    Expression<String>? titleNorm,
    Expression<String>? channel,
    Expression<int>? durationMs,
    Expression<String>? publishedAt,
    Expression<int>? folderId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? userEditedAt,
    Expression<int>? deletedAt,
    Expression<int>? ftsDirty,
    Expression<int>? completenessDirty,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (title != null) 'title': title,
      if (titleNorm != null) 'title_norm': titleNorm,
      if (channel != null) 'channel': channel,
      if (durationMs != null) 'duration_ms': durationMs,
      if (publishedAt != null) 'published_at': publishedAt,
      if (folderId != null) 'folder_id': folderId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (userEditedAt != null) 'user_edited_at': userEditedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ftsDirty != null) 'fts_dirty': ftsDirty,
      if (completenessDirty != null) 'completeness_dirty': completenessDirty,
    });
  }

  TracksCompanion copyWith({
    Value<int>? id,
    Value<String>? trackId,
    Value<String>? title,
    Value<String>? titleNorm,
    Value<String?>? channel,
    Value<int?>? durationMs,
    Value<String?>? publishedAt,
    Value<int?>? folderId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? userEditedAt,
    Value<int?>? deletedAt,
    Value<int>? ftsDirty,
    Value<int>? completenessDirty,
  }) {
    return TracksCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      title: title ?? this.title,
      titleNorm: titleNorm ?? this.titleNorm,
      channel: channel ?? this.channel,
      durationMs: durationMs ?? this.durationMs,
      publishedAt: publishedAt ?? this.publishedAt,
      folderId: folderId ?? this.folderId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userEditedAt: userEditedAt ?? this.userEditedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      ftsDirty: ftsDirty ?? this.ftsDirty,
      completenessDirty: completenessDirty ?? this.completenessDirty,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (titleNorm.present) {
      map['title_norm'] = Variable<String>(titleNorm.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (publishedAt.present) {
      map['published_at'] = Variable<String>(publishedAt.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<int>(folderId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (userEditedAt.present) {
      map['user_edited_at'] = Variable<int>(userEditedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (ftsDirty.present) {
      map['fts_dirty'] = Variable<int>(ftsDirty.value);
    }
    if (completenessDirty.present) {
      map['completeness_dirty'] = Variable<int>(completenessDirty.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TracksCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('titleNorm: $titleNorm, ')
          ..write('channel: $channel, ')
          ..write('durationMs: $durationMs, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('folderId: $folderId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('userEditedAt: $userEditedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ftsDirty: $ftsDirty, ')
          ..write('completenessDirty: $completenessDirty')
          ..write(')'))
        .toString();
  }
}

class $SourceRefTable extends SourceRef
    with TableInfo<$SourceRefTable, SourceRefData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SourceRefTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (kind IN (\'youtube\',\'mp3_file\',\'import\',\'import_url\'))',
  );
  static const VerificationMeta _nativeIdMeta = const VerificationMeta(
    'nativeId',
  );
  @override
  late final GeneratedColumn<String> nativeId = GeneratedColumn<String>(
    'native_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pathRelMeta = const VerificationMeta(
    'pathRel',
  );
  @override
  late final GeneratedColumn<String> pathRel = GeneratedColumn<String>(
    'path_rel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishedAtMeta = const VerificationMeta(
    'publishedAt',
  );
  @override
  late final GeneratedColumn<String> publishedAt = GeneratedColumn<String>(
    'published_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (sha256 IS NULL OR length(sha256) = 64)',
  );
  static const VerificationMeta _rawJsonMeta = const VerificationMeta(
    'rawJson',
  );
  @override
  late final GeneratedColumn<String> rawJson = GeneratedColumn<String>(
    'raw_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _observedAtMeta = const VerificationMeta(
    'observedAt',
  );
  @override
  late final GeneratedColumn<int> observedAt = GeneratedColumn<int>(
    'observed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(5),
  );
  static const VerificationMeta _isCanonicalMeta = const VerificationMeta(
    'isCanonical',
  );
  @override
  late final GeneratedColumn<int> isCanonical = GeneratedColumn<int>(
    'is_canonical',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isCurrentMeta = const VerificationMeta(
    'isCurrent',
  );
  @override
  late final GeneratedColumn<int> isCurrent = GeneratedColumn<int>(
    'is_current',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    trackId,
    kind,
    nativeId,
    url,
    pathRel,
    channel,
    durationMs,
    publishedAt,
    sha256,
    rawJson,
    observedAt,
    priority,
    isCanonical,
    isCurrent,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'source_ref';
  @override
  VerificationContext validateIntegrity(
    Insertable<SourceRefData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('native_id')) {
      context.handle(
        _nativeIdMeta,
        nativeId.isAcceptableOrUnknown(data['native_id']!, _nativeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_nativeIdMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('path_rel')) {
      context.handle(
        _pathRelMeta,
        pathRel.isAcceptableOrUnknown(data['path_rel']!, _pathRelMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('published_at')) {
      context.handle(
        _publishedAtMeta,
        publishedAt.isAcceptableOrUnknown(
          data['published_at']!,
          _publishedAtMeta,
        ),
      );
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    }
    if (data.containsKey('raw_json')) {
      context.handle(
        _rawJsonMeta,
        rawJson.isAcceptableOrUnknown(data['raw_json']!, _rawJsonMeta),
      );
    }
    if (data.containsKey('observed_at')) {
      context.handle(
        _observedAtMeta,
        observedAt.isAcceptableOrUnknown(data['observed_at']!, _observedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_observedAtMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('is_canonical')) {
      context.handle(
        _isCanonicalMeta,
        isCanonical.isAcceptableOrUnknown(
          data['is_canonical']!,
          _isCanonicalMeta,
        ),
      );
    }
    if (data.containsKey('is_current')) {
      context.handle(
        _isCurrentMeta,
        isCurrent.isAcceptableOrUnknown(data['is_current']!, _isCurrentMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId};
  @override
  SourceRefData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SourceRefData(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      nativeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}native_id'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      pathRel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path_rel'],
      ),
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      publishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}published_at'],
      ),
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      ),
      rawJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_json'],
      ),
      observedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}observed_at'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      isCanonical: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_canonical'],
      )!,
      isCurrent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_current'],
      )!,
    );
  }

  @override
  $SourceRefTable createAlias(String alias) {
    return $SourceRefTable(attachedDatabase, alias);
  }
}

class SourceRefData extends DataClass implements Insertable<SourceRefData> {
  final String sourceId;
  final String trackId;
  final String kind;
  final String nativeId;
  final String? url;
  final String? pathRel;
  final String? channel;
  final int? durationMs;
  final String? publishedAt;
  final String? sha256;

  /// JSON saneado: nunca credenciales ni tokens (T10).
  final String? rawJson;
  final int observedAt;
  final int priority;
  final int isCanonical;
  final int isCurrent;
  const SourceRefData({
    required this.sourceId,
    required this.trackId,
    required this.kind,
    required this.nativeId,
    this.url,
    this.pathRel,
    this.channel,
    this.durationMs,
    this.publishedAt,
    this.sha256,
    this.rawJson,
    required this.observedAt,
    required this.priority,
    required this.isCanonical,
    required this.isCurrent,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['track_id'] = Variable<String>(trackId);
    map['kind'] = Variable<String>(kind);
    map['native_id'] = Variable<String>(nativeId);
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    if (!nullToAbsent || pathRel != null) {
      map['path_rel'] = Variable<String>(pathRel);
    }
    if (!nullToAbsent || channel != null) {
      map['channel'] = Variable<String>(channel);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || publishedAt != null) {
      map['published_at'] = Variable<String>(publishedAt);
    }
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    if (!nullToAbsent || rawJson != null) {
      map['raw_json'] = Variable<String>(rawJson);
    }
    map['observed_at'] = Variable<int>(observedAt);
    map['priority'] = Variable<int>(priority);
    map['is_canonical'] = Variable<int>(isCanonical);
    map['is_current'] = Variable<int>(isCurrent);
    return map;
  }

  SourceRefCompanion toCompanion(bool nullToAbsent) {
    return SourceRefCompanion(
      sourceId: Value(sourceId),
      trackId: Value(trackId),
      kind: Value(kind),
      nativeId: Value(nativeId),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      pathRel: pathRel == null && nullToAbsent
          ? const Value.absent()
          : Value(pathRel),
      channel: channel == null && nullToAbsent
          ? const Value.absent()
          : Value(channel),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      publishedAt: publishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedAt),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      rawJson: rawJson == null && nullToAbsent
          ? const Value.absent()
          : Value(rawJson),
      observedAt: Value(observedAt),
      priority: Value(priority),
      isCanonical: Value(isCanonical),
      isCurrent: Value(isCurrent),
    );
  }

  factory SourceRefData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SourceRefData(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      kind: serializer.fromJson<String>(json['kind']),
      nativeId: serializer.fromJson<String>(json['nativeId']),
      url: serializer.fromJson<String?>(json['url']),
      pathRel: serializer.fromJson<String?>(json['pathRel']),
      channel: serializer.fromJson<String?>(json['channel']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      publishedAt: serializer.fromJson<String?>(json['publishedAt']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      rawJson: serializer.fromJson<String?>(json['rawJson']),
      observedAt: serializer.fromJson<int>(json['observedAt']),
      priority: serializer.fromJson<int>(json['priority']),
      isCanonical: serializer.fromJson<int>(json['isCanonical']),
      isCurrent: serializer.fromJson<int>(json['isCurrent']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'trackId': serializer.toJson<String>(trackId),
      'kind': serializer.toJson<String>(kind),
      'nativeId': serializer.toJson<String>(nativeId),
      'url': serializer.toJson<String?>(url),
      'pathRel': serializer.toJson<String?>(pathRel),
      'channel': serializer.toJson<String?>(channel),
      'durationMs': serializer.toJson<int?>(durationMs),
      'publishedAt': serializer.toJson<String?>(publishedAt),
      'sha256': serializer.toJson<String?>(sha256),
      'rawJson': serializer.toJson<String?>(rawJson),
      'observedAt': serializer.toJson<int>(observedAt),
      'priority': serializer.toJson<int>(priority),
      'isCanonical': serializer.toJson<int>(isCanonical),
      'isCurrent': serializer.toJson<int>(isCurrent),
    };
  }

  SourceRefData copyWith({
    String? sourceId,
    String? trackId,
    String? kind,
    String? nativeId,
    Value<String?> url = const Value.absent(),
    Value<String?> pathRel = const Value.absent(),
    Value<String?> channel = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<String?> publishedAt = const Value.absent(),
    Value<String?> sha256 = const Value.absent(),
    Value<String?> rawJson = const Value.absent(),
    int? observedAt,
    int? priority,
    int? isCanonical,
    int? isCurrent,
  }) => SourceRefData(
    sourceId: sourceId ?? this.sourceId,
    trackId: trackId ?? this.trackId,
    kind: kind ?? this.kind,
    nativeId: nativeId ?? this.nativeId,
    url: url.present ? url.value : this.url,
    pathRel: pathRel.present ? pathRel.value : this.pathRel,
    channel: channel.present ? channel.value : this.channel,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    publishedAt: publishedAt.present ? publishedAt.value : this.publishedAt,
    sha256: sha256.present ? sha256.value : this.sha256,
    rawJson: rawJson.present ? rawJson.value : this.rawJson,
    observedAt: observedAt ?? this.observedAt,
    priority: priority ?? this.priority,
    isCanonical: isCanonical ?? this.isCanonical,
    isCurrent: isCurrent ?? this.isCurrent,
  );
  SourceRefData copyWithCompanion(SourceRefCompanion data) {
    return SourceRefData(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      kind: data.kind.present ? data.kind.value : this.kind,
      nativeId: data.nativeId.present ? data.nativeId.value : this.nativeId,
      url: data.url.present ? data.url.value : this.url,
      pathRel: data.pathRel.present ? data.pathRel.value : this.pathRel,
      channel: data.channel.present ? data.channel.value : this.channel,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      publishedAt: data.publishedAt.present
          ? data.publishedAt.value
          : this.publishedAt,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      rawJson: data.rawJson.present ? data.rawJson.value : this.rawJson,
      observedAt: data.observedAt.present
          ? data.observedAt.value
          : this.observedAt,
      priority: data.priority.present ? data.priority.value : this.priority,
      isCanonical: data.isCanonical.present
          ? data.isCanonical.value
          : this.isCanonical,
      isCurrent: data.isCurrent.present ? data.isCurrent.value : this.isCurrent,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SourceRefData(')
          ..write('sourceId: $sourceId, ')
          ..write('trackId: $trackId, ')
          ..write('kind: $kind, ')
          ..write('nativeId: $nativeId, ')
          ..write('url: $url, ')
          ..write('pathRel: $pathRel, ')
          ..write('channel: $channel, ')
          ..write('durationMs: $durationMs, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('sha256: $sha256, ')
          ..write('rawJson: $rawJson, ')
          ..write('observedAt: $observedAt, ')
          ..write('priority: $priority, ')
          ..write('isCanonical: $isCanonical, ')
          ..write('isCurrent: $isCurrent')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    trackId,
    kind,
    nativeId,
    url,
    pathRel,
    channel,
    durationMs,
    publishedAt,
    sha256,
    rawJson,
    observedAt,
    priority,
    isCanonical,
    isCurrent,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SourceRefData &&
          other.sourceId == this.sourceId &&
          other.trackId == this.trackId &&
          other.kind == this.kind &&
          other.nativeId == this.nativeId &&
          other.url == this.url &&
          other.pathRel == this.pathRel &&
          other.channel == this.channel &&
          other.durationMs == this.durationMs &&
          other.publishedAt == this.publishedAt &&
          other.sha256 == this.sha256 &&
          other.rawJson == this.rawJson &&
          other.observedAt == this.observedAt &&
          other.priority == this.priority &&
          other.isCanonical == this.isCanonical &&
          other.isCurrent == this.isCurrent);
}

class SourceRefCompanion extends UpdateCompanion<SourceRefData> {
  final Value<String> sourceId;
  final Value<String> trackId;
  final Value<String> kind;
  final Value<String> nativeId;
  final Value<String?> url;
  final Value<String?> pathRel;
  final Value<String?> channel;
  final Value<int?> durationMs;
  final Value<String?> publishedAt;
  final Value<String?> sha256;
  final Value<String?> rawJson;
  final Value<int> observedAt;
  final Value<int> priority;
  final Value<int> isCanonical;
  final Value<int> isCurrent;
  final Value<int> rowid;
  const SourceRefCompanion({
    this.sourceId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.kind = const Value.absent(),
    this.nativeId = const Value.absent(),
    this.url = const Value.absent(),
    this.pathRel = const Value.absent(),
    this.channel = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.rawJson = const Value.absent(),
    this.observedAt = const Value.absent(),
    this.priority = const Value.absent(),
    this.isCanonical = const Value.absent(),
    this.isCurrent = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SourceRefCompanion.insert({
    required String sourceId,
    required String trackId,
    required String kind,
    required String nativeId,
    this.url = const Value.absent(),
    this.pathRel = const Value.absent(),
    this.channel = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.rawJson = const Value.absent(),
    required int observedAt,
    this.priority = const Value.absent(),
    this.isCanonical = const Value.absent(),
    this.isCurrent = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       trackId = Value(trackId),
       kind = Value(kind),
       nativeId = Value(nativeId),
       observedAt = Value(observedAt);
  static Insertable<SourceRefData> custom({
    Expression<String>? sourceId,
    Expression<String>? trackId,
    Expression<String>? kind,
    Expression<String>? nativeId,
    Expression<String>? url,
    Expression<String>? pathRel,
    Expression<String>? channel,
    Expression<int>? durationMs,
    Expression<String>? publishedAt,
    Expression<String>? sha256,
    Expression<String>? rawJson,
    Expression<int>? observedAt,
    Expression<int>? priority,
    Expression<int>? isCanonical,
    Expression<int>? isCurrent,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (trackId != null) 'track_id': trackId,
      if (kind != null) 'kind': kind,
      if (nativeId != null) 'native_id': nativeId,
      if (url != null) 'url': url,
      if (pathRel != null) 'path_rel': pathRel,
      if (channel != null) 'channel': channel,
      if (durationMs != null) 'duration_ms': durationMs,
      if (publishedAt != null) 'published_at': publishedAt,
      if (sha256 != null) 'sha256': sha256,
      if (rawJson != null) 'raw_json': rawJson,
      if (observedAt != null) 'observed_at': observedAt,
      if (priority != null) 'priority': priority,
      if (isCanonical != null) 'is_canonical': isCanonical,
      if (isCurrent != null) 'is_current': isCurrent,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SourceRefCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? trackId,
    Value<String>? kind,
    Value<String>? nativeId,
    Value<String?>? url,
    Value<String?>? pathRel,
    Value<String?>? channel,
    Value<int?>? durationMs,
    Value<String?>? publishedAt,
    Value<String?>? sha256,
    Value<String?>? rawJson,
    Value<int>? observedAt,
    Value<int>? priority,
    Value<int>? isCanonical,
    Value<int>? isCurrent,
    Value<int>? rowid,
  }) {
    return SourceRefCompanion(
      sourceId: sourceId ?? this.sourceId,
      trackId: trackId ?? this.trackId,
      kind: kind ?? this.kind,
      nativeId: nativeId ?? this.nativeId,
      url: url ?? this.url,
      pathRel: pathRel ?? this.pathRel,
      channel: channel ?? this.channel,
      durationMs: durationMs ?? this.durationMs,
      publishedAt: publishedAt ?? this.publishedAt,
      sha256: sha256 ?? this.sha256,
      rawJson: rawJson ?? this.rawJson,
      observedAt: observedAt ?? this.observedAt,
      priority: priority ?? this.priority,
      isCanonical: isCanonical ?? this.isCanonical,
      isCurrent: isCurrent ?? this.isCurrent,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (nativeId.present) {
      map['native_id'] = Variable<String>(nativeId.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (pathRel.present) {
      map['path_rel'] = Variable<String>(pathRel.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (publishedAt.present) {
      map['published_at'] = Variable<String>(publishedAt.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (rawJson.present) {
      map['raw_json'] = Variable<String>(rawJson.value);
    }
    if (observedAt.present) {
      map['observed_at'] = Variable<int>(observedAt.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (isCanonical.present) {
      map['is_canonical'] = Variable<int>(isCanonical.value);
    }
    if (isCurrent.present) {
      map['is_current'] = Variable<int>(isCurrent.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SourceRefCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('trackId: $trackId, ')
          ..write('kind: $kind, ')
          ..write('nativeId: $nativeId, ')
          ..write('url: $url, ')
          ..write('pathRel: $pathRel, ')
          ..write('channel: $channel, ')
          ..write('durationMs: $durationMs, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('sha256: $sha256, ')
          ..write('rawJson: $rawJson, ')
          ..write('observedAt: $observedAt, ')
          ..write('priority: $priority, ')
          ..write('isCanonical: $isCanonical, ')
          ..write('isCurrent: $isCurrent, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackProvenanceTable extends TrackProvenance
    with TableInfo<$TrackProvenanceTable, TrackProvenanceData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackProvenanceTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _originKindMeta = const VerificationMeta(
    'originKind',
  );
  @override
  late final GeneratedColumn<String> originKind = GeneratedColumn<String>(
    'origin_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _licenseMeta = const VerificationMeta(
    'license',
  );
  @override
  late final GeneratedColumn<String> license = GeneratedColumn<String>(
    'license',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _authorizationRefMeta = const VerificationMeta(
    'authorizationRef',
  );
  @override
  late final GeneratedColumn<String> authorizationRef = GeneratedColumn<String>(
    'authorization_ref',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _acquiredAtMeta = const VerificationMeta(
    'acquiredAt',
  );
  @override
  late final GeneratedColumn<int> acquiredAt = GeneratedColumn<int>(
    'acquired_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    originKind,
    license,
    authorizationRef,
    acquiredAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_provenance';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackProvenanceData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('origin_kind')) {
      context.handle(
        _originKindMeta,
        originKind.isAcceptableOrUnknown(data['origin_kind']!, _originKindMeta),
      );
    } else if (isInserting) {
      context.missing(_originKindMeta);
    }
    if (data.containsKey('license')) {
      context.handle(
        _licenseMeta,
        license.isAcceptableOrUnknown(data['license']!, _licenseMeta),
      );
    }
    if (data.containsKey('authorization_ref')) {
      context.handle(
        _authorizationRefMeta,
        authorizationRef.isAcceptableOrUnknown(
          data['authorization_ref']!,
          _authorizationRefMeta,
        ),
      );
    }
    if (data.containsKey('acquired_at')) {
      context.handle(
        _acquiredAtMeta,
        acquiredAt.isAcceptableOrUnknown(data['acquired_at']!, _acquiredAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  TrackProvenanceData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackProvenanceData(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      originKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_kind'],
      )!,
      license: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}license'],
      ),
      authorizationRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}authorization_ref'],
      ),
      acquiredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}acquired_at'],
      ),
    );
  }

  @override
  $TrackProvenanceTable createAlias(String alias) {
    return $TrackProvenanceTable(attachedDatabase, alias);
  }
}

class TrackProvenanceData extends DataClass
    implements Insertable<TrackProvenanceData> {
  final String trackId;
  final String originKind;
  final String? license;
  final String? authorizationRef;
  final int? acquiredAt;
  const TrackProvenanceData({
    required this.trackId,
    required this.originKind,
    this.license,
    this.authorizationRef,
    this.acquiredAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['origin_kind'] = Variable<String>(originKind);
    if (!nullToAbsent || license != null) {
      map['license'] = Variable<String>(license);
    }
    if (!nullToAbsent || authorizationRef != null) {
      map['authorization_ref'] = Variable<String>(authorizationRef);
    }
    if (!nullToAbsent || acquiredAt != null) {
      map['acquired_at'] = Variable<int>(acquiredAt);
    }
    return map;
  }

  TrackProvenanceCompanion toCompanion(bool nullToAbsent) {
    return TrackProvenanceCompanion(
      trackId: Value(trackId),
      originKind: Value(originKind),
      license: license == null && nullToAbsent
          ? const Value.absent()
          : Value(license),
      authorizationRef: authorizationRef == null && nullToAbsent
          ? const Value.absent()
          : Value(authorizationRef),
      acquiredAt: acquiredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(acquiredAt),
    );
  }

  factory TrackProvenanceData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackProvenanceData(
      trackId: serializer.fromJson<String>(json['trackId']),
      originKind: serializer.fromJson<String>(json['originKind']),
      license: serializer.fromJson<String?>(json['license']),
      authorizationRef: serializer.fromJson<String?>(json['authorizationRef']),
      acquiredAt: serializer.fromJson<int?>(json['acquiredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'originKind': serializer.toJson<String>(originKind),
      'license': serializer.toJson<String?>(license),
      'authorizationRef': serializer.toJson<String?>(authorizationRef),
      'acquiredAt': serializer.toJson<int?>(acquiredAt),
    };
  }

  TrackProvenanceData copyWith({
    String? trackId,
    String? originKind,
    Value<String?> license = const Value.absent(),
    Value<String?> authorizationRef = const Value.absent(),
    Value<int?> acquiredAt = const Value.absent(),
  }) => TrackProvenanceData(
    trackId: trackId ?? this.trackId,
    originKind: originKind ?? this.originKind,
    license: license.present ? license.value : this.license,
    authorizationRef: authorizationRef.present
        ? authorizationRef.value
        : this.authorizationRef,
    acquiredAt: acquiredAt.present ? acquiredAt.value : this.acquiredAt,
  );
  TrackProvenanceData copyWithCompanion(TrackProvenanceCompanion data) {
    return TrackProvenanceData(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      originKind: data.originKind.present
          ? data.originKind.value
          : this.originKind,
      license: data.license.present ? data.license.value : this.license,
      authorizationRef: data.authorizationRef.present
          ? data.authorizationRef.value
          : this.authorizationRef,
      acquiredAt: data.acquiredAt.present
          ? data.acquiredAt.value
          : this.acquiredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackProvenanceData(')
          ..write('trackId: $trackId, ')
          ..write('originKind: $originKind, ')
          ..write('license: $license, ')
          ..write('authorizationRef: $authorizationRef, ')
          ..write('acquiredAt: $acquiredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(trackId, originKind, license, authorizationRef, acquiredAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackProvenanceData &&
          other.trackId == this.trackId &&
          other.originKind == this.originKind &&
          other.license == this.license &&
          other.authorizationRef == this.authorizationRef &&
          other.acquiredAt == this.acquiredAt);
}

class TrackProvenanceCompanion extends UpdateCompanion<TrackProvenanceData> {
  final Value<String> trackId;
  final Value<String> originKind;
  final Value<String?> license;
  final Value<String?> authorizationRef;
  final Value<int?> acquiredAt;
  final Value<int> rowid;
  const TrackProvenanceCompanion({
    this.trackId = const Value.absent(),
    this.originKind = const Value.absent(),
    this.license = const Value.absent(),
    this.authorizationRef = const Value.absent(),
    this.acquiredAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackProvenanceCompanion.insert({
    required String trackId,
    required String originKind,
    this.license = const Value.absent(),
    this.authorizationRef = const Value.absent(),
    this.acquiredAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       originKind = Value(originKind);
  static Insertable<TrackProvenanceData> custom({
    Expression<String>? trackId,
    Expression<String>? originKind,
    Expression<String>? license,
    Expression<String>? authorizationRef,
    Expression<int>? acquiredAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (originKind != null) 'origin_kind': originKind,
      if (license != null) 'license': license,
      if (authorizationRef != null) 'authorization_ref': authorizationRef,
      if (acquiredAt != null) 'acquired_at': acquiredAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackProvenanceCompanion copyWith({
    Value<String>? trackId,
    Value<String>? originKind,
    Value<String?>? license,
    Value<String?>? authorizationRef,
    Value<int?>? acquiredAt,
    Value<int>? rowid,
  }) {
    return TrackProvenanceCompanion(
      trackId: trackId ?? this.trackId,
      originKind: originKind ?? this.originKind,
      license: license ?? this.license,
      authorizationRef: authorizationRef ?? this.authorizationRef,
      acquiredAt: acquiredAt ?? this.acquiredAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (originKind.present) {
      map['origin_kind'] = Variable<String>(originKind.value);
    }
    if (license.present) {
      map['license'] = Variable<String>(license.value);
    }
    if (authorizationRef.present) {
      map['authorization_ref'] = Variable<String>(authorizationRef.value);
    }
    if (acquiredAt.present) {
      map['acquired_at'] = Variable<int>(acquiredAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackProvenanceCompanion(')
          ..write('trackId: $trackId, ')
          ..write('originKind: $originKind, ')
          ..write('license: $license, ')
          ..write('authorizationRef: $authorizationRef, ')
          ..write('acquiredAt: $acquiredAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChartSnapshotsTable extends ChartSnapshots
    with TableInfo<$ChartSnapshotsTable, ChartSnapshot> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChartSnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chartTypeMeta = const VerificationMeta(
    'chartType',
  );
  @override
  late final GeneratedColumn<String> chartType = GeneratedColumn<String>(
    'chart_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _regionCodeMeta = const VerificationMeta(
    'regionCode',
  );
  @override
  late final GeneratedColumn<String> regionCode = GeneratedColumn<String>(
    'region_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<int> fetchedAt = GeneratedColumn<int>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _etagMeta = const VerificationMeta('etag');
  @override
  late final GeneratedColumn<String> etag = GeneratedColumn<String>(
    'etag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    chartType,
    regionCode,
    categoryId,
    fetchedAt,
    etag,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chart_snapshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChartSnapshot> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('chart_type')) {
      context.handle(
        _chartTypeMeta,
        chartType.isAcceptableOrUnknown(data['chart_type']!, _chartTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_chartTypeMeta);
    }
    if (data.containsKey('region_code')) {
      context.handle(
        _regionCodeMeta,
        regionCode.isAcceptableOrUnknown(data['region_code']!, _regionCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_regionCodeMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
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
    if (data.containsKey('etag')) {
      context.handle(
        _etagMeta,
        etag.isAcceptableOrUnknown(data['etag']!, _etagMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChartSnapshot map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChartSnapshot(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      chartType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chart_type'],
      )!,
      regionCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}region_code'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched_at'],
      )!,
      etag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}etag'],
      ),
    );
  }

  @override
  $ChartSnapshotsTable createAlias(String alias) {
    return $ChartSnapshotsTable(attachedDatabase, alias);
  }
}

class ChartSnapshot extends DataClass implements Insertable<ChartSnapshot> {
  final String id;
  final String chartType;
  final String regionCode;
  final String? categoryId;
  final int fetchedAt;
  final String? etag;
  const ChartSnapshot({
    required this.id,
    required this.chartType,
    required this.regionCode,
    this.categoryId,
    required this.fetchedAt,
    this.etag,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['chart_type'] = Variable<String>(chartType);
    map['region_code'] = Variable<String>(regionCode);
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    map['fetched_at'] = Variable<int>(fetchedAt);
    if (!nullToAbsent || etag != null) {
      map['etag'] = Variable<String>(etag);
    }
    return map;
  }

  ChartSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return ChartSnapshotsCompanion(
      id: Value(id),
      chartType: Value(chartType),
      regionCode: Value(regionCode),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      fetchedAt: Value(fetchedAt),
      etag: etag == null && nullToAbsent ? const Value.absent() : Value(etag),
    );
  }

  factory ChartSnapshot.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChartSnapshot(
      id: serializer.fromJson<String>(json['id']),
      chartType: serializer.fromJson<String>(json['chartType']),
      regionCode: serializer.fromJson<String>(json['regionCode']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      fetchedAt: serializer.fromJson<int>(json['fetchedAt']),
      etag: serializer.fromJson<String?>(json['etag']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'chartType': serializer.toJson<String>(chartType),
      'regionCode': serializer.toJson<String>(regionCode),
      'categoryId': serializer.toJson<String?>(categoryId),
      'fetchedAt': serializer.toJson<int>(fetchedAt),
      'etag': serializer.toJson<String?>(etag),
    };
  }

  ChartSnapshot copyWith({
    String? id,
    String? chartType,
    String? regionCode,
    Value<String?> categoryId = const Value.absent(),
    int? fetchedAt,
    Value<String?> etag = const Value.absent(),
  }) => ChartSnapshot(
    id: id ?? this.id,
    chartType: chartType ?? this.chartType,
    regionCode: regionCode ?? this.regionCode,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    etag: etag.present ? etag.value : this.etag,
  );
  ChartSnapshot copyWithCompanion(ChartSnapshotsCompanion data) {
    return ChartSnapshot(
      id: data.id.present ? data.id.value : this.id,
      chartType: data.chartType.present ? data.chartType.value : this.chartType,
      regionCode: data.regionCode.present
          ? data.regionCode.value
          : this.regionCode,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      etag: data.etag.present ? data.etag.value : this.etag,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChartSnapshot(')
          ..write('id: $id, ')
          ..write('chartType: $chartType, ')
          ..write('regionCode: $regionCode, ')
          ..write('categoryId: $categoryId, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('etag: $etag')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, chartType, regionCode, categoryId, fetchedAt, etag);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChartSnapshot &&
          other.id == this.id &&
          other.chartType == this.chartType &&
          other.regionCode == this.regionCode &&
          other.categoryId == this.categoryId &&
          other.fetchedAt == this.fetchedAt &&
          other.etag == this.etag);
}

class ChartSnapshotsCompanion extends UpdateCompanion<ChartSnapshot> {
  final Value<String> id;
  final Value<String> chartType;
  final Value<String> regionCode;
  final Value<String?> categoryId;
  final Value<int> fetchedAt;
  final Value<String?> etag;
  final Value<int> rowid;
  const ChartSnapshotsCompanion({
    this.id = const Value.absent(),
    this.chartType = const Value.absent(),
    this.regionCode = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.etag = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChartSnapshotsCompanion.insert({
    required String id,
    required String chartType,
    required String regionCode,
    this.categoryId = const Value.absent(),
    required int fetchedAt,
    this.etag = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       chartType = Value(chartType),
       regionCode = Value(regionCode),
       fetchedAt = Value(fetchedAt);
  static Insertable<ChartSnapshot> custom({
    Expression<String>? id,
    Expression<String>? chartType,
    Expression<String>? regionCode,
    Expression<String>? categoryId,
    Expression<int>? fetchedAt,
    Expression<String>? etag,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chartType != null) 'chart_type': chartType,
      if (regionCode != null) 'region_code': regionCode,
      if (categoryId != null) 'category_id': categoryId,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (etag != null) 'etag': etag,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChartSnapshotsCompanion copyWith({
    Value<String>? id,
    Value<String>? chartType,
    Value<String>? regionCode,
    Value<String?>? categoryId,
    Value<int>? fetchedAt,
    Value<String?>? etag,
    Value<int>? rowid,
  }) {
    return ChartSnapshotsCompanion(
      id: id ?? this.id,
      chartType: chartType ?? this.chartType,
      regionCode: regionCode ?? this.regionCode,
      categoryId: categoryId ?? this.categoryId,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      etag: etag ?? this.etag,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (chartType.present) {
      map['chart_type'] = Variable<String>(chartType.value);
    }
    if (regionCode.present) {
      map['region_code'] = Variable<String>(regionCode.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(fetchedAt.value);
    }
    if (etag.present) {
      map['etag'] = Variable<String>(etag.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChartSnapshotsCompanion(')
          ..write('id: $id, ')
          ..write('chartType: $chartType, ')
          ..write('regionCode: $regionCode, ')
          ..write('categoryId: $categoryId, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('etag: $etag, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChartEntriesTable extends ChartEntries
    with TableInfo<$ChartEntriesTable, ChartEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChartEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _snapshotIdMeta = const VerificationMeta(
    'snapshotId',
  );
  @override
  late final GeneratedColumn<String> snapshotId = GeneratedColumn<String>(
    'snapshot_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES chart_snapshots (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _rankMeta = const VerificationMeta('rank');
  @override
  late final GeneratedColumn<int> rank = GeneratedColumn<int>(
    'rank',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rankDeltaMeta = const VerificationMeta(
    'rankDelta',
  );
  @override
  late final GeneratedColumn<int> rankDelta = GeneratedColumn<int>(
    'rank_delta',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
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
  static const VerificationMeta _artistOrChannelMeta = const VerificationMeta(
    'artistOrChannel',
  );
  @override
  late final GeneratedColumn<String> artistOrChannel = GeneratedColumn<String>(
    'artist_or_channel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _thumbnailUrlMeta = const VerificationMeta(
    'thumbnailUrl',
  );
  @override
  late final GeneratedColumn<String> thumbnailUrl = GeneratedColumn<String>(
    'thumbnail_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    snapshotId,
    rank,
    rankDelta,
    entityId,
    title,
    artistOrChannel,
    thumbnailUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chart_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChartEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('snapshot_id')) {
      context.handle(
        _snapshotIdMeta,
        snapshotId.isAcceptableOrUnknown(data['snapshot_id']!, _snapshotIdMeta),
      );
    } else if (isInserting) {
      context.missing(_snapshotIdMeta);
    }
    if (data.containsKey('rank')) {
      context.handle(
        _rankMeta,
        rank.isAcceptableOrUnknown(data['rank']!, _rankMeta),
      );
    } else if (isInserting) {
      context.missing(_rankMeta);
    }
    if (data.containsKey('rank_delta')) {
      context.handle(
        _rankDeltaMeta,
        rankDelta.isAcceptableOrUnknown(data['rank_delta']!, _rankDeltaMeta),
      );
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist_or_channel')) {
      context.handle(
        _artistOrChannelMeta,
        artistOrChannel.isAcceptableOrUnknown(
          data['artist_or_channel']!,
          _artistOrChannelMeta,
        ),
      );
    }
    if (data.containsKey('thumbnail_url')) {
      context.handle(
        _thumbnailUrlMeta,
        thumbnailUrl.isAcceptableOrUnknown(
          data['thumbnail_url']!,
          _thumbnailUrlMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {snapshotId, rank};
  @override
  ChartEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChartEntry(
      snapshotId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}snapshot_id'],
      )!,
      rank: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rank'],
      )!,
      rankDelta: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rank_delta'],
      ),
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artistOrChannel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_or_channel'],
      ),
      thumbnailUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_url'],
      ),
    );
  }

  @override
  $ChartEntriesTable createAlias(String alias) {
    return $ChartEntriesTable(attachedDatabase, alias);
  }
}

class ChartEntry extends DataClass implements Insertable<ChartEntry> {
  final String snapshotId;
  final int rank;
  final int? rankDelta;
  final String entityId;
  final String title;
  final String? artistOrChannel;
  final String? thumbnailUrl;
  const ChartEntry({
    required this.snapshotId,
    required this.rank,
    this.rankDelta,
    required this.entityId,
    required this.title,
    this.artistOrChannel,
    this.thumbnailUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['snapshot_id'] = Variable<String>(snapshotId);
    map['rank'] = Variable<int>(rank);
    if (!nullToAbsent || rankDelta != null) {
      map['rank_delta'] = Variable<int>(rankDelta);
    }
    map['entity_id'] = Variable<String>(entityId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || artistOrChannel != null) {
      map['artist_or_channel'] = Variable<String>(artistOrChannel);
    }
    if (!nullToAbsent || thumbnailUrl != null) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl);
    }
    return map;
  }

  ChartEntriesCompanion toCompanion(bool nullToAbsent) {
    return ChartEntriesCompanion(
      snapshotId: Value(snapshotId),
      rank: Value(rank),
      rankDelta: rankDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(rankDelta),
      entityId: Value(entityId),
      title: Value(title),
      artistOrChannel: artistOrChannel == null && nullToAbsent
          ? const Value.absent()
          : Value(artistOrChannel),
      thumbnailUrl: thumbnailUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailUrl),
    );
  }

  factory ChartEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChartEntry(
      snapshotId: serializer.fromJson<String>(json['snapshotId']),
      rank: serializer.fromJson<int>(json['rank']),
      rankDelta: serializer.fromJson<int?>(json['rankDelta']),
      entityId: serializer.fromJson<String>(json['entityId']),
      title: serializer.fromJson<String>(json['title']),
      artistOrChannel: serializer.fromJson<String?>(json['artistOrChannel']),
      thumbnailUrl: serializer.fromJson<String?>(json['thumbnailUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'snapshotId': serializer.toJson<String>(snapshotId),
      'rank': serializer.toJson<int>(rank),
      'rankDelta': serializer.toJson<int?>(rankDelta),
      'entityId': serializer.toJson<String>(entityId),
      'title': serializer.toJson<String>(title),
      'artistOrChannel': serializer.toJson<String?>(artistOrChannel),
      'thumbnailUrl': serializer.toJson<String?>(thumbnailUrl),
    };
  }

  ChartEntry copyWith({
    String? snapshotId,
    int? rank,
    Value<int?> rankDelta = const Value.absent(),
    String? entityId,
    String? title,
    Value<String?> artistOrChannel = const Value.absent(),
    Value<String?> thumbnailUrl = const Value.absent(),
  }) => ChartEntry(
    snapshotId: snapshotId ?? this.snapshotId,
    rank: rank ?? this.rank,
    rankDelta: rankDelta.present ? rankDelta.value : this.rankDelta,
    entityId: entityId ?? this.entityId,
    title: title ?? this.title,
    artistOrChannel: artistOrChannel.present
        ? artistOrChannel.value
        : this.artistOrChannel,
    thumbnailUrl: thumbnailUrl.present ? thumbnailUrl.value : this.thumbnailUrl,
  );
  ChartEntry copyWithCompanion(ChartEntriesCompanion data) {
    return ChartEntry(
      snapshotId: data.snapshotId.present
          ? data.snapshotId.value
          : this.snapshotId,
      rank: data.rank.present ? data.rank.value : this.rank,
      rankDelta: data.rankDelta.present ? data.rankDelta.value : this.rankDelta,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      title: data.title.present ? data.title.value : this.title,
      artistOrChannel: data.artistOrChannel.present
          ? data.artistOrChannel.value
          : this.artistOrChannel,
      thumbnailUrl: data.thumbnailUrl.present
          ? data.thumbnailUrl.value
          : this.thumbnailUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChartEntry(')
          ..write('snapshotId: $snapshotId, ')
          ..write('rank: $rank, ')
          ..write('rankDelta: $rankDelta, ')
          ..write('entityId: $entityId, ')
          ..write('title: $title, ')
          ..write('artistOrChannel: $artistOrChannel, ')
          ..write('thumbnailUrl: $thumbnailUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    snapshotId,
    rank,
    rankDelta,
    entityId,
    title,
    artistOrChannel,
    thumbnailUrl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChartEntry &&
          other.snapshotId == this.snapshotId &&
          other.rank == this.rank &&
          other.rankDelta == this.rankDelta &&
          other.entityId == this.entityId &&
          other.title == this.title &&
          other.artistOrChannel == this.artistOrChannel &&
          other.thumbnailUrl == this.thumbnailUrl);
}

class ChartEntriesCompanion extends UpdateCompanion<ChartEntry> {
  final Value<String> snapshotId;
  final Value<int> rank;
  final Value<int?> rankDelta;
  final Value<String> entityId;
  final Value<String> title;
  final Value<String?> artistOrChannel;
  final Value<String?> thumbnailUrl;
  final Value<int> rowid;
  const ChartEntriesCompanion({
    this.snapshotId = const Value.absent(),
    this.rank = const Value.absent(),
    this.rankDelta = const Value.absent(),
    this.entityId = const Value.absent(),
    this.title = const Value.absent(),
    this.artistOrChannel = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChartEntriesCompanion.insert({
    required String snapshotId,
    required int rank,
    this.rankDelta = const Value.absent(),
    required String entityId,
    required String title,
    this.artistOrChannel = const Value.absent(),
    this.thumbnailUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : snapshotId = Value(snapshotId),
       rank = Value(rank),
       entityId = Value(entityId),
       title = Value(title);
  static Insertable<ChartEntry> custom({
    Expression<String>? snapshotId,
    Expression<int>? rank,
    Expression<int>? rankDelta,
    Expression<String>? entityId,
    Expression<String>? title,
    Expression<String>? artistOrChannel,
    Expression<String>? thumbnailUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (snapshotId != null) 'snapshot_id': snapshotId,
      if (rank != null) 'rank': rank,
      if (rankDelta != null) 'rank_delta': rankDelta,
      if (entityId != null) 'entity_id': entityId,
      if (title != null) 'title': title,
      if (artistOrChannel != null) 'artist_or_channel': artistOrChannel,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChartEntriesCompanion copyWith({
    Value<String>? snapshotId,
    Value<int>? rank,
    Value<int?>? rankDelta,
    Value<String>? entityId,
    Value<String>? title,
    Value<String?>? artistOrChannel,
    Value<String?>? thumbnailUrl,
    Value<int>? rowid,
  }) {
    return ChartEntriesCompanion(
      snapshotId: snapshotId ?? this.snapshotId,
      rank: rank ?? this.rank,
      rankDelta: rankDelta ?? this.rankDelta,
      entityId: entityId ?? this.entityId,
      title: title ?? this.title,
      artistOrChannel: artistOrChannel ?? this.artistOrChannel,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (snapshotId.present) {
      map['snapshot_id'] = Variable<String>(snapshotId.value);
    }
    if (rank.present) {
      map['rank'] = Variable<int>(rank.value);
    }
    if (rankDelta.present) {
      map['rank_delta'] = Variable<int>(rankDelta.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artistOrChannel.present) {
      map['artist_or_channel'] = Variable<String>(artistOrChannel.value);
    }
    if (thumbnailUrl.present) {
      map['thumbnail_url'] = Variable<String>(thumbnailUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChartEntriesCompanion(')
          ..write('snapshotId: $snapshotId, ')
          ..write('rank: $rank, ')
          ..write('rankDelta: $rankDelta, ')
          ..write('entityId: $entityId, ')
          ..write('title: $title, ')
          ..write('artistOrChannel: $artistOrChannel, ')
          ..write('thumbnailUrl: $thumbnailUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MediaMetricsTable extends MediaMetrics
    with TableInfo<$MediaMetricsTable, MediaMetric> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaMetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _viewCountMeta = const VerificationMeta(
    'viewCount',
  );
  @override
  late final GeneratedColumn<int> viewCount = GeneratedColumn<int>(
    'view_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _likeCountMeta = const VerificationMeta(
    'likeCount',
  );
  @override
  late final GeneratedColumn<int> likeCount = GeneratedColumn<int>(
    'like_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentCountMeta = const VerificationMeta(
    'commentCount',
  );
  @override
  late final GeneratedColumn<int> commentCount = GeneratedColumn<int>(
    'comment_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _monthlyAudienceMeta = const VerificationMeta(
    'monthlyAudience',
  );
  @override
  late final GeneratedColumn<int> monthlyAudience = GeneratedColumn<int>(
    'monthly_audience',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metricsUpdatedAtMeta = const VerificationMeta(
    'metricsUpdatedAt',
  );
  @override
  late final GeneratedColumn<int> metricsUpdatedAt = GeneratedColumn<int>(
    'metrics_updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    entityId,
    viewCount,
    likeCount,
    commentCount,
    monthlyAudience,
    metricsUpdatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaMetric> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('view_count')) {
      context.handle(
        _viewCountMeta,
        viewCount.isAcceptableOrUnknown(data['view_count']!, _viewCountMeta),
      );
    }
    if (data.containsKey('like_count')) {
      context.handle(
        _likeCountMeta,
        likeCount.isAcceptableOrUnknown(data['like_count']!, _likeCountMeta),
      );
    }
    if (data.containsKey('comment_count')) {
      context.handle(
        _commentCountMeta,
        commentCount.isAcceptableOrUnknown(
          data['comment_count']!,
          _commentCountMeta,
        ),
      );
    }
    if (data.containsKey('monthly_audience')) {
      context.handle(
        _monthlyAudienceMeta,
        monthlyAudience.isAcceptableOrUnknown(
          data['monthly_audience']!,
          _monthlyAudienceMeta,
        ),
      );
    }
    if (data.containsKey('metrics_updated_at')) {
      context.handle(
        _metricsUpdatedAtMeta,
        metricsUpdatedAt.isAcceptableOrUnknown(
          data['metrics_updated_at']!,
          _metricsUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metricsUpdatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityId};
  @override
  MediaMetric map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaMetric(
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      viewCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}view_count'],
      ),
      likeCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}like_count'],
      ),
      commentCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}comment_count'],
      ),
      monthlyAudience: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}monthly_audience'],
      ),
      metricsUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}metrics_updated_at'],
      )!,
    );
  }

  @override
  $MediaMetricsTable createAlias(String alias) {
    return $MediaMetricsTable(attachedDatabase, alias);
  }
}

class MediaMetric extends DataClass implements Insertable<MediaMetric> {
  final String entityId;
  final int? viewCount;
  final int? likeCount;
  final int? commentCount;
  final int? monthlyAudience;
  final int metricsUpdatedAt;
  const MediaMetric({
    required this.entityId,
    this.viewCount,
    this.likeCount,
    this.commentCount,
    this.monthlyAudience,
    required this.metricsUpdatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_id'] = Variable<String>(entityId);
    if (!nullToAbsent || viewCount != null) {
      map['view_count'] = Variable<int>(viewCount);
    }
    if (!nullToAbsent || likeCount != null) {
      map['like_count'] = Variable<int>(likeCount);
    }
    if (!nullToAbsent || commentCount != null) {
      map['comment_count'] = Variable<int>(commentCount);
    }
    if (!nullToAbsent || monthlyAudience != null) {
      map['monthly_audience'] = Variable<int>(monthlyAudience);
    }
    map['metrics_updated_at'] = Variable<int>(metricsUpdatedAt);
    return map;
  }

  MediaMetricsCompanion toCompanion(bool nullToAbsent) {
    return MediaMetricsCompanion(
      entityId: Value(entityId),
      viewCount: viewCount == null && nullToAbsent
          ? const Value.absent()
          : Value(viewCount),
      likeCount: likeCount == null && nullToAbsent
          ? const Value.absent()
          : Value(likeCount),
      commentCount: commentCount == null && nullToAbsent
          ? const Value.absent()
          : Value(commentCount),
      monthlyAudience: monthlyAudience == null && nullToAbsent
          ? const Value.absent()
          : Value(monthlyAudience),
      metricsUpdatedAt: Value(metricsUpdatedAt),
    );
  }

  factory MediaMetric.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaMetric(
      entityId: serializer.fromJson<String>(json['entityId']),
      viewCount: serializer.fromJson<int?>(json['viewCount']),
      likeCount: serializer.fromJson<int?>(json['likeCount']),
      commentCount: serializer.fromJson<int?>(json['commentCount']),
      monthlyAudience: serializer.fromJson<int?>(json['monthlyAudience']),
      metricsUpdatedAt: serializer.fromJson<int>(json['metricsUpdatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityId': serializer.toJson<String>(entityId),
      'viewCount': serializer.toJson<int?>(viewCount),
      'likeCount': serializer.toJson<int?>(likeCount),
      'commentCount': serializer.toJson<int?>(commentCount),
      'monthlyAudience': serializer.toJson<int?>(monthlyAudience),
      'metricsUpdatedAt': serializer.toJson<int>(metricsUpdatedAt),
    };
  }

  MediaMetric copyWith({
    String? entityId,
    Value<int?> viewCount = const Value.absent(),
    Value<int?> likeCount = const Value.absent(),
    Value<int?> commentCount = const Value.absent(),
    Value<int?> monthlyAudience = const Value.absent(),
    int? metricsUpdatedAt,
  }) => MediaMetric(
    entityId: entityId ?? this.entityId,
    viewCount: viewCount.present ? viewCount.value : this.viewCount,
    likeCount: likeCount.present ? likeCount.value : this.likeCount,
    commentCount: commentCount.present ? commentCount.value : this.commentCount,
    monthlyAudience: monthlyAudience.present
        ? monthlyAudience.value
        : this.monthlyAudience,
    metricsUpdatedAt: metricsUpdatedAt ?? this.metricsUpdatedAt,
  );
  MediaMetric copyWithCompanion(MediaMetricsCompanion data) {
    return MediaMetric(
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      viewCount: data.viewCount.present ? data.viewCount.value : this.viewCount,
      likeCount: data.likeCount.present ? data.likeCount.value : this.likeCount,
      commentCount: data.commentCount.present
          ? data.commentCount.value
          : this.commentCount,
      monthlyAudience: data.monthlyAudience.present
          ? data.monthlyAudience.value
          : this.monthlyAudience,
      metricsUpdatedAt: data.metricsUpdatedAt.present
          ? data.metricsUpdatedAt.value
          : this.metricsUpdatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaMetric(')
          ..write('entityId: $entityId, ')
          ..write('viewCount: $viewCount, ')
          ..write('likeCount: $likeCount, ')
          ..write('commentCount: $commentCount, ')
          ..write('monthlyAudience: $monthlyAudience, ')
          ..write('metricsUpdatedAt: $metricsUpdatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    entityId,
    viewCount,
    likeCount,
    commentCount,
    monthlyAudience,
    metricsUpdatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaMetric &&
          other.entityId == this.entityId &&
          other.viewCount == this.viewCount &&
          other.likeCount == this.likeCount &&
          other.commentCount == this.commentCount &&
          other.monthlyAudience == this.monthlyAudience &&
          other.metricsUpdatedAt == this.metricsUpdatedAt);
}

class MediaMetricsCompanion extends UpdateCompanion<MediaMetric> {
  final Value<String> entityId;
  final Value<int?> viewCount;
  final Value<int?> likeCount;
  final Value<int?> commentCount;
  final Value<int?> monthlyAudience;
  final Value<int> metricsUpdatedAt;
  final Value<int> rowid;
  const MediaMetricsCompanion({
    this.entityId = const Value.absent(),
    this.viewCount = const Value.absent(),
    this.likeCount = const Value.absent(),
    this.commentCount = const Value.absent(),
    this.monthlyAudience = const Value.absent(),
    this.metricsUpdatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaMetricsCompanion.insert({
    required String entityId,
    this.viewCount = const Value.absent(),
    this.likeCount = const Value.absent(),
    this.commentCount = const Value.absent(),
    this.monthlyAudience = const Value.absent(),
    required int metricsUpdatedAt,
    this.rowid = const Value.absent(),
  }) : entityId = Value(entityId),
       metricsUpdatedAt = Value(metricsUpdatedAt);
  static Insertable<MediaMetric> custom({
    Expression<String>? entityId,
    Expression<int>? viewCount,
    Expression<int>? likeCount,
    Expression<int>? commentCount,
    Expression<int>? monthlyAudience,
    Expression<int>? metricsUpdatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityId != null) 'entity_id': entityId,
      if (viewCount != null) 'view_count': viewCount,
      if (likeCount != null) 'like_count': likeCount,
      if (commentCount != null) 'comment_count': commentCount,
      if (monthlyAudience != null) 'monthly_audience': monthlyAudience,
      if (metricsUpdatedAt != null) 'metrics_updated_at': metricsUpdatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaMetricsCompanion copyWith({
    Value<String>? entityId,
    Value<int?>? viewCount,
    Value<int?>? likeCount,
    Value<int?>? commentCount,
    Value<int?>? monthlyAudience,
    Value<int>? metricsUpdatedAt,
    Value<int>? rowid,
  }) {
    return MediaMetricsCompanion(
      entityId: entityId ?? this.entityId,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      monthlyAudience: monthlyAudience ?? this.monthlyAudience,
      metricsUpdatedAt: metricsUpdatedAt ?? this.metricsUpdatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (viewCount.present) {
      map['view_count'] = Variable<int>(viewCount.value);
    }
    if (likeCount.present) {
      map['like_count'] = Variable<int>(likeCount.value);
    }
    if (commentCount.present) {
      map['comment_count'] = Variable<int>(commentCount.value);
    }
    if (monthlyAudience.present) {
      map['monthly_audience'] = Variable<int>(monthlyAudience.value);
    }
    if (metricsUpdatedAt.present) {
      map['metrics_updated_at'] = Variable<int>(metricsUpdatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaMetricsCompanion(')
          ..write('entityId: $entityId, ')
          ..write('viewCount: $viewCount, ')
          ..write('likeCount: $likeCount, ')
          ..write('commentCount: $commentCount, ')
          ..write('monthlyAudience: $monthlyAudience, ')
          ..write('metricsUpdatedAt: $metricsUpdatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncStateTable extends SyncState
    with TableInfo<$SyncStateTable, SyncStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _syncKeyMeta = const VerificationMeta(
    'syncKey',
  );
  @override
  late final GeneratedColumn<String> syncKey = GeneratedColumn<String>(
    'sync_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastCursorMeta = const VerificationMeta(
    'lastCursor',
  );
  @override
  late final GeneratedColumn<int> lastCursor = GeneratedColumn<int>(
    'last_cursor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<int> lastSyncedAt = GeneratedColumn<int>(
    'last_synced_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ttlSecondsMeta = const VerificationMeta(
    'ttlSeconds',
  );
  @override
  late final GeneratedColumn<int> ttlSeconds = GeneratedColumn<int>(
    'ttl_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    syncKey,
    lastCursor,
    lastSyncedAt,
    ttlSeconds,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('sync_key')) {
      context.handle(
        _syncKeyMeta,
        syncKey.isAcceptableOrUnknown(data['sync_key']!, _syncKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_syncKeyMeta);
    }
    if (data.containsKey('last_cursor')) {
      context.handle(
        _lastCursorMeta,
        lastCursor.isAcceptableOrUnknown(data['last_cursor']!, _lastCursorMeta),
      );
    } else if (isInserting) {
      context.missing(_lastCursorMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastSyncedAtMeta);
    }
    if (data.containsKey('ttl_seconds')) {
      context.handle(
        _ttlSecondsMeta,
        ttlSeconds.isAcceptableOrUnknown(data['ttl_seconds']!, _ttlSecondsMeta),
      );
    } else if (isInserting) {
      context.missing(_ttlSecondsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {syncKey};
  @override
  SyncStateData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncStateData(
      syncKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_key'],
      )!,
      lastCursor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_cursor'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_synced_at'],
      )!,
      ttlSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ttl_seconds'],
      )!,
    );
  }

  @override
  $SyncStateTable createAlias(String alias) {
    return $SyncStateTable(attachedDatabase, alias);
  }
}

class SyncStateData extends DataClass implements Insertable<SyncStateData> {
  final String syncKey;
  final int lastCursor;
  final int lastSyncedAt;
  final int ttlSeconds;
  const SyncStateData({
    required this.syncKey,
    required this.lastCursor,
    required this.lastSyncedAt,
    required this.ttlSeconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['sync_key'] = Variable<String>(syncKey);
    map['last_cursor'] = Variable<int>(lastCursor);
    map['last_synced_at'] = Variable<int>(lastSyncedAt);
    map['ttl_seconds'] = Variable<int>(ttlSeconds);
    return map;
  }

  SyncStateCompanion toCompanion(bool nullToAbsent) {
    return SyncStateCompanion(
      syncKey: Value(syncKey),
      lastCursor: Value(lastCursor),
      lastSyncedAt: Value(lastSyncedAt),
      ttlSeconds: Value(ttlSeconds),
    );
  }

  factory SyncStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncStateData(
      syncKey: serializer.fromJson<String>(json['syncKey']),
      lastCursor: serializer.fromJson<int>(json['lastCursor']),
      lastSyncedAt: serializer.fromJson<int>(json['lastSyncedAt']),
      ttlSeconds: serializer.fromJson<int>(json['ttlSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'syncKey': serializer.toJson<String>(syncKey),
      'lastCursor': serializer.toJson<int>(lastCursor),
      'lastSyncedAt': serializer.toJson<int>(lastSyncedAt),
      'ttlSeconds': serializer.toJson<int>(ttlSeconds),
    };
  }

  SyncStateData copyWith({
    String? syncKey,
    int? lastCursor,
    int? lastSyncedAt,
    int? ttlSeconds,
  }) => SyncStateData(
    syncKey: syncKey ?? this.syncKey,
    lastCursor: lastCursor ?? this.lastCursor,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    ttlSeconds: ttlSeconds ?? this.ttlSeconds,
  );
  SyncStateData copyWithCompanion(SyncStateCompanion data) {
    return SyncStateData(
      syncKey: data.syncKey.present ? data.syncKey.value : this.syncKey,
      lastCursor: data.lastCursor.present
          ? data.lastCursor.value
          : this.lastCursor,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
      ttlSeconds: data.ttlSeconds.present
          ? data.ttlSeconds.value
          : this.ttlSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateData(')
          ..write('syncKey: $syncKey, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('ttlSeconds: $ttlSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(syncKey, lastCursor, lastSyncedAt, ttlSeconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncStateData &&
          other.syncKey == this.syncKey &&
          other.lastCursor == this.lastCursor &&
          other.lastSyncedAt == this.lastSyncedAt &&
          other.ttlSeconds == this.ttlSeconds);
}

class SyncStateCompanion extends UpdateCompanion<SyncStateData> {
  final Value<String> syncKey;
  final Value<int> lastCursor;
  final Value<int> lastSyncedAt;
  final Value<int> ttlSeconds;
  final Value<int> rowid;
  const SyncStateCompanion({
    this.syncKey = const Value.absent(),
    this.lastCursor = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.ttlSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncStateCompanion.insert({
    required String syncKey,
    required int lastCursor,
    required int lastSyncedAt,
    required int ttlSeconds,
    this.rowid = const Value.absent(),
  }) : syncKey = Value(syncKey),
       lastCursor = Value(lastCursor),
       lastSyncedAt = Value(lastSyncedAt),
       ttlSeconds = Value(ttlSeconds);
  static Insertable<SyncStateData> custom({
    Expression<String>? syncKey,
    Expression<int>? lastCursor,
    Expression<int>? lastSyncedAt,
    Expression<int>? ttlSeconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (syncKey != null) 'sync_key': syncKey,
      if (lastCursor != null) 'last_cursor': lastCursor,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (ttlSeconds != null) 'ttl_seconds': ttlSeconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncStateCompanion copyWith({
    Value<String>? syncKey,
    Value<int>? lastCursor,
    Value<int>? lastSyncedAt,
    Value<int>? ttlSeconds,
    Value<int>? rowid,
  }) {
    return SyncStateCompanion(
      syncKey: syncKey ?? this.syncKey,
      lastCursor: lastCursor ?? this.lastCursor,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      ttlSeconds: ttlSeconds ?? this.ttlSeconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (syncKey.present) {
      map['sync_key'] = Variable<String>(syncKey.value);
    }
    if (lastCursor.present) {
      map['last_cursor'] = Variable<int>(lastCursor.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<int>(lastSyncedAt.value);
    }
    if (ttlSeconds.present) {
      map['ttl_seconds'] = Variable<int>(ttlSeconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateCompanion(')
          ..write('syncKey: $syncKey, ')
          ..write('lastCursor: $lastCursor, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('ttlSeconds: $ttlSeconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FieldAssertionTable extends FieldAssertion
    with TableInfo<$FieldAssertionTable, FieldAssertionData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FieldAssertionTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assertionIdMeta = const VerificationMeta(
    'assertionId',
  );
  @override
  late final GeneratedColumn<String> assertionId = GeneratedColumn<String>(
    'assertion_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (origin IN (\'user\',\'source_canonical\',\'analysis\',\'id3\',\'youtube\',\'heuristic\'))',
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (confidence >= 0 AND confidence <= 1)',
  );
  static const VerificationMeta _observedAtMeta = const VerificationMeta(
    'observedAt',
  );
  @override
  late final GeneratedColumn<int> observedAt = GeneratedColumn<int>(
    'observed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _baseVersionMeta = const VerificationMeta(
    'baseVersion',
  );
  @override
  late final GeneratedColumn<int> baseVersion = GeneratedColumn<int>(
    'base_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supersededMeta = const VerificationMeta(
    'superseded',
  );
  @override
  late final GeneratedColumn<int> superseded = GeneratedColumn<int>(
    'superseded',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    assertionId,
    trackId,
    field,
    valueJson,
    origin,
    confidence,
    observedAt,
    deviceId,
    baseVersion,
    superseded,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'field_assertion';
  @override
  VerificationContext validateIntegrity(
    Insertable<FieldAssertionData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('assertion_id')) {
      context.handle(
        _assertionIdMeta,
        assertionId.isAcceptableOrUnknown(
          data['assertion_id']!,
          _assertionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assertionIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    } else if (isInserting) {
      context.missing(_confidenceMeta);
    }
    if (data.containsKey('observed_at')) {
      context.handle(
        _observedAtMeta,
        observedAt.isAcceptableOrUnknown(data['observed_at']!, _observedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_observedAtMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('base_version')) {
      context.handle(
        _baseVersionMeta,
        baseVersion.isAcceptableOrUnknown(
          data['base_version']!,
          _baseVersionMeta,
        ),
      );
    }
    if (data.containsKey('superseded')) {
      context.handle(
        _supersededMeta,
        superseded.isAcceptableOrUnknown(data['superseded']!, _supersededMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assertionId};
  @override
  FieldAssertionData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FieldAssertionData(
      assertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assertion_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      ),
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      observedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}observed_at'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      ),
      baseVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_version'],
      ),
      superseded: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}superseded'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $FieldAssertionTable createAlias(String alias) {
    return $FieldAssertionTable(attachedDatabase, alias);
  }
}

class FieldAssertionData extends DataClass
    implements Insertable<FieldAssertionData> {
  final String assertionId;
  final String trackId;
  final String field;

  /// `null` o el literal `null` significa «limpiar el campo».
  final String? valueJson;
  final String origin;
  final double confidence;
  final int observedAt;
  final String? deviceId;
  final int? baseVersion;
  final int superseded;
  final int createdAt;
  const FieldAssertionData({
    required this.assertionId,
    required this.trackId,
    required this.field,
    this.valueJson,
    required this.origin,
    required this.confidence,
    required this.observedAt,
    this.deviceId,
    this.baseVersion,
    required this.superseded,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['assertion_id'] = Variable<String>(assertionId);
    map['track_id'] = Variable<String>(trackId);
    map['field'] = Variable<String>(field);
    if (!nullToAbsent || valueJson != null) {
      map['value_json'] = Variable<String>(valueJson);
    }
    map['origin'] = Variable<String>(origin);
    map['confidence'] = Variable<double>(confidence);
    map['observed_at'] = Variable<int>(observedAt);
    if (!nullToAbsent || deviceId != null) {
      map['device_id'] = Variable<String>(deviceId);
    }
    if (!nullToAbsent || baseVersion != null) {
      map['base_version'] = Variable<int>(baseVersion);
    }
    map['superseded'] = Variable<int>(superseded);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  FieldAssertionCompanion toCompanion(bool nullToAbsent) {
    return FieldAssertionCompanion(
      assertionId: Value(assertionId),
      trackId: Value(trackId),
      field: Value(field),
      valueJson: valueJson == null && nullToAbsent
          ? const Value.absent()
          : Value(valueJson),
      origin: Value(origin),
      confidence: Value(confidence),
      observedAt: Value(observedAt),
      deviceId: deviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceId),
      baseVersion: baseVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(baseVersion),
      superseded: Value(superseded),
      createdAt: Value(createdAt),
    );
  }

  factory FieldAssertionData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FieldAssertionData(
      assertionId: serializer.fromJson<String>(json['assertionId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      field: serializer.fromJson<String>(json['field']),
      valueJson: serializer.fromJson<String?>(json['valueJson']),
      origin: serializer.fromJson<String>(json['origin']),
      confidence: serializer.fromJson<double>(json['confidence']),
      observedAt: serializer.fromJson<int>(json['observedAt']),
      deviceId: serializer.fromJson<String?>(json['deviceId']),
      baseVersion: serializer.fromJson<int?>(json['baseVersion']),
      superseded: serializer.fromJson<int>(json['superseded']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assertionId': serializer.toJson<String>(assertionId),
      'trackId': serializer.toJson<String>(trackId),
      'field': serializer.toJson<String>(field),
      'valueJson': serializer.toJson<String?>(valueJson),
      'origin': serializer.toJson<String>(origin),
      'confidence': serializer.toJson<double>(confidence),
      'observedAt': serializer.toJson<int>(observedAt),
      'deviceId': serializer.toJson<String?>(deviceId),
      'baseVersion': serializer.toJson<int?>(baseVersion),
      'superseded': serializer.toJson<int>(superseded),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  FieldAssertionData copyWith({
    String? assertionId,
    String? trackId,
    String? field,
    Value<String?> valueJson = const Value.absent(),
    String? origin,
    double? confidence,
    int? observedAt,
    Value<String?> deviceId = const Value.absent(),
    Value<int?> baseVersion = const Value.absent(),
    int? superseded,
    int? createdAt,
  }) => FieldAssertionData(
    assertionId: assertionId ?? this.assertionId,
    trackId: trackId ?? this.trackId,
    field: field ?? this.field,
    valueJson: valueJson.present ? valueJson.value : this.valueJson,
    origin: origin ?? this.origin,
    confidence: confidence ?? this.confidence,
    observedAt: observedAt ?? this.observedAt,
    deviceId: deviceId.present ? deviceId.value : this.deviceId,
    baseVersion: baseVersion.present ? baseVersion.value : this.baseVersion,
    superseded: superseded ?? this.superseded,
    createdAt: createdAt ?? this.createdAt,
  );
  FieldAssertionData copyWithCompanion(FieldAssertionCompanion data) {
    return FieldAssertionData(
      assertionId: data.assertionId.present
          ? data.assertionId.value
          : this.assertionId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      field: data.field.present ? data.field.value : this.field,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      origin: data.origin.present ? data.origin.value : this.origin,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      observedAt: data.observedAt.present
          ? data.observedAt.value
          : this.observedAt,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      baseVersion: data.baseVersion.present
          ? data.baseVersion.value
          : this.baseVersion,
      superseded: data.superseded.present
          ? data.superseded.value
          : this.superseded,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FieldAssertionData(')
          ..write('assertionId: $assertionId, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('valueJson: $valueJson, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('observedAt: $observedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('superseded: $superseded, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    assertionId,
    trackId,
    field,
    valueJson,
    origin,
    confidence,
    observedAt,
    deviceId,
    baseVersion,
    superseded,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FieldAssertionData &&
          other.assertionId == this.assertionId &&
          other.trackId == this.trackId &&
          other.field == this.field &&
          other.valueJson == this.valueJson &&
          other.origin == this.origin &&
          other.confidence == this.confidence &&
          other.observedAt == this.observedAt &&
          other.deviceId == this.deviceId &&
          other.baseVersion == this.baseVersion &&
          other.superseded == this.superseded &&
          other.createdAt == this.createdAt);
}

class FieldAssertionCompanion extends UpdateCompanion<FieldAssertionData> {
  final Value<String> assertionId;
  final Value<String> trackId;
  final Value<String> field;
  final Value<String?> valueJson;
  final Value<String> origin;
  final Value<double> confidence;
  final Value<int> observedAt;
  final Value<String?> deviceId;
  final Value<int?> baseVersion;
  final Value<int> superseded;
  final Value<int> createdAt;
  final Value<int> rowid;
  const FieldAssertionCompanion({
    this.assertionId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.field = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.observedAt = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.superseded = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FieldAssertionCompanion.insert({
    required String assertionId,
    required String trackId,
    required String field,
    this.valueJson = const Value.absent(),
    required String origin,
    required double confidence,
    required int observedAt,
    this.deviceId = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.superseded = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : assertionId = Value(assertionId),
       trackId = Value(trackId),
       field = Value(field),
       origin = Value(origin),
       confidence = Value(confidence),
       observedAt = Value(observedAt),
       createdAt = Value(createdAt);
  static Insertable<FieldAssertionData> custom({
    Expression<String>? assertionId,
    Expression<String>? trackId,
    Expression<String>? field,
    Expression<String>? valueJson,
    Expression<String>? origin,
    Expression<double>? confidence,
    Expression<int>? observedAt,
    Expression<String>? deviceId,
    Expression<int>? baseVersion,
    Expression<int>? superseded,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assertionId != null) 'assertion_id': assertionId,
      if (trackId != null) 'track_id': trackId,
      if (field != null) 'field': field,
      if (valueJson != null) 'value_json': valueJson,
      if (origin != null) 'origin': origin,
      if (confidence != null) 'confidence': confidence,
      if (observedAt != null) 'observed_at': observedAt,
      if (deviceId != null) 'device_id': deviceId,
      if (baseVersion != null) 'base_version': baseVersion,
      if (superseded != null) 'superseded': superseded,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FieldAssertionCompanion copyWith({
    Value<String>? assertionId,
    Value<String>? trackId,
    Value<String>? field,
    Value<String?>? valueJson,
    Value<String>? origin,
    Value<double>? confidence,
    Value<int>? observedAt,
    Value<String?>? deviceId,
    Value<int?>? baseVersion,
    Value<int>? superseded,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return FieldAssertionCompanion(
      assertionId: assertionId ?? this.assertionId,
      trackId: trackId ?? this.trackId,
      field: field ?? this.field,
      valueJson: valueJson ?? this.valueJson,
      origin: origin ?? this.origin,
      confidence: confidence ?? this.confidence,
      observedAt: observedAt ?? this.observedAt,
      deviceId: deviceId ?? this.deviceId,
      baseVersion: baseVersion ?? this.baseVersion,
      superseded: superseded ?? this.superseded,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assertionId.present) {
      map['assertion_id'] = Variable<String>(assertionId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (observedAt.present) {
      map['observed_at'] = Variable<int>(observedAt.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (baseVersion.present) {
      map['base_version'] = Variable<int>(baseVersion.value);
    }
    if (superseded.present) {
      map['superseded'] = Variable<int>(superseded.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FieldAssertionCompanion(')
          ..write('assertionId: $assertionId, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('valueJson: $valueJson, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('observedAt: $observedAt, ')
          ..write('deviceId: $deviceId, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('superseded: $superseded, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FieldEffectiveTable extends FieldEffective
    with TableInfo<$FieldEffectiveTable, FieldEffectiveData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FieldEffectiveTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assertionIdMeta = const VerificationMeta(
    'assertionId',
  );
  @override
  late final GeneratedColumn<String> assertionId = GeneratedColumn<String>(
    'assertion_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES field_assertion (assertion_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    field,
    valueJson,
    origin,
    confidence,
    assertionId,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'field_effective';
  @override
  VerificationContext validateIntegrity(
    Insertable<FieldEffectiveData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    } else if (isInserting) {
      context.missing(_confidenceMeta);
    }
    if (data.containsKey('assertion_id')) {
      context.handle(
        _assertionIdMeta,
        assertionId.isAcceptableOrUnknown(
          data['assertion_id']!,
          _assertionIdMeta,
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
  Set<GeneratedColumn> get $primaryKey => {trackId, field};
  @override
  FieldEffectiveData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FieldEffectiveData(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      ),
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      assertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assertion_id'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FieldEffectiveTable createAlias(String alias) {
    return $FieldEffectiveTable(attachedDatabase, alias);
  }
}

class FieldEffectiveData extends DataClass
    implements Insertable<FieldEffectiveData> {
  final String trackId;
  final String field;
  final String? valueJson;
  final String origin;
  final double confidence;
  final String? assertionId;
  final int updatedAt;
  const FieldEffectiveData({
    required this.trackId,
    required this.field,
    this.valueJson,
    required this.origin,
    required this.confidence,
    this.assertionId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['field'] = Variable<String>(field);
    if (!nullToAbsent || valueJson != null) {
      map['value_json'] = Variable<String>(valueJson);
    }
    map['origin'] = Variable<String>(origin);
    map['confidence'] = Variable<double>(confidence);
    if (!nullToAbsent || assertionId != null) {
      map['assertion_id'] = Variable<String>(assertionId);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  FieldEffectiveCompanion toCompanion(bool nullToAbsent) {
    return FieldEffectiveCompanion(
      trackId: Value(trackId),
      field: Value(field),
      valueJson: valueJson == null && nullToAbsent
          ? const Value.absent()
          : Value(valueJson),
      origin: Value(origin),
      confidence: Value(confidence),
      assertionId: assertionId == null && nullToAbsent
          ? const Value.absent()
          : Value(assertionId),
      updatedAt: Value(updatedAt),
    );
  }

  factory FieldEffectiveData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FieldEffectiveData(
      trackId: serializer.fromJson<String>(json['trackId']),
      field: serializer.fromJson<String>(json['field']),
      valueJson: serializer.fromJson<String?>(json['valueJson']),
      origin: serializer.fromJson<String>(json['origin']),
      confidence: serializer.fromJson<double>(json['confidence']),
      assertionId: serializer.fromJson<String?>(json['assertionId']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'field': serializer.toJson<String>(field),
      'valueJson': serializer.toJson<String?>(valueJson),
      'origin': serializer.toJson<String>(origin),
      'confidence': serializer.toJson<double>(confidence),
      'assertionId': serializer.toJson<String?>(assertionId),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  FieldEffectiveData copyWith({
    String? trackId,
    String? field,
    Value<String?> valueJson = const Value.absent(),
    String? origin,
    double? confidence,
    Value<String?> assertionId = const Value.absent(),
    int? updatedAt,
  }) => FieldEffectiveData(
    trackId: trackId ?? this.trackId,
    field: field ?? this.field,
    valueJson: valueJson.present ? valueJson.value : this.valueJson,
    origin: origin ?? this.origin,
    confidence: confidence ?? this.confidence,
    assertionId: assertionId.present ? assertionId.value : this.assertionId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FieldEffectiveData copyWithCompanion(FieldEffectiveCompanion data) {
    return FieldEffectiveData(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      field: data.field.present ? data.field.value : this.field,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      origin: data.origin.present ? data.origin.value : this.origin,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      assertionId: data.assertionId.present
          ? data.assertionId.value
          : this.assertionId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FieldEffectiveData(')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('valueJson: $valueJson, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    field,
    valueJson,
    origin,
    confidence,
    assertionId,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FieldEffectiveData &&
          other.trackId == this.trackId &&
          other.field == this.field &&
          other.valueJson == this.valueJson &&
          other.origin == this.origin &&
          other.confidence == this.confidence &&
          other.assertionId == this.assertionId &&
          other.updatedAt == this.updatedAt);
}

class FieldEffectiveCompanion extends UpdateCompanion<FieldEffectiveData> {
  final Value<String> trackId;
  final Value<String> field;
  final Value<String?> valueJson;
  final Value<String> origin;
  final Value<double> confidence;
  final Value<String?> assertionId;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const FieldEffectiveCompanion({
    this.trackId = const Value.absent(),
    this.field = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.assertionId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FieldEffectiveCompanion.insert({
    required String trackId,
    required String field,
    this.valueJson = const Value.absent(),
    required String origin,
    required double confidence,
    this.assertionId = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       field = Value(field),
       origin = Value(origin),
       confidence = Value(confidence),
       updatedAt = Value(updatedAt);
  static Insertable<FieldEffectiveData> custom({
    Expression<String>? trackId,
    Expression<String>? field,
    Expression<String>? valueJson,
    Expression<String>? origin,
    Expression<double>? confidence,
    Expression<String>? assertionId,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (field != null) 'field': field,
      if (valueJson != null) 'value_json': valueJson,
      if (origin != null) 'origin': origin,
      if (confidence != null) 'confidence': confidence,
      if (assertionId != null) 'assertion_id': assertionId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FieldEffectiveCompanion copyWith({
    Value<String>? trackId,
    Value<String>? field,
    Value<String?>? valueJson,
    Value<String>? origin,
    Value<double>? confidence,
    Value<String?>? assertionId,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return FieldEffectiveCompanion(
      trackId: trackId ?? this.trackId,
      field: field ?? this.field,
      valueJson: valueJson ?? this.valueJson,
      origin: origin ?? this.origin,
      confidence: confidence ?? this.confidence,
      assertionId: assertionId ?? this.assertionId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (assertionId.present) {
      map['assertion_id'] = Variable<String>(assertionId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FieldEffectiveCompanion(')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('valueJson: $valueJson, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ConflictEventTable extends ConflictEvent
    with TableInfo<$ConflictEventTable, ConflictEventData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConflictEventTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _conflictIdMeta = const VerificationMeta(
    'conflictId',
  );
  @override
  late final GeneratedColumn<String> conflictId = GeneratedColumn<String>(
    'conflict_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _winnerAssertionIdMeta = const VerificationMeta(
    'winnerAssertionId',
  );
  @override
  late final GeneratedColumn<String> winnerAssertionId =
      GeneratedColumn<String>(
        'winner_assertion_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _loserAssertionIdsMeta = const VerificationMeta(
    'loserAssertionIds',
  );
  @override
  late final GeneratedColumn<String> loserAssertionIds =
      GeneratedColumn<String>(
        'loser_assertion_ids',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _loserValuesMeta = const VerificationMeta(
    'loserValues',
  );
  @override
  late final GeneratedColumn<String> loserValues = GeneratedColumn<String>(
    'loser_values',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detectedAtMeta = const VerificationMeta(
    'detectedAt',
  );
  @override
  late final GeneratedColumn<int> detectedAt = GeneratedColumn<int>(
    'detected_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolvedMeta = const VerificationMeta(
    'resolved',
  );
  @override
  late final GeneratedColumn<int> resolved = GeneratedColumn<int>(
    'resolved',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _resolutionMeta = const VerificationMeta(
    'resolution',
  );
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
    'resolution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolvedByMeta = const VerificationMeta(
    'resolvedBy',
  );
  @override
  late final GeneratedColumn<String> resolvedBy = GeneratedColumn<String>(
    'resolved_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolvedAtMeta = const VerificationMeta(
    'resolvedAt',
  );
  @override
  late final GeneratedColumn<int> resolvedAt = GeneratedColumn<int>(
    'resolved_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    conflictId,
    trackId,
    field,
    winnerAssertionId,
    loserAssertionIds,
    loserValues,
    reason,
    detectedAt,
    resolved,
    resolution,
    resolvedBy,
    resolvedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'conflict_event';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConflictEventData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('conflict_id')) {
      context.handle(
        _conflictIdMeta,
        conflictId.isAcceptableOrUnknown(data['conflict_id']!, _conflictIdMeta),
      );
    } else if (isInserting) {
      context.missing(_conflictIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    }
    if (data.containsKey('winner_assertion_id')) {
      context.handle(
        _winnerAssertionIdMeta,
        winnerAssertionId.isAcceptableOrUnknown(
          data['winner_assertion_id']!,
          _winnerAssertionIdMeta,
        ),
      );
    }
    if (data.containsKey('loser_assertion_ids')) {
      context.handle(
        _loserAssertionIdsMeta,
        loserAssertionIds.isAcceptableOrUnknown(
          data['loser_assertion_ids']!,
          _loserAssertionIdsMeta,
        ),
      );
    }
    if (data.containsKey('loser_values')) {
      context.handle(
        _loserValuesMeta,
        loserValues.isAcceptableOrUnknown(
          data['loser_values']!,
          _loserValuesMeta,
        ),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('detected_at')) {
      context.handle(
        _detectedAtMeta,
        detectedAt.isAcceptableOrUnknown(data['detected_at']!, _detectedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_detectedAtMeta);
    }
    if (data.containsKey('resolved')) {
      context.handle(
        _resolvedMeta,
        resolved.isAcceptableOrUnknown(data['resolved']!, _resolvedMeta),
      );
    }
    if (data.containsKey('resolution')) {
      context.handle(
        _resolutionMeta,
        resolution.isAcceptableOrUnknown(data['resolution']!, _resolutionMeta),
      );
    }
    if (data.containsKey('resolved_by')) {
      context.handle(
        _resolvedByMeta,
        resolvedBy.isAcceptableOrUnknown(data['resolved_by']!, _resolvedByMeta),
      );
    }
    if (data.containsKey('resolved_at')) {
      context.handle(
        _resolvedAtMeta,
        resolvedAt.isAcceptableOrUnknown(data['resolved_at']!, _resolvedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {conflictId};
  @override
  ConflictEventData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConflictEventData(
      conflictId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conflict_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      ),
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      ),
      winnerAssertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}winner_assertion_id'],
      ),
      loserAssertionIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}loser_assertion_ids'],
      ),
      loserValues: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}loser_values'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      detectedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}detected_at'],
      )!,
      resolved: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved'],
      )!,
      resolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolution'],
      ),
      resolvedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolved_by'],
      ),
      resolvedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved_at'],
      ),
    );
  }

  @override
  $ConflictEventTable createAlias(String alias) {
    return $ConflictEventTable(attachedDatabase, alias);
  }
}

class ConflictEventData extends DataClass
    implements Insertable<ConflictEventData> {
  final String conflictId;
  final String? trackId;
  final String? field;
  final String? winnerAssertionId;
  final String? loserAssertionIds;
  final String? loserValues;
  final String reason;
  final int detectedAt;
  final int resolved;
  final String? resolution;
  final String? resolvedBy;
  final int? resolvedAt;
  const ConflictEventData({
    required this.conflictId,
    this.trackId,
    this.field,
    this.winnerAssertionId,
    this.loserAssertionIds,
    this.loserValues,
    required this.reason,
    required this.detectedAt,
    required this.resolved,
    this.resolution,
    this.resolvedBy,
    this.resolvedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['conflict_id'] = Variable<String>(conflictId);
    if (!nullToAbsent || trackId != null) {
      map['track_id'] = Variable<String>(trackId);
    }
    if (!nullToAbsent || field != null) {
      map['field'] = Variable<String>(field);
    }
    if (!nullToAbsent || winnerAssertionId != null) {
      map['winner_assertion_id'] = Variable<String>(winnerAssertionId);
    }
    if (!nullToAbsent || loserAssertionIds != null) {
      map['loser_assertion_ids'] = Variable<String>(loserAssertionIds);
    }
    if (!nullToAbsent || loserValues != null) {
      map['loser_values'] = Variable<String>(loserValues);
    }
    map['reason'] = Variable<String>(reason);
    map['detected_at'] = Variable<int>(detectedAt);
    map['resolved'] = Variable<int>(resolved);
    if (!nullToAbsent || resolution != null) {
      map['resolution'] = Variable<String>(resolution);
    }
    if (!nullToAbsent || resolvedBy != null) {
      map['resolved_by'] = Variable<String>(resolvedBy);
    }
    if (!nullToAbsent || resolvedAt != null) {
      map['resolved_at'] = Variable<int>(resolvedAt);
    }
    return map;
  }

  ConflictEventCompanion toCompanion(bool nullToAbsent) {
    return ConflictEventCompanion(
      conflictId: Value(conflictId),
      trackId: trackId == null && nullToAbsent
          ? const Value.absent()
          : Value(trackId),
      field: field == null && nullToAbsent
          ? const Value.absent()
          : Value(field),
      winnerAssertionId: winnerAssertionId == null && nullToAbsent
          ? const Value.absent()
          : Value(winnerAssertionId),
      loserAssertionIds: loserAssertionIds == null && nullToAbsent
          ? const Value.absent()
          : Value(loserAssertionIds),
      loserValues: loserValues == null && nullToAbsent
          ? const Value.absent()
          : Value(loserValues),
      reason: Value(reason),
      detectedAt: Value(detectedAt),
      resolved: Value(resolved),
      resolution: resolution == null && nullToAbsent
          ? const Value.absent()
          : Value(resolution),
      resolvedBy: resolvedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedBy),
      resolvedAt: resolvedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAt),
    );
  }

  factory ConflictEventData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConflictEventData(
      conflictId: serializer.fromJson<String>(json['conflictId']),
      trackId: serializer.fromJson<String?>(json['trackId']),
      field: serializer.fromJson<String?>(json['field']),
      winnerAssertionId: serializer.fromJson<String?>(
        json['winnerAssertionId'],
      ),
      loserAssertionIds: serializer.fromJson<String?>(
        json['loserAssertionIds'],
      ),
      loserValues: serializer.fromJson<String?>(json['loserValues']),
      reason: serializer.fromJson<String>(json['reason']),
      detectedAt: serializer.fromJson<int>(json['detectedAt']),
      resolved: serializer.fromJson<int>(json['resolved']),
      resolution: serializer.fromJson<String?>(json['resolution']),
      resolvedBy: serializer.fromJson<String?>(json['resolvedBy']),
      resolvedAt: serializer.fromJson<int?>(json['resolvedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'conflictId': serializer.toJson<String>(conflictId),
      'trackId': serializer.toJson<String?>(trackId),
      'field': serializer.toJson<String?>(field),
      'winnerAssertionId': serializer.toJson<String?>(winnerAssertionId),
      'loserAssertionIds': serializer.toJson<String?>(loserAssertionIds),
      'loserValues': serializer.toJson<String?>(loserValues),
      'reason': serializer.toJson<String>(reason),
      'detectedAt': serializer.toJson<int>(detectedAt),
      'resolved': serializer.toJson<int>(resolved),
      'resolution': serializer.toJson<String?>(resolution),
      'resolvedBy': serializer.toJson<String?>(resolvedBy),
      'resolvedAt': serializer.toJson<int?>(resolvedAt),
    };
  }

  ConflictEventData copyWith({
    String? conflictId,
    Value<String?> trackId = const Value.absent(),
    Value<String?> field = const Value.absent(),
    Value<String?> winnerAssertionId = const Value.absent(),
    Value<String?> loserAssertionIds = const Value.absent(),
    Value<String?> loserValues = const Value.absent(),
    String? reason,
    int? detectedAt,
    int? resolved,
    Value<String?> resolution = const Value.absent(),
    Value<String?> resolvedBy = const Value.absent(),
    Value<int?> resolvedAt = const Value.absent(),
  }) => ConflictEventData(
    conflictId: conflictId ?? this.conflictId,
    trackId: trackId.present ? trackId.value : this.trackId,
    field: field.present ? field.value : this.field,
    winnerAssertionId: winnerAssertionId.present
        ? winnerAssertionId.value
        : this.winnerAssertionId,
    loserAssertionIds: loserAssertionIds.present
        ? loserAssertionIds.value
        : this.loserAssertionIds,
    loserValues: loserValues.present ? loserValues.value : this.loserValues,
    reason: reason ?? this.reason,
    detectedAt: detectedAt ?? this.detectedAt,
    resolved: resolved ?? this.resolved,
    resolution: resolution.present ? resolution.value : this.resolution,
    resolvedBy: resolvedBy.present ? resolvedBy.value : this.resolvedBy,
    resolvedAt: resolvedAt.present ? resolvedAt.value : this.resolvedAt,
  );
  ConflictEventData copyWithCompanion(ConflictEventCompanion data) {
    return ConflictEventData(
      conflictId: data.conflictId.present
          ? data.conflictId.value
          : this.conflictId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      field: data.field.present ? data.field.value : this.field,
      winnerAssertionId: data.winnerAssertionId.present
          ? data.winnerAssertionId.value
          : this.winnerAssertionId,
      loserAssertionIds: data.loserAssertionIds.present
          ? data.loserAssertionIds.value
          : this.loserAssertionIds,
      loserValues: data.loserValues.present
          ? data.loserValues.value
          : this.loserValues,
      reason: data.reason.present ? data.reason.value : this.reason,
      detectedAt: data.detectedAt.present
          ? data.detectedAt.value
          : this.detectedAt,
      resolved: data.resolved.present ? data.resolved.value : this.resolved,
      resolution: data.resolution.present
          ? data.resolution.value
          : this.resolution,
      resolvedBy: data.resolvedBy.present
          ? data.resolvedBy.value
          : this.resolvedBy,
      resolvedAt: data.resolvedAt.present
          ? data.resolvedAt.value
          : this.resolvedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConflictEventData(')
          ..write('conflictId: $conflictId, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('winnerAssertionId: $winnerAssertionId, ')
          ..write('loserAssertionIds: $loserAssertionIds, ')
          ..write('loserValues: $loserValues, ')
          ..write('reason: $reason, ')
          ..write('detectedAt: $detectedAt, ')
          ..write('resolved: $resolved, ')
          ..write('resolution: $resolution, ')
          ..write('resolvedBy: $resolvedBy, ')
          ..write('resolvedAt: $resolvedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    conflictId,
    trackId,
    field,
    winnerAssertionId,
    loserAssertionIds,
    loserValues,
    reason,
    detectedAt,
    resolved,
    resolution,
    resolvedBy,
    resolvedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConflictEventData &&
          other.conflictId == this.conflictId &&
          other.trackId == this.trackId &&
          other.field == this.field &&
          other.winnerAssertionId == this.winnerAssertionId &&
          other.loserAssertionIds == this.loserAssertionIds &&
          other.loserValues == this.loserValues &&
          other.reason == this.reason &&
          other.detectedAt == this.detectedAt &&
          other.resolved == this.resolved &&
          other.resolution == this.resolution &&
          other.resolvedBy == this.resolvedBy &&
          other.resolvedAt == this.resolvedAt);
}

class ConflictEventCompanion extends UpdateCompanion<ConflictEventData> {
  final Value<String> conflictId;
  final Value<String?> trackId;
  final Value<String?> field;
  final Value<String?> winnerAssertionId;
  final Value<String?> loserAssertionIds;
  final Value<String?> loserValues;
  final Value<String> reason;
  final Value<int> detectedAt;
  final Value<int> resolved;
  final Value<String?> resolution;
  final Value<String?> resolvedBy;
  final Value<int?> resolvedAt;
  final Value<int> rowid;
  const ConflictEventCompanion({
    this.conflictId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.field = const Value.absent(),
    this.winnerAssertionId = const Value.absent(),
    this.loserAssertionIds = const Value.absent(),
    this.loserValues = const Value.absent(),
    this.reason = const Value.absent(),
    this.detectedAt = const Value.absent(),
    this.resolved = const Value.absent(),
    this.resolution = const Value.absent(),
    this.resolvedBy = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConflictEventCompanion.insert({
    required String conflictId,
    this.trackId = const Value.absent(),
    this.field = const Value.absent(),
    this.winnerAssertionId = const Value.absent(),
    this.loserAssertionIds = const Value.absent(),
    this.loserValues = const Value.absent(),
    required String reason,
    required int detectedAt,
    this.resolved = const Value.absent(),
    this.resolution = const Value.absent(),
    this.resolvedBy = const Value.absent(),
    this.resolvedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : conflictId = Value(conflictId),
       reason = Value(reason),
       detectedAt = Value(detectedAt);
  static Insertable<ConflictEventData> custom({
    Expression<String>? conflictId,
    Expression<String>? trackId,
    Expression<String>? field,
    Expression<String>? winnerAssertionId,
    Expression<String>? loserAssertionIds,
    Expression<String>? loserValues,
    Expression<String>? reason,
    Expression<int>? detectedAt,
    Expression<int>? resolved,
    Expression<String>? resolution,
    Expression<String>? resolvedBy,
    Expression<int>? resolvedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (conflictId != null) 'conflict_id': conflictId,
      if (trackId != null) 'track_id': trackId,
      if (field != null) 'field': field,
      if (winnerAssertionId != null) 'winner_assertion_id': winnerAssertionId,
      if (loserAssertionIds != null) 'loser_assertion_ids': loserAssertionIds,
      if (loserValues != null) 'loser_values': loserValues,
      if (reason != null) 'reason': reason,
      if (detectedAt != null) 'detected_at': detectedAt,
      if (resolved != null) 'resolved': resolved,
      if (resolution != null) 'resolution': resolution,
      if (resolvedBy != null) 'resolved_by': resolvedBy,
      if (resolvedAt != null) 'resolved_at': resolvedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConflictEventCompanion copyWith({
    Value<String>? conflictId,
    Value<String?>? trackId,
    Value<String?>? field,
    Value<String?>? winnerAssertionId,
    Value<String?>? loserAssertionIds,
    Value<String?>? loserValues,
    Value<String>? reason,
    Value<int>? detectedAt,
    Value<int>? resolved,
    Value<String?>? resolution,
    Value<String?>? resolvedBy,
    Value<int?>? resolvedAt,
    Value<int>? rowid,
  }) {
    return ConflictEventCompanion(
      conflictId: conflictId ?? this.conflictId,
      trackId: trackId ?? this.trackId,
      field: field ?? this.field,
      winnerAssertionId: winnerAssertionId ?? this.winnerAssertionId,
      loserAssertionIds: loserAssertionIds ?? this.loserAssertionIds,
      loserValues: loserValues ?? this.loserValues,
      reason: reason ?? this.reason,
      detectedAt: detectedAt ?? this.detectedAt,
      resolved: resolved ?? this.resolved,
      resolution: resolution ?? this.resolution,
      resolvedBy: resolvedBy ?? this.resolvedBy,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (conflictId.present) {
      map['conflict_id'] = Variable<String>(conflictId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (winnerAssertionId.present) {
      map['winner_assertion_id'] = Variable<String>(winnerAssertionId.value);
    }
    if (loserAssertionIds.present) {
      map['loser_assertion_ids'] = Variable<String>(loserAssertionIds.value);
    }
    if (loserValues.present) {
      map['loser_values'] = Variable<String>(loserValues.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (detectedAt.present) {
      map['detected_at'] = Variable<int>(detectedAt.value);
    }
    if (resolved.present) {
      map['resolved'] = Variable<int>(resolved.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (resolvedBy.present) {
      map['resolved_by'] = Variable<String>(resolvedBy.value);
    }
    if (resolvedAt.present) {
      map['resolved_at'] = Variable<int>(resolvedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConflictEventCompanion(')
          ..write('conflictId: $conflictId, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('winnerAssertionId: $winnerAssertionId, ')
          ..write('loserAssertionIds: $loserAssertionIds, ')
          ..write('loserValues: $loserValues, ')
          ..write('reason: $reason, ')
          ..write('detectedAt: $detectedAt, ')
          ..write('resolved: $resolved, ')
          ..write('resolution: $resolution, ')
          ..write('resolvedBy: $resolvedBy, ')
          ..write('resolvedAt: $resolvedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DeviceSyncStateTable extends DeviceSyncState
    with TableInfo<$DeviceSyncStateTable, DeviceSyncStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeviceSyncStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT \'shadow\' CHECK (mode IN (\'shadow\',\'cutover\'))',
    defaultValue: const CustomExpression('\'shadow\''),
  );
  static const VerificationMeta _stateJsonPathMeta = const VerificationMeta(
    'stateJsonPath',
  );
  @override
  late final GeneratedColumn<String> stateJsonPath = GeneratedColumn<String>(
    'state_json_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateJsonSha256Meta = const VerificationMeta(
    'stateJsonSha256',
  );
  @override
  late final GeneratedColumn<String> stateJsonSha256 = GeneratedColumn<String>(
    'state_json_sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _prefsKeyMeta = const VerificationMeta(
    'prefsKey',
  );
  @override
  late final GeneratedColumn<String> prefsKey = GeneratedColumn<String>(
    'prefs_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _prefsSha256Meta = const VerificationMeta(
    'prefsSha256',
  );
  @override
  late final GeneratedColumn<String> prefsSha256 = GeneratedColumn<String>(
    'prefs_sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _engineDbPathMeta = const VerificationMeta(
    'engineDbPath',
  );
  @override
  late final GeneratedColumn<String> engineDbPath = GeneratedColumn<String>(
    'engine_db_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSeedAtMeta = const VerificationMeta(
    'lastSeedAt',
  );
  @override
  late final GeneratedColumn<int> lastSeedAt = GeneratedColumn<int>(
    'last_seed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastCompareAtMeta = const VerificationMeta(
    'lastCompareAt',
  );
  @override
  late final GeneratedColumn<int> lastCompareAt = GeneratedColumn<int>(
    'last_compare_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    mode,
    stateJsonPath,
    stateJsonSha256,
    prefsKey,
    prefsSha256,
    engineDbPath,
    lastSeedAt,
    lastCompareAt,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'device_sync_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeviceSyncStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    }
    if (data.containsKey('state_json_path')) {
      context.handle(
        _stateJsonPathMeta,
        stateJsonPath.isAcceptableOrUnknown(
          data['state_json_path']!,
          _stateJsonPathMeta,
        ),
      );
    }
    if (data.containsKey('state_json_sha256')) {
      context.handle(
        _stateJsonSha256Meta,
        stateJsonSha256.isAcceptableOrUnknown(
          data['state_json_sha256']!,
          _stateJsonSha256Meta,
        ),
      );
    }
    if (data.containsKey('prefs_key')) {
      context.handle(
        _prefsKeyMeta,
        prefsKey.isAcceptableOrUnknown(data['prefs_key']!, _prefsKeyMeta),
      );
    }
    if (data.containsKey('prefs_sha256')) {
      context.handle(
        _prefsSha256Meta,
        prefsSha256.isAcceptableOrUnknown(
          data['prefs_sha256']!,
          _prefsSha256Meta,
        ),
      );
    }
    if (data.containsKey('engine_db_path')) {
      context.handle(
        _engineDbPathMeta,
        engineDbPath.isAcceptableOrUnknown(
          data['engine_db_path']!,
          _engineDbPathMeta,
        ),
      );
    }
    if (data.containsKey('last_seed_at')) {
      context.handle(
        _lastSeedAtMeta,
        lastSeedAt.isAcceptableOrUnknown(
          data['last_seed_at']!,
          _lastSeedAtMeta,
        ),
      );
    }
    if (data.containsKey('last_compare_at')) {
      context.handle(
        _lastCompareAtMeta,
        lastCompareAt.isAcceptableOrUnknown(
          data['last_compare_at']!,
          _lastCompareAtMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DeviceSyncStateData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceSyncStateData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      stateJsonPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state_json_path'],
      ),
      stateJsonSha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state_json_sha256'],
      ),
      prefsKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prefs_key'],
      ),
      prefsSha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prefs_sha256'],
      ),
      engineDbPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}engine_db_path'],
      ),
      lastSeedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_seed_at'],
      ),
      lastCompareAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_compare_at'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $DeviceSyncStateTable createAlias(String alias) {
    return $DeviceSyncStateTable(attachedDatabase, alias);
  }
}

class DeviceSyncStateData extends DataClass
    implements Insertable<DeviceSyncStateData> {
  final int id;
  final String mode;
  final String? stateJsonPath;
  final String? stateJsonSha256;
  final String? prefsKey;
  final String? prefsSha256;
  final String? engineDbPath;
  final int? lastSeedAt;
  final int? lastCompareAt;
  final String? note;
  const DeviceSyncStateData({
    required this.id,
    required this.mode,
    this.stateJsonPath,
    this.stateJsonSha256,
    this.prefsKey,
    this.prefsSha256,
    this.engineDbPath,
    this.lastSeedAt,
    this.lastCompareAt,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['mode'] = Variable<String>(mode);
    if (!nullToAbsent || stateJsonPath != null) {
      map['state_json_path'] = Variable<String>(stateJsonPath);
    }
    if (!nullToAbsent || stateJsonSha256 != null) {
      map['state_json_sha256'] = Variable<String>(stateJsonSha256);
    }
    if (!nullToAbsent || prefsKey != null) {
      map['prefs_key'] = Variable<String>(prefsKey);
    }
    if (!nullToAbsent || prefsSha256 != null) {
      map['prefs_sha256'] = Variable<String>(prefsSha256);
    }
    if (!nullToAbsent || engineDbPath != null) {
      map['engine_db_path'] = Variable<String>(engineDbPath);
    }
    if (!nullToAbsent || lastSeedAt != null) {
      map['last_seed_at'] = Variable<int>(lastSeedAt);
    }
    if (!nullToAbsent || lastCompareAt != null) {
      map['last_compare_at'] = Variable<int>(lastCompareAt);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  DeviceSyncStateCompanion toCompanion(bool nullToAbsent) {
    return DeviceSyncStateCompanion(
      id: Value(id),
      mode: Value(mode),
      stateJsonPath: stateJsonPath == null && nullToAbsent
          ? const Value.absent()
          : Value(stateJsonPath),
      stateJsonSha256: stateJsonSha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(stateJsonSha256),
      prefsKey: prefsKey == null && nullToAbsent
          ? const Value.absent()
          : Value(prefsKey),
      prefsSha256: prefsSha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(prefsSha256),
      engineDbPath: engineDbPath == null && nullToAbsent
          ? const Value.absent()
          : Value(engineDbPath),
      lastSeedAt: lastSeedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeedAt),
      lastCompareAt: lastCompareAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastCompareAt),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory DeviceSyncStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceSyncStateData(
      id: serializer.fromJson<int>(json['id']),
      mode: serializer.fromJson<String>(json['mode']),
      stateJsonPath: serializer.fromJson<String?>(json['stateJsonPath']),
      stateJsonSha256: serializer.fromJson<String?>(json['stateJsonSha256']),
      prefsKey: serializer.fromJson<String?>(json['prefsKey']),
      prefsSha256: serializer.fromJson<String?>(json['prefsSha256']),
      engineDbPath: serializer.fromJson<String?>(json['engineDbPath']),
      lastSeedAt: serializer.fromJson<int?>(json['lastSeedAt']),
      lastCompareAt: serializer.fromJson<int?>(json['lastCompareAt']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'mode': serializer.toJson<String>(mode),
      'stateJsonPath': serializer.toJson<String?>(stateJsonPath),
      'stateJsonSha256': serializer.toJson<String?>(stateJsonSha256),
      'prefsKey': serializer.toJson<String?>(prefsKey),
      'prefsSha256': serializer.toJson<String?>(prefsSha256),
      'engineDbPath': serializer.toJson<String?>(engineDbPath),
      'lastSeedAt': serializer.toJson<int?>(lastSeedAt),
      'lastCompareAt': serializer.toJson<int?>(lastCompareAt),
      'note': serializer.toJson<String?>(note),
    };
  }

  DeviceSyncStateData copyWith({
    int? id,
    String? mode,
    Value<String?> stateJsonPath = const Value.absent(),
    Value<String?> stateJsonSha256 = const Value.absent(),
    Value<String?> prefsKey = const Value.absent(),
    Value<String?> prefsSha256 = const Value.absent(),
    Value<String?> engineDbPath = const Value.absent(),
    Value<int?> lastSeedAt = const Value.absent(),
    Value<int?> lastCompareAt = const Value.absent(),
    Value<String?> note = const Value.absent(),
  }) => DeviceSyncStateData(
    id: id ?? this.id,
    mode: mode ?? this.mode,
    stateJsonPath: stateJsonPath.present
        ? stateJsonPath.value
        : this.stateJsonPath,
    stateJsonSha256: stateJsonSha256.present
        ? stateJsonSha256.value
        : this.stateJsonSha256,
    prefsKey: prefsKey.present ? prefsKey.value : this.prefsKey,
    prefsSha256: prefsSha256.present ? prefsSha256.value : this.prefsSha256,
    engineDbPath: engineDbPath.present ? engineDbPath.value : this.engineDbPath,
    lastSeedAt: lastSeedAt.present ? lastSeedAt.value : this.lastSeedAt,
    lastCompareAt: lastCompareAt.present
        ? lastCompareAt.value
        : this.lastCompareAt,
    note: note.present ? note.value : this.note,
  );
  DeviceSyncStateData copyWithCompanion(DeviceSyncStateCompanion data) {
    return DeviceSyncStateData(
      id: data.id.present ? data.id.value : this.id,
      mode: data.mode.present ? data.mode.value : this.mode,
      stateJsonPath: data.stateJsonPath.present
          ? data.stateJsonPath.value
          : this.stateJsonPath,
      stateJsonSha256: data.stateJsonSha256.present
          ? data.stateJsonSha256.value
          : this.stateJsonSha256,
      prefsKey: data.prefsKey.present ? data.prefsKey.value : this.prefsKey,
      prefsSha256: data.prefsSha256.present
          ? data.prefsSha256.value
          : this.prefsSha256,
      engineDbPath: data.engineDbPath.present
          ? data.engineDbPath.value
          : this.engineDbPath,
      lastSeedAt: data.lastSeedAt.present
          ? data.lastSeedAt.value
          : this.lastSeedAt,
      lastCompareAt: data.lastCompareAt.present
          ? data.lastCompareAt.value
          : this.lastCompareAt,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceSyncStateData(')
          ..write('id: $id, ')
          ..write('mode: $mode, ')
          ..write('stateJsonPath: $stateJsonPath, ')
          ..write('stateJsonSha256: $stateJsonSha256, ')
          ..write('prefsKey: $prefsKey, ')
          ..write('prefsSha256: $prefsSha256, ')
          ..write('engineDbPath: $engineDbPath, ')
          ..write('lastSeedAt: $lastSeedAt, ')
          ..write('lastCompareAt: $lastCompareAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    mode,
    stateJsonPath,
    stateJsonSha256,
    prefsKey,
    prefsSha256,
    engineDbPath,
    lastSeedAt,
    lastCompareAt,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceSyncStateData &&
          other.id == this.id &&
          other.mode == this.mode &&
          other.stateJsonPath == this.stateJsonPath &&
          other.stateJsonSha256 == this.stateJsonSha256 &&
          other.prefsKey == this.prefsKey &&
          other.prefsSha256 == this.prefsSha256 &&
          other.engineDbPath == this.engineDbPath &&
          other.lastSeedAt == this.lastSeedAt &&
          other.lastCompareAt == this.lastCompareAt &&
          other.note == this.note);
}

class DeviceSyncStateCompanion extends UpdateCompanion<DeviceSyncStateData> {
  final Value<int> id;
  final Value<String> mode;
  final Value<String?> stateJsonPath;
  final Value<String?> stateJsonSha256;
  final Value<String?> prefsKey;
  final Value<String?> prefsSha256;
  final Value<String?> engineDbPath;
  final Value<int?> lastSeedAt;
  final Value<int?> lastCompareAt;
  final Value<String?> note;
  const DeviceSyncStateCompanion({
    this.id = const Value.absent(),
    this.mode = const Value.absent(),
    this.stateJsonPath = const Value.absent(),
    this.stateJsonSha256 = const Value.absent(),
    this.prefsKey = const Value.absent(),
    this.prefsSha256 = const Value.absent(),
    this.engineDbPath = const Value.absent(),
    this.lastSeedAt = const Value.absent(),
    this.lastCompareAt = const Value.absent(),
    this.note = const Value.absent(),
  });
  DeviceSyncStateCompanion.insert({
    this.id = const Value.absent(),
    this.mode = const Value.absent(),
    this.stateJsonPath = const Value.absent(),
    this.stateJsonSha256 = const Value.absent(),
    this.prefsKey = const Value.absent(),
    this.prefsSha256 = const Value.absent(),
    this.engineDbPath = const Value.absent(),
    this.lastSeedAt = const Value.absent(),
    this.lastCompareAt = const Value.absent(),
    this.note = const Value.absent(),
  });
  static Insertable<DeviceSyncStateData> custom({
    Expression<int>? id,
    Expression<String>? mode,
    Expression<String>? stateJsonPath,
    Expression<String>? stateJsonSha256,
    Expression<String>? prefsKey,
    Expression<String>? prefsSha256,
    Expression<String>? engineDbPath,
    Expression<int>? lastSeedAt,
    Expression<int>? lastCompareAt,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (mode != null) 'mode': mode,
      if (stateJsonPath != null) 'state_json_path': stateJsonPath,
      if (stateJsonSha256 != null) 'state_json_sha256': stateJsonSha256,
      if (prefsKey != null) 'prefs_key': prefsKey,
      if (prefsSha256 != null) 'prefs_sha256': prefsSha256,
      if (engineDbPath != null) 'engine_db_path': engineDbPath,
      if (lastSeedAt != null) 'last_seed_at': lastSeedAt,
      if (lastCompareAt != null) 'last_compare_at': lastCompareAt,
      if (note != null) 'note': note,
    });
  }

  DeviceSyncStateCompanion copyWith({
    Value<int>? id,
    Value<String>? mode,
    Value<String?>? stateJsonPath,
    Value<String?>? stateJsonSha256,
    Value<String?>? prefsKey,
    Value<String?>? prefsSha256,
    Value<String?>? engineDbPath,
    Value<int?>? lastSeedAt,
    Value<int?>? lastCompareAt,
    Value<String?>? note,
  }) {
    return DeviceSyncStateCompanion(
      id: id ?? this.id,
      mode: mode ?? this.mode,
      stateJsonPath: stateJsonPath ?? this.stateJsonPath,
      stateJsonSha256: stateJsonSha256 ?? this.stateJsonSha256,
      prefsKey: prefsKey ?? this.prefsKey,
      prefsSha256: prefsSha256 ?? this.prefsSha256,
      engineDbPath: engineDbPath ?? this.engineDbPath,
      lastSeedAt: lastSeedAt ?? this.lastSeedAt,
      lastCompareAt: lastCompareAt ?? this.lastCompareAt,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (stateJsonPath.present) {
      map['state_json_path'] = Variable<String>(stateJsonPath.value);
    }
    if (stateJsonSha256.present) {
      map['state_json_sha256'] = Variable<String>(stateJsonSha256.value);
    }
    if (prefsKey.present) {
      map['prefs_key'] = Variable<String>(prefsKey.value);
    }
    if (prefsSha256.present) {
      map['prefs_sha256'] = Variable<String>(prefsSha256.value);
    }
    if (engineDbPath.present) {
      map['engine_db_path'] = Variable<String>(engineDbPath.value);
    }
    if (lastSeedAt.present) {
      map['last_seed_at'] = Variable<int>(lastSeedAt.value);
    }
    if (lastCompareAt.present) {
      map['last_compare_at'] = Variable<int>(lastCompareAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeviceSyncStateCompanion(')
          ..write('id: $id, ')
          ..write('mode: $mode, ')
          ..write('stateJsonPath: $stateJsonPath, ')
          ..write('stateJsonSha256: $stateJsonSha256, ')
          ..write('prefsKey: $prefsKey, ')
          ..write('prefsSha256: $prefsSha256, ')
          ..write('engineDbPath: $engineDbPath, ')
          ..write('lastSeedAt: $lastSeedAt, ')
          ..write('lastCompareAt: $lastCompareAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $FolderTrackTable extends FolderTrack
    with TableInfo<$FolderTrackTable, FolderTrackData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FolderTrackTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<int> folderId = GeneratedColumn<int>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES folders (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [folderId, trackId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folder_track';
  @override
  VerificationContext validateIntegrity(
    Insertable<FolderTrackData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {folderId, trackId};
  @override
  FolderTrackData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FolderTrackData(
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}folder_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $FolderTrackTable createAlias(String alias) {
    return $FolderTrackTable(attachedDatabase, alias);
  }
}

class FolderTrackData extends DataClass implements Insertable<FolderTrackData> {
  final int folderId;
  final String trackId;
  final int position;
  const FolderTrackData({
    required this.folderId,
    required this.trackId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['folder_id'] = Variable<int>(folderId);
    map['track_id'] = Variable<String>(trackId);
    map['position'] = Variable<int>(position);
    return map;
  }

  FolderTrackCompanion toCompanion(bool nullToAbsent) {
    return FolderTrackCompanion(
      folderId: Value(folderId),
      trackId: Value(trackId),
      position: Value(position),
    );
  }

  factory FolderTrackData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FolderTrackData(
      folderId: serializer.fromJson<int>(json['folderId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'folderId': serializer.toJson<int>(folderId),
      'trackId': serializer.toJson<String>(trackId),
      'position': serializer.toJson<int>(position),
    };
  }

  FolderTrackData copyWith({int? folderId, String? trackId, int? position}) =>
      FolderTrackData(
        folderId: folderId ?? this.folderId,
        trackId: trackId ?? this.trackId,
        position: position ?? this.position,
      );
  FolderTrackData copyWithCompanion(FolderTrackCompanion data) {
    return FolderTrackData(
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FolderTrackData(')
          ..write('folderId: $folderId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(folderId, trackId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderTrackData &&
          other.folderId == this.folderId &&
          other.trackId == this.trackId &&
          other.position == this.position);
}

class FolderTrackCompanion extends UpdateCompanion<FolderTrackData> {
  final Value<int> folderId;
  final Value<String> trackId;
  final Value<int> position;
  final Value<int> rowid;
  const FolderTrackCompanion({
    this.folderId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FolderTrackCompanion.insert({
    required int folderId,
    required String trackId,
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : folderId = Value(folderId),
       trackId = Value(trackId);
  static Insertable<FolderTrackData> custom({
    Expression<int>? folderId,
    Expression<String>? trackId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (folderId != null) 'folder_id': folderId,
      if (trackId != null) 'track_id': trackId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FolderTrackCompanion copyWith({
    Value<int>? folderId,
    Value<String>? trackId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return FolderTrackCompanion(
      folderId: folderId ?? this.folderId,
      trackId: trackId ?? this.trackId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (folderId.present) {
      map['folder_id'] = Variable<int>(folderId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FolderTrackCompanion(')
          ..write('folderId: $folderId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistsTable extends Playlists
    with TableInfo<$PlaylistsTable, Playlist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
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
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT \'manual\' CHECK (kind IN (\'manual\',\'smart\',\'imported\'))',
    defaultValue: const CustomExpression('\'manual\''),
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceRefIdMeta = const VerificationMeta(
    'sourceRefId',
  );
  @override
  late final GeneratedColumn<String> sourceRefId = GeneratedColumn<String>(
    'source_ref_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES source_ref (source_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    playlistId,
    title,
    description,
    kind,
    sourceUrl,
    sourceRefId,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<Playlist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    }
    if (data.containsKey('source_ref_id')) {
      context.handle(
        _sourceRefIdMeta,
        sourceRefId.isAcceptableOrUnknown(
          data['source_ref_id']!,
          _sourceRefIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playlistId};
  @override
  Playlist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Playlist(
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      ),
      sourceRefId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_ref_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $PlaylistsTable createAlias(String alias) {
    return $PlaylistsTable(attachedDatabase, alias);
  }
}

class Playlist extends DataClass implements Insertable<Playlist> {
  final String playlistId;
  final String title;
  final String? description;
  final String kind;
  final String? sourceUrl;
  final String? sourceRefId;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Playlist({
    required this.playlistId,
    required this.title,
    this.description,
    required this.kind,
    this.sourceUrl,
    this.sourceRefId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['playlist_id'] = Variable<String>(playlistId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || sourceUrl != null) {
      map['source_url'] = Variable<String>(sourceUrl);
    }
    if (!nullToAbsent || sourceRefId != null) {
      map['source_ref_id'] = Variable<String>(sourceRefId);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      playlistId: Value(playlistId),
      title: Value(title),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      kind: Value(kind),
      sourceUrl: sourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceUrl),
      sourceRefId: sourceRefId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceRefId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Playlist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Playlist(
      playlistId: serializer.fromJson<String>(json['playlistId']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String?>(json['description']),
      kind: serializer.fromJson<String>(json['kind']),
      sourceUrl: serializer.fromJson<String?>(json['sourceUrl']),
      sourceRefId: serializer.fromJson<String?>(json['sourceRefId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playlistId': serializer.toJson<String>(playlistId),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String?>(description),
      'kind': serializer.toJson<String>(kind),
      'sourceUrl': serializer.toJson<String?>(sourceUrl),
      'sourceRefId': serializer.toJson<String?>(sourceRefId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Playlist copyWith({
    String? playlistId,
    String? title,
    Value<String?> description = const Value.absent(),
    String? kind,
    Value<String?> sourceUrl = const Value.absent(),
    Value<String?> sourceRefId = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Playlist(
    playlistId: playlistId ?? this.playlistId,
    title: title ?? this.title,
    description: description.present ? description.value : this.description,
    kind: kind ?? this.kind,
    sourceUrl: sourceUrl.present ? sourceUrl.value : this.sourceUrl,
    sourceRefId: sourceRefId.present ? sourceRefId.value : this.sourceRefId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Playlist copyWithCompanion(PlaylistsCompanion data) {
    return Playlist(
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      kind: data.kind.present ? data.kind.value : this.kind,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      sourceRefId: data.sourceRefId.present
          ? data.sourceRefId.value
          : this.sourceRefId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Playlist(')
          ..write('playlistId: $playlistId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('kind: $kind, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceRefId: $sourceRefId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    playlistId,
    title,
    description,
    kind,
    sourceUrl,
    sourceRefId,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Playlist &&
          other.playlistId == this.playlistId &&
          other.title == this.title &&
          other.description == this.description &&
          other.kind == this.kind &&
          other.sourceUrl == this.sourceUrl &&
          other.sourceRefId == this.sourceRefId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class PlaylistsCompanion extends UpdateCompanion<Playlist> {
  final Value<String> playlistId;
  final Value<String> title;
  final Value<String?> description;
  final Value<String> kind;
  final Value<String?> sourceUrl;
  final Value<String?> sourceRefId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const PlaylistsCompanion({
    this.playlistId = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.kind = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.sourceRefId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    required String playlistId,
    required String title,
    this.description = const Value.absent(),
    this.kind = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.sourceRefId = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : playlistId = Value(playlistId),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Playlist> custom({
    Expression<String>? playlistId,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? kind,
    Expression<String>? sourceUrl,
    Expression<String>? sourceRefId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (playlistId != null) 'playlist_id': playlistId,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (kind != null) 'kind': kind,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (sourceRefId != null) 'source_ref_id': sourceRefId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistsCompanion copyWith({
    Value<String>? playlistId,
    Value<String>? title,
    Value<String?>? description,
    Value<String>? kind,
    Value<String?>? sourceUrl,
    Value<String?>? sourceRefId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return PlaylistsCompanion(
      playlistId: playlistId ?? this.playlistId,
      title: title ?? this.title,
      description: description ?? this.description,
      kind: kind ?? this.kind,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceRefId: sourceRefId ?? this.sourceRefId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (sourceRefId.present) {
      map['source_ref_id'] = Variable<String>(sourceRefId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('playlistId: $playlistId, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('kind: $kind, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceRefId: $sourceRefId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistTrackTable extends PlaylistTrack
    with TableInfo<$PlaylistTrackTable, PlaylistTrackData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistTrackTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES playlists (playlist_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalPositionMeta = const VerificationMeta(
    'originalPosition',
  );
  @override
  late final GeneratedColumn<int> originalPosition = GeneratedColumn<int>(
    'original_position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedByMeta = const VerificationMeta(
    'addedBy',
  );
  @override
  late final GeneratedColumn<String> addedBy = GeneratedColumn<String>(
    'added_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    playlistId,
    trackId,
    position,
    originalPosition,
    addedAt,
    addedBy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_track';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistTrackData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('original_position')) {
      context.handle(
        _originalPositionMeta,
        originalPosition.isAcceptableOrUnknown(
          data['original_position']!,
          _originalPositionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalPositionMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('added_by')) {
      context.handle(
        _addedByMeta,
        addedBy.isAcceptableOrUnknown(data['added_by']!, _addedByMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playlistId, trackId};
  @override
  PlaylistTrackData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistTrackData(
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      originalPosition: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}original_position'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      ),
      addedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}added_by'],
      ),
    );
  }

  @override
  $PlaylistTrackTable createAlias(String alias) {
    return $PlaylistTrackTable(attachedDatabase, alias);
  }
}

class PlaylistTrackData extends DataClass
    implements Insertable<PlaylistTrackData> {
  final String playlistId;
  final String trackId;
  final int position;
  final int originalPosition;
  final int? addedAt;
  final String? addedBy;
  const PlaylistTrackData({
    required this.playlistId,
    required this.trackId,
    required this.position,
    required this.originalPosition,
    this.addedAt,
    this.addedBy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['playlist_id'] = Variable<String>(playlistId);
    map['track_id'] = Variable<String>(trackId);
    map['position'] = Variable<int>(position);
    map['original_position'] = Variable<int>(originalPosition);
    if (!nullToAbsent || addedAt != null) {
      map['added_at'] = Variable<int>(addedAt);
    }
    if (!nullToAbsent || addedBy != null) {
      map['added_by'] = Variable<String>(addedBy);
    }
    return map;
  }

  PlaylistTrackCompanion toCompanion(bool nullToAbsent) {
    return PlaylistTrackCompanion(
      playlistId: Value(playlistId),
      trackId: Value(trackId),
      position: Value(position),
      originalPosition: Value(originalPosition),
      addedAt: addedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(addedAt),
      addedBy: addedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(addedBy),
    );
  }

  factory PlaylistTrackData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistTrackData(
      playlistId: serializer.fromJson<String>(json['playlistId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      position: serializer.fromJson<int>(json['position']),
      originalPosition: serializer.fromJson<int>(json['originalPosition']),
      addedAt: serializer.fromJson<int?>(json['addedAt']),
      addedBy: serializer.fromJson<String?>(json['addedBy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playlistId': serializer.toJson<String>(playlistId),
      'trackId': serializer.toJson<String>(trackId),
      'position': serializer.toJson<int>(position),
      'originalPosition': serializer.toJson<int>(originalPosition),
      'addedAt': serializer.toJson<int?>(addedAt),
      'addedBy': serializer.toJson<String?>(addedBy),
    };
  }

  PlaylistTrackData copyWith({
    String? playlistId,
    String? trackId,
    int? position,
    int? originalPosition,
    Value<int?> addedAt = const Value.absent(),
    Value<String?> addedBy = const Value.absent(),
  }) => PlaylistTrackData(
    playlistId: playlistId ?? this.playlistId,
    trackId: trackId ?? this.trackId,
    position: position ?? this.position,
    originalPosition: originalPosition ?? this.originalPosition,
    addedAt: addedAt.present ? addedAt.value : this.addedAt,
    addedBy: addedBy.present ? addedBy.value : this.addedBy,
  );
  PlaylistTrackData copyWithCompanion(PlaylistTrackCompanion data) {
    return PlaylistTrackData(
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      position: data.position.present ? data.position.value : this.position,
      originalPosition: data.originalPosition.present
          ? data.originalPosition.value
          : this.originalPosition,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      addedBy: data.addedBy.present ? data.addedBy.value : this.addedBy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistTrackData(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('originalPosition: $originalPosition, ')
          ..write('addedAt: $addedAt, ')
          ..write('addedBy: $addedBy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    playlistId,
    trackId,
    position,
    originalPosition,
    addedAt,
    addedBy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistTrackData &&
          other.playlistId == this.playlistId &&
          other.trackId == this.trackId &&
          other.position == this.position &&
          other.originalPosition == this.originalPosition &&
          other.addedAt == this.addedAt &&
          other.addedBy == this.addedBy);
}

class PlaylistTrackCompanion extends UpdateCompanion<PlaylistTrackData> {
  final Value<String> playlistId;
  final Value<String> trackId;
  final Value<int> position;
  final Value<int> originalPosition;
  final Value<int?> addedAt;
  final Value<String?> addedBy;
  final Value<int> rowid;
  const PlaylistTrackCompanion({
    this.playlistId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.position = const Value.absent(),
    this.originalPosition = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.addedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistTrackCompanion.insert({
    required String playlistId,
    required String trackId,
    required int position,
    required int originalPosition,
    this.addedAt = const Value.absent(),
    this.addedBy = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : playlistId = Value(playlistId),
       trackId = Value(trackId),
       position = Value(position),
       originalPosition = Value(originalPosition);
  static Insertable<PlaylistTrackData> custom({
    Expression<String>? playlistId,
    Expression<String>? trackId,
    Expression<int>? position,
    Expression<int>? originalPosition,
    Expression<int>? addedAt,
    Expression<String>? addedBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (playlistId != null) 'playlist_id': playlistId,
      if (trackId != null) 'track_id': trackId,
      if (position != null) 'position': position,
      if (originalPosition != null) 'original_position': originalPosition,
      if (addedAt != null) 'added_at': addedAt,
      if (addedBy != null) 'added_by': addedBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistTrackCompanion copyWith({
    Value<String>? playlistId,
    Value<String>? trackId,
    Value<int>? position,
    Value<int>? originalPosition,
    Value<int?>? addedAt,
    Value<String?>? addedBy,
    Value<int>? rowid,
  }) {
    return PlaylistTrackCompanion(
      playlistId: playlistId ?? this.playlistId,
      trackId: trackId ?? this.trackId,
      position: position ?? this.position,
      originalPosition: originalPosition ?? this.originalPosition,
      addedAt: addedAt ?? this.addedAt,
      addedBy: addedBy ?? this.addedBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (originalPosition.present) {
      map['original_position'] = Variable<int>(originalPosition.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (addedBy.present) {
      map['added_by'] = Variable<String>(addedBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistTrackCompanion(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('originalPosition: $originalPosition, ')
          ..write('addedAt: $addedAt, ')
          ..write('addedBy: $addedBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, Tag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<String> tagId = GeneratedColumn<String>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namespaceMeta = const VerificationMeta(
    'namespace',
  );
  @override
  late final GeneratedColumn<String> namespace = GeneratedColumn<String>(
    'namespace',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (namespace IN (\'user\',\'auto\',\'source\'))',
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [tagId, namespace, label, color];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<Tag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    if (data.containsKey('namespace')) {
      context.handle(
        _namespaceMeta,
        namespace.isAcceptableOrUnknown(data['namespace']!, _namespaceMeta),
      );
    } else if (isInserting) {
      context.missing(_namespaceMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {tagId};
  @override
  Tag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Tag(
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_id'],
      )!,
      namespace: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}namespace'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class Tag extends DataClass implements Insertable<Tag> {
  final String tagId;
  final String namespace;
  final String label;
  final String? color;
  const Tag({
    required this.tagId,
    required this.namespace,
    required this.label,
    this.color,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['tag_id'] = Variable<String>(tagId);
    map['namespace'] = Variable<String>(namespace);
    map['label'] = Variable<String>(label);
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
      tagId: Value(tagId),
      namespace: Value(namespace),
      label: Value(label),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
    );
  }

  factory Tag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Tag(
      tagId: serializer.fromJson<String>(json['tagId']),
      namespace: serializer.fromJson<String>(json['namespace']),
      label: serializer.fromJson<String>(json['label']),
      color: serializer.fromJson<String?>(json['color']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'tagId': serializer.toJson<String>(tagId),
      'namespace': serializer.toJson<String>(namespace),
      'label': serializer.toJson<String>(label),
      'color': serializer.toJson<String?>(color),
    };
  }

  Tag copyWith({
    String? tagId,
    String? namespace,
    String? label,
    Value<String?> color = const Value.absent(),
  }) => Tag(
    tagId: tagId ?? this.tagId,
    namespace: namespace ?? this.namespace,
    label: label ?? this.label,
    color: color.present ? color.value : this.color,
  );
  Tag copyWithCompanion(TagsCompanion data) {
    return Tag(
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
      namespace: data.namespace.present ? data.namespace.value : this.namespace,
      label: data.label.present ? data.label.value : this.label,
      color: data.color.present ? data.color.value : this.color,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Tag(')
          ..write('tagId: $tagId, ')
          ..write('namespace: $namespace, ')
          ..write('label: $label, ')
          ..write('color: $color')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(tagId, namespace, label, color);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Tag &&
          other.tagId == this.tagId &&
          other.namespace == this.namespace &&
          other.label == this.label &&
          other.color == this.color);
}

class TagsCompanion extends UpdateCompanion<Tag> {
  final Value<String> tagId;
  final Value<String> namespace;
  final Value<String> label;
  final Value<String?> color;
  final Value<int> rowid;
  const TagsCompanion({
    this.tagId = const Value.absent(),
    this.namespace = const Value.absent(),
    this.label = const Value.absent(),
    this.color = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TagsCompanion.insert({
    required String tagId,
    required String namespace,
    required String label,
    this.color = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : tagId = Value(tagId),
       namespace = Value(namespace),
       label = Value(label);
  static Insertable<Tag> custom({
    Expression<String>? tagId,
    Expression<String>? namespace,
    Expression<String>? label,
    Expression<String>? color,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (tagId != null) 'tag_id': tagId,
      if (namespace != null) 'namespace': namespace,
      if (label != null) 'label': label,
      if (color != null) 'color': color,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TagsCompanion copyWith({
    Value<String>? tagId,
    Value<String>? namespace,
    Value<String>? label,
    Value<String?>? color,
    Value<int>? rowid,
  }) {
    return TagsCompanion(
      tagId: tagId ?? this.tagId,
      namespace: namespace ?? this.namespace,
      label: label ?? this.label,
      color: color ?? this.color,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (tagId.present) {
      map['tag_id'] = Variable<String>(tagId.value);
    }
    if (namespace.present) {
      map['namespace'] = Variable<String>(namespace.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('tagId: $tagId, ')
          ..write('namespace: $namespace, ')
          ..write('label: $label, ')
          ..write('color: $color, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackTagTable extends TrackTag
    with TableInfo<$TrackTagTable, TrackTagData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackTagTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<String> tagId = GeneratedColumn<String>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tags (tag_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _assertionIdMeta = const VerificationMeta(
    'assertionId',
  );
  @override
  late final GeneratedColumn<String> assertionId = GeneratedColumn<String>(
    'assertion_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES field_assertion (assertion_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    tagId,
    origin,
    confidence,
    assertionId,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_tag';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackTagData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('assertion_id')) {
      context.handle(
        _assertionIdMeta,
        assertionId.isAcceptableOrUnknown(
          data['assertion_id']!,
          _assertionIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId, tagId};
  @override
  TrackTagData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackTagData(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_id'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      ),
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      ),
      assertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assertion_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TrackTagTable createAlias(String alias) {
    return $TrackTagTable(attachedDatabase, alias);
  }
}

class TrackTagData extends DataClass implements Insertable<TrackTagData> {
  final String trackId;
  final String tagId;
  final String? origin;
  final double? confidence;
  final String? assertionId;
  final int createdAt;
  const TrackTagData({
    required this.trackId,
    required this.tagId,
    this.origin,
    this.confidence,
    this.assertionId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['tag_id'] = Variable<String>(tagId);
    if (!nullToAbsent || origin != null) {
      map['origin'] = Variable<String>(origin);
    }
    if (!nullToAbsent || confidence != null) {
      map['confidence'] = Variable<double>(confidence);
    }
    if (!nullToAbsent || assertionId != null) {
      map['assertion_id'] = Variable<String>(assertionId);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  TrackTagCompanion toCompanion(bool nullToAbsent) {
    return TrackTagCompanion(
      trackId: Value(trackId),
      tagId: Value(tagId),
      origin: origin == null && nullToAbsent
          ? const Value.absent()
          : Value(origin),
      confidence: confidence == null && nullToAbsent
          ? const Value.absent()
          : Value(confidence),
      assertionId: assertionId == null && nullToAbsent
          ? const Value.absent()
          : Value(assertionId),
      createdAt: Value(createdAt),
    );
  }

  factory TrackTagData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackTagData(
      trackId: serializer.fromJson<String>(json['trackId']),
      tagId: serializer.fromJson<String>(json['tagId']),
      origin: serializer.fromJson<String?>(json['origin']),
      confidence: serializer.fromJson<double?>(json['confidence']),
      assertionId: serializer.fromJson<String?>(json['assertionId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'tagId': serializer.toJson<String>(tagId),
      'origin': serializer.toJson<String?>(origin),
      'confidence': serializer.toJson<double?>(confidence),
      'assertionId': serializer.toJson<String?>(assertionId),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  TrackTagData copyWith({
    String? trackId,
    String? tagId,
    Value<String?> origin = const Value.absent(),
    Value<double?> confidence = const Value.absent(),
    Value<String?> assertionId = const Value.absent(),
    int? createdAt,
  }) => TrackTagData(
    trackId: trackId ?? this.trackId,
    tagId: tagId ?? this.tagId,
    origin: origin.present ? origin.value : this.origin,
    confidence: confidence.present ? confidence.value : this.confidence,
    assertionId: assertionId.present ? assertionId.value : this.assertionId,
    createdAt: createdAt ?? this.createdAt,
  );
  TrackTagData copyWithCompanion(TrackTagCompanion data) {
    return TrackTagData(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
      origin: data.origin.present ? data.origin.value : this.origin,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      assertionId: data.assertionId.present
          ? data.assertionId.value
          : this.assertionId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackTagData(')
          ..write('trackId: $trackId, ')
          ..write('tagId: $tagId, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(trackId, tagId, origin, confidence, assertionId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackTagData &&
          other.trackId == this.trackId &&
          other.tagId == this.tagId &&
          other.origin == this.origin &&
          other.confidence == this.confidence &&
          other.assertionId == this.assertionId &&
          other.createdAt == this.createdAt);
}

class TrackTagCompanion extends UpdateCompanion<TrackTagData> {
  final Value<String> trackId;
  final Value<String> tagId;
  final Value<String?> origin;
  final Value<double?> confidence;
  final Value<String?> assertionId;
  final Value<int> createdAt;
  final Value<int> rowid;
  const TrackTagCompanion({
    this.trackId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.assertionId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackTagCompanion.insert({
    required String trackId,
    required String tagId,
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.assertionId = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       tagId = Value(tagId),
       createdAt = Value(createdAt);
  static Insertable<TrackTagData> custom({
    Expression<String>? trackId,
    Expression<String>? tagId,
    Expression<String>? origin,
    Expression<double>? confidence,
    Expression<String>? assertionId,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (tagId != null) 'tag_id': tagId,
      if (origin != null) 'origin': origin,
      if (confidence != null) 'confidence': confidence,
      if (assertionId != null) 'assertion_id': assertionId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackTagCompanion copyWith({
    Value<String>? trackId,
    Value<String>? tagId,
    Value<String?>? origin,
    Value<double?>? confidence,
    Value<String?>? assertionId,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return TrackTagCompanion(
      trackId: trackId ?? this.trackId,
      tagId: tagId ?? this.tagId,
      origin: origin ?? this.origin,
      confidence: confidence ?? this.confidence,
      assertionId: assertionId ?? this.assertionId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<String>(tagId.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (assertionId.present) {
      map['assertion_id'] = Variable<String>(assertionId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackTagCompanion(')
          ..write('trackId: $trackId, ')
          ..write('tagId: $tagId, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SmartRulesTable extends SmartRules
    with TableInfo<$SmartRulesTable, SmartRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SmartRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ruleIdMeta = const VerificationMeta('ruleId');
  @override
  late final GeneratedColumn<String> ruleId = GeneratedColumn<String>(
    'rule_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES playlists (playlist_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (op IN (\'eq\',\'neq\',\'gt\',\'gte\',\'lt\',\'lte\',\'between\',\'contains\',\'in\',\'is_null\'))',
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _joinOpMeta = const VerificationMeta('joinOp');
  @override
  late final GeneratedColumn<String> joinOp = GeneratedColumn<String>(
    'join',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT \'AND\' CHECK ("join" IN (\'AND\',\'OR\'))',
    defaultValue: const CustomExpression('\'AND\''),
  );
  static const VerificationMeta _negateMeta = const VerificationMeta('negate');
  @override
  late final GeneratedColumn<int> negate = GeneratedColumn<int>(
    'negate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    ruleId,
    playlistId,
    field,
    op,
    valueJson,
    joinOp,
    negate,
    sortOrder,
    enabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'smart_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<SmartRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('rule_id')) {
      context.handle(
        _ruleIdMeta,
        ruleId.isAcceptableOrUnknown(data['rule_id']!, _ruleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleIdMeta);
    }
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    if (data.containsKey('join')) {
      context.handle(
        _joinOpMeta,
        joinOp.isAcceptableOrUnknown(data['join']!, _joinOpMeta),
      );
    }
    if (data.containsKey('negate')) {
      context.handle(
        _negateMeta,
        negate.isAcceptableOrUnknown(data['negate']!, _negateMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ruleId};
  @override
  SmartRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SmartRule(
      ruleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_id'],
      )!,
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      )!,
      joinOp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}join'],
      )!,
      negate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}negate'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $SmartRulesTable createAlias(String alias) {
    return $SmartRulesTable(attachedDatabase, alias);
  }
}

class SmartRule extends DataClass implements Insertable<SmartRule> {
  final String ruleId;
  final String playlistId;
  final String field;
  final String op;
  final String valueJson;
  final String joinOp;
  final int negate;
  final int sortOrder;
  final int enabled;
  const SmartRule({
    required this.ruleId,
    required this.playlistId,
    required this.field,
    required this.op,
    required this.valueJson,
    required this.joinOp,
    required this.negate,
    required this.sortOrder,
    required this.enabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['rule_id'] = Variable<String>(ruleId);
    map['playlist_id'] = Variable<String>(playlistId);
    map['field'] = Variable<String>(field);
    map['op'] = Variable<String>(op);
    map['value_json'] = Variable<String>(valueJson);
    map['join'] = Variable<String>(joinOp);
    map['negate'] = Variable<int>(negate);
    map['sort_order'] = Variable<int>(sortOrder);
    map['enabled'] = Variable<int>(enabled);
    return map;
  }

  SmartRulesCompanion toCompanion(bool nullToAbsent) {
    return SmartRulesCompanion(
      ruleId: Value(ruleId),
      playlistId: Value(playlistId),
      field: Value(field),
      op: Value(op),
      valueJson: Value(valueJson),
      joinOp: Value(joinOp),
      negate: Value(negate),
      sortOrder: Value(sortOrder),
      enabled: Value(enabled),
    );
  }

  factory SmartRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SmartRule(
      ruleId: serializer.fromJson<String>(json['ruleId']),
      playlistId: serializer.fromJson<String>(json['playlistId']),
      field: serializer.fromJson<String>(json['field']),
      op: serializer.fromJson<String>(json['op']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
      joinOp: serializer.fromJson<String>(json['joinOp']),
      negate: serializer.fromJson<int>(json['negate']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      enabled: serializer.fromJson<int>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ruleId': serializer.toJson<String>(ruleId),
      'playlistId': serializer.toJson<String>(playlistId),
      'field': serializer.toJson<String>(field),
      'op': serializer.toJson<String>(op),
      'valueJson': serializer.toJson<String>(valueJson),
      'joinOp': serializer.toJson<String>(joinOp),
      'negate': serializer.toJson<int>(negate),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'enabled': serializer.toJson<int>(enabled),
    };
  }

  SmartRule copyWith({
    String? ruleId,
    String? playlistId,
    String? field,
    String? op,
    String? valueJson,
    String? joinOp,
    int? negate,
    int? sortOrder,
    int? enabled,
  }) => SmartRule(
    ruleId: ruleId ?? this.ruleId,
    playlistId: playlistId ?? this.playlistId,
    field: field ?? this.field,
    op: op ?? this.op,
    valueJson: valueJson ?? this.valueJson,
    joinOp: joinOp ?? this.joinOp,
    negate: negate ?? this.negate,
    sortOrder: sortOrder ?? this.sortOrder,
    enabled: enabled ?? this.enabled,
  );
  SmartRule copyWithCompanion(SmartRulesCompanion data) {
    return SmartRule(
      ruleId: data.ruleId.present ? data.ruleId.value : this.ruleId,
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      field: data.field.present ? data.field.value : this.field,
      op: data.op.present ? data.op.value : this.op,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      joinOp: data.joinOp.present ? data.joinOp.value : this.joinOp,
      negate: data.negate.present ? data.negate.value : this.negate,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SmartRule(')
          ..write('ruleId: $ruleId, ')
          ..write('playlistId: $playlistId, ')
          ..write('field: $field, ')
          ..write('op: $op, ')
          ..write('valueJson: $valueJson, ')
          ..write('joinOp: $joinOp, ')
          ..write('negate: $negate, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ruleId,
    playlistId,
    field,
    op,
    valueJson,
    joinOp,
    negate,
    sortOrder,
    enabled,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SmartRule &&
          other.ruleId == this.ruleId &&
          other.playlistId == this.playlistId &&
          other.field == this.field &&
          other.op == this.op &&
          other.valueJson == this.valueJson &&
          other.joinOp == this.joinOp &&
          other.negate == this.negate &&
          other.sortOrder == this.sortOrder &&
          other.enabled == this.enabled);
}

class SmartRulesCompanion extends UpdateCompanion<SmartRule> {
  final Value<String> ruleId;
  final Value<String> playlistId;
  final Value<String> field;
  final Value<String> op;
  final Value<String> valueJson;
  final Value<String> joinOp;
  final Value<int> negate;
  final Value<int> sortOrder;
  final Value<int> enabled;
  final Value<int> rowid;
  const SmartRulesCompanion({
    this.ruleId = const Value.absent(),
    this.playlistId = const Value.absent(),
    this.field = const Value.absent(),
    this.op = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.joinOp = const Value.absent(),
    this.negate = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SmartRulesCompanion.insert({
    required String ruleId,
    required String playlistId,
    required String field,
    required String op,
    required String valueJson,
    this.joinOp = const Value.absent(),
    this.negate = const Value.absent(),
    required int sortOrder,
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ruleId = Value(ruleId),
       playlistId = Value(playlistId),
       field = Value(field),
       op = Value(op),
       valueJson = Value(valueJson),
       sortOrder = Value(sortOrder);
  static Insertable<SmartRule> custom({
    Expression<String>? ruleId,
    Expression<String>? playlistId,
    Expression<String>? field,
    Expression<String>? op,
    Expression<String>? valueJson,
    Expression<String>? joinOp,
    Expression<int>? negate,
    Expression<int>? sortOrder,
    Expression<int>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ruleId != null) 'rule_id': ruleId,
      if (playlistId != null) 'playlist_id': playlistId,
      if (field != null) 'field': field,
      if (op != null) 'op': op,
      if (valueJson != null) 'value_json': valueJson,
      if (joinOp != null) 'join': joinOp,
      if (negate != null) 'negate': negate,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SmartRulesCompanion copyWith({
    Value<String>? ruleId,
    Value<String>? playlistId,
    Value<String>? field,
    Value<String>? op,
    Value<String>? valueJson,
    Value<String>? joinOp,
    Value<int>? negate,
    Value<int>? sortOrder,
    Value<int>? enabled,
    Value<int>? rowid,
  }) {
    return SmartRulesCompanion(
      ruleId: ruleId ?? this.ruleId,
      playlistId: playlistId ?? this.playlistId,
      field: field ?? this.field,
      op: op ?? this.op,
      valueJson: valueJson ?? this.valueJson,
      joinOp: joinOp ?? this.joinOp,
      negate: negate ?? this.negate,
      sortOrder: sortOrder ?? this.sortOrder,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ruleId.present) {
      map['rule_id'] = Variable<String>(ruleId.value);
    }
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (joinOp.present) {
      map['join'] = Variable<String>(joinOp.value);
    }
    if (negate.present) {
      map['negate'] = Variable<int>(negate.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SmartRulesCompanion(')
          ..write('ruleId: $ruleId, ')
          ..write('playlistId: $playlistId, ')
          ..write('field: $field, ')
          ..write('op: $op, ')
          ..write('valueJson: $valueJson, ')
          ..write('joinOp: $joinOp, ')
          ..write('negate: $negate, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetsTable extends Sets with TableInfo<$SetsTable, DJSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _setIdMeta = const VerificationMeta('setId');
  @override
  late final GeneratedColumn<String> setId = GeneratedColumn<String>(
    'set_id',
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
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetDurationMsMeta = const VerificationMeta(
    'targetDurationMs',
  );
  @override
  late final GeneratedColumn<int> targetDurationMs = GeneratedColumn<int>(
    'target_duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exportPathRelMeta = const VerificationMeta(
    'exportPathRel',
  );
  @override
  late final GeneratedColumn<String> exportPathRel = GeneratedColumn<String>(
    'export_path_rel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    setId,
    name,
    notes,
    targetDurationMs,
    createdAt,
    updatedAt,
    deletedAt,
    exportPathRel,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<DJSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('set_id')) {
      context.handle(
        _setIdMeta,
        setId.isAcceptableOrUnknown(data['set_id']!, _setIdMeta),
      );
    } else if (isInserting) {
      context.missing(_setIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('target_duration_ms')) {
      context.handle(
        _targetDurationMsMeta,
        targetDurationMs.isAcceptableOrUnknown(
          data['target_duration_ms']!,
          _targetDurationMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('export_path_rel')) {
      context.handle(
        _exportPathRelMeta,
        exportPathRel.isAcceptableOrUnknown(
          data['export_path_rel']!,
          _exportPathRelMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {setId};
  @override
  DJSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DJSet(
      setId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      targetDurationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_duration_ms'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      exportPathRel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}export_path_rel'],
      ),
    );
  }

  @override
  $SetsTable createAlias(String alias) {
    return $SetsTable(attachedDatabase, alias);
  }
}

class DJSet extends DataClass implements Insertable<DJSet> {
  final String setId;
  final String name;
  final String? notes;
  final int? targetDurationMs;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final String? exportPathRel;
  const DJSet({
    required this.setId,
    required this.name,
    this.notes,
    this.targetDurationMs,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.exportPathRel,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['set_id'] = Variable<String>(setId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    if (!nullToAbsent || targetDurationMs != null) {
      map['target_duration_ms'] = Variable<int>(targetDurationMs);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    if (!nullToAbsent || exportPathRel != null) {
      map['export_path_rel'] = Variable<String>(exportPathRel);
    }
    return map;
  }

  SetsCompanion toCompanion(bool nullToAbsent) {
    return SetsCompanion(
      setId: Value(setId),
      name: Value(name),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      targetDurationMs: targetDurationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(targetDurationMs),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      exportPathRel: exportPathRel == null && nullToAbsent
          ? const Value.absent()
          : Value(exportPathRel),
    );
  }

  factory DJSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DJSet(
      setId: serializer.fromJson<String>(json['setId']),
      name: serializer.fromJson<String>(json['name']),
      notes: serializer.fromJson<String?>(json['notes']),
      targetDurationMs: serializer.fromJson<int?>(json['targetDurationMs']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      exportPathRel: serializer.fromJson<String?>(json['exportPathRel']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'setId': serializer.toJson<String>(setId),
      'name': serializer.toJson<String>(name),
      'notes': serializer.toJson<String?>(notes),
      'targetDurationMs': serializer.toJson<int?>(targetDurationMs),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'exportPathRel': serializer.toJson<String?>(exportPathRel),
    };
  }

  DJSet copyWith({
    String? setId,
    String? name,
    Value<String?> notes = const Value.absent(),
    Value<int?> targetDurationMs = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    Value<String?> exportPathRel = const Value.absent(),
  }) => DJSet(
    setId: setId ?? this.setId,
    name: name ?? this.name,
    notes: notes.present ? notes.value : this.notes,
    targetDurationMs: targetDurationMs.present
        ? targetDurationMs.value
        : this.targetDurationMs,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    exportPathRel: exportPathRel.present
        ? exportPathRel.value
        : this.exportPathRel,
  );
  DJSet copyWithCompanion(SetsCompanion data) {
    return DJSet(
      setId: data.setId.present ? data.setId.value : this.setId,
      name: data.name.present ? data.name.value : this.name,
      notes: data.notes.present ? data.notes.value : this.notes,
      targetDurationMs: data.targetDurationMs.present
          ? data.targetDurationMs.value
          : this.targetDurationMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      exportPathRel: data.exportPathRel.present
          ? data.exportPathRel.value
          : this.exportPathRel,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DJSet(')
          ..write('setId: $setId, ')
          ..write('name: $name, ')
          ..write('notes: $notes, ')
          ..write('targetDurationMs: $targetDurationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('exportPathRel: $exportPathRel')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    setId,
    name,
    notes,
    targetDurationMs,
    createdAt,
    updatedAt,
    deletedAt,
    exportPathRel,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DJSet &&
          other.setId == this.setId &&
          other.name == this.name &&
          other.notes == this.notes &&
          other.targetDurationMs == this.targetDurationMs &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.exportPathRel == this.exportPathRel);
}

class SetsCompanion extends UpdateCompanion<DJSet> {
  final Value<String> setId;
  final Value<String> name;
  final Value<String?> notes;
  final Value<int?> targetDurationMs;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<String?> exportPathRel;
  final Value<int> rowid;
  const SetsCompanion({
    this.setId = const Value.absent(),
    this.name = const Value.absent(),
    this.notes = const Value.absent(),
    this.targetDurationMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.exportPathRel = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetsCompanion.insert({
    required String setId,
    required String name,
    this.notes = const Value.absent(),
    this.targetDurationMs = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.exportPathRel = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : setId = Value(setId),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<DJSet> custom({
    Expression<String>? setId,
    Expression<String>? name,
    Expression<String>? notes,
    Expression<int>? targetDurationMs,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<String>? exportPathRel,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (setId != null) 'set_id': setId,
      if (name != null) 'name': name,
      if (notes != null) 'notes': notes,
      if (targetDurationMs != null) 'target_duration_ms': targetDurationMs,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (exportPathRel != null) 'export_path_rel': exportPathRel,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetsCompanion copyWith({
    Value<String>? setId,
    Value<String>? name,
    Value<String?>? notes,
    Value<int?>? targetDurationMs,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<String?>? exportPathRel,
    Value<int>? rowid,
  }) {
    return SetsCompanion(
      setId: setId ?? this.setId,
      name: name ?? this.name,
      notes: notes ?? this.notes,
      targetDurationMs: targetDurationMs ?? this.targetDurationMs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      exportPathRel: exportPathRel ?? this.exportPathRel,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (setId.present) {
      map['set_id'] = Variable<String>(setId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (targetDurationMs.present) {
      map['target_duration_ms'] = Variable<int>(targetDurationMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (exportPathRel.present) {
      map['export_path_rel'] = Variable<String>(exportPathRel.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetsCompanion(')
          ..write('setId: $setId, ')
          ..write('name: $name, ')
          ..write('notes: $notes, ')
          ..write('targetDurationMs: $targetDurationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('exportPathRel: $exportPathRel, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetTracksTable extends SetTracks
    with TableInfo<$SetTracksTable, DJSetTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _setIdMeta = const VerificationMeta('setId');
  @override
  late final GeneratedColumn<String> setId = GeneratedColumn<String>(
    'set_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sets (set_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryMsMeta = const VerificationMeta(
    'entryMs',
  );
  @override
  late final GeneratedColumn<int> entryMs = GeneratedColumn<int>(
    'entry_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _exitMsMeta = const VerificationMeta('exitMs');
  @override
  late final GeneratedColumn<int> exitMs = GeneratedColumn<int>(
    'exit_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deltaBpmMeta = const VerificationMeta(
    'deltaBpm',
  );
  @override
  late final GeneratedColumn<double> deltaBpm = GeneratedColumn<double>(
    'delta_bpm',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _camelotFromMeta = const VerificationMeta(
    'camelotFrom',
  );
  @override
  late final GeneratedColumn<String> camelotFrom = GeneratedColumn<String>(
    'camelot_from',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _camelotToMeta = const VerificationMeta(
    'camelotTo',
  );
  @override
  late final GeneratedColumn<String> camelotTo = GeneratedColumn<String>(
    'camelot_to',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _compatibilityMeta = const VerificationMeta(
    'compatibility',
  );
  @override
  late final GeneratedColumn<double> compatibility = GeneratedColumn<double>(
    'compatibility',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (compatibility IS NULL OR (compatibility >= -1 AND compatibility <= 1))',
  );
  static const VerificationMeta _energyFromMeta = const VerificationMeta(
    'energyFrom',
  );
  @override
  late final GeneratedColumn<double> energyFrom = GeneratedColumn<double>(
    'energy_from',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (energy_from IS NULL OR (energy_from >= 0 AND energy_from <= 100))',
  );
  static const VerificationMeta _energyToMeta = const VerificationMeta(
    'energyTo',
  );
  @override
  late final GeneratedColumn<double> energyTo = GeneratedColumn<double>(
    'energy_to',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    $customConstraints:
        'CHECK (energy_to IS NULL OR (energy_to >= 0 AND energy_to <= 100))',
  );
  static const VerificationMeta _transitionNoteMeta = const VerificationMeta(
    'transitionNote',
  );
  @override
  late final GeneratedColumn<String> transitionNote = GeneratedColumn<String>(
    'transition_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    setId,
    trackId,
    position,
    entryMs,
    exitMs,
    deltaBpm,
    camelotFrom,
    camelotTo,
    compatibility,
    energyFrom,
    energyTo,
    transitionNote,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'set_track';
  @override
  VerificationContext validateIntegrity(
    Insertable<DJSetTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('set_id')) {
      context.handle(
        _setIdMeta,
        setId.isAcceptableOrUnknown(data['set_id']!, _setIdMeta),
      );
    } else if (isInserting) {
      context.missing(_setIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('entry_ms')) {
      context.handle(
        _entryMsMeta,
        entryMs.isAcceptableOrUnknown(data['entry_ms']!, _entryMsMeta),
      );
    }
    if (data.containsKey('exit_ms')) {
      context.handle(
        _exitMsMeta,
        exitMs.isAcceptableOrUnknown(data['exit_ms']!, _exitMsMeta),
      );
    }
    if (data.containsKey('delta_bpm')) {
      context.handle(
        _deltaBpmMeta,
        deltaBpm.isAcceptableOrUnknown(data['delta_bpm']!, _deltaBpmMeta),
      );
    }
    if (data.containsKey('camelot_from')) {
      context.handle(
        _camelotFromMeta,
        camelotFrom.isAcceptableOrUnknown(
          data['camelot_from']!,
          _camelotFromMeta,
        ),
      );
    }
    if (data.containsKey('camelot_to')) {
      context.handle(
        _camelotToMeta,
        camelotTo.isAcceptableOrUnknown(data['camelot_to']!, _camelotToMeta),
      );
    }
    if (data.containsKey('compatibility')) {
      context.handle(
        _compatibilityMeta,
        compatibility.isAcceptableOrUnknown(
          data['compatibility']!,
          _compatibilityMeta,
        ),
      );
    }
    if (data.containsKey('energy_from')) {
      context.handle(
        _energyFromMeta,
        energyFrom.isAcceptableOrUnknown(data['energy_from']!, _energyFromMeta),
      );
    }
    if (data.containsKey('energy_to')) {
      context.handle(
        _energyToMeta,
        energyTo.isAcceptableOrUnknown(data['energy_to']!, _energyToMeta),
      );
    }
    if (data.containsKey('transition_note')) {
      context.handle(
        _transitionNoteMeta,
        transitionNote.isAcceptableOrUnknown(
          data['transition_note']!,
          _transitionNoteMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {setId, trackId};
  @override
  DJSetTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DJSetTrack(
      setId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      entryMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}entry_ms'],
      )!,
      exitMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exit_ms'],
      ),
      deltaBpm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}delta_bpm'],
      ),
      camelotFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}camelot_from'],
      ),
      camelotTo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}camelot_to'],
      ),
      compatibility: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}compatibility'],
      ),
      energyFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}energy_from'],
      ),
      energyTo: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}energy_to'],
      ),
      transitionNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transition_note'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      ),
    );
  }

  @override
  $SetTracksTable createAlias(String alias) {
    return $SetTracksTable(attachedDatabase, alias);
  }
}

class DJSetTrack extends DataClass implements Insertable<DJSetTrack> {
  final String setId;
  final String trackId;
  final int position;
  final int entryMs;
  final int? exitMs;
  final double? deltaBpm;
  final String? camelotFrom;
  final String? camelotTo;
  final double? compatibility;
  final double? energyFrom;
  final double? energyTo;
  final String? transitionNote;
  final int? addedAt;
  const DJSetTrack({
    required this.setId,
    required this.trackId,
    required this.position,
    required this.entryMs,
    this.exitMs,
    this.deltaBpm,
    this.camelotFrom,
    this.camelotTo,
    this.compatibility,
    this.energyFrom,
    this.energyTo,
    this.transitionNote,
    this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['set_id'] = Variable<String>(setId);
    map['track_id'] = Variable<String>(trackId);
    map['position'] = Variable<int>(position);
    map['entry_ms'] = Variable<int>(entryMs);
    if (!nullToAbsent || exitMs != null) {
      map['exit_ms'] = Variable<int>(exitMs);
    }
    if (!nullToAbsent || deltaBpm != null) {
      map['delta_bpm'] = Variable<double>(deltaBpm);
    }
    if (!nullToAbsent || camelotFrom != null) {
      map['camelot_from'] = Variable<String>(camelotFrom);
    }
    if (!nullToAbsent || camelotTo != null) {
      map['camelot_to'] = Variable<String>(camelotTo);
    }
    if (!nullToAbsent || compatibility != null) {
      map['compatibility'] = Variable<double>(compatibility);
    }
    if (!nullToAbsent || energyFrom != null) {
      map['energy_from'] = Variable<double>(energyFrom);
    }
    if (!nullToAbsent || energyTo != null) {
      map['energy_to'] = Variable<double>(energyTo);
    }
    if (!nullToAbsent || transitionNote != null) {
      map['transition_note'] = Variable<String>(transitionNote);
    }
    if (!nullToAbsent || addedAt != null) {
      map['added_at'] = Variable<int>(addedAt);
    }
    return map;
  }

  SetTracksCompanion toCompanion(bool nullToAbsent) {
    return SetTracksCompanion(
      setId: Value(setId),
      trackId: Value(trackId),
      position: Value(position),
      entryMs: Value(entryMs),
      exitMs: exitMs == null && nullToAbsent
          ? const Value.absent()
          : Value(exitMs),
      deltaBpm: deltaBpm == null && nullToAbsent
          ? const Value.absent()
          : Value(deltaBpm),
      camelotFrom: camelotFrom == null && nullToAbsent
          ? const Value.absent()
          : Value(camelotFrom),
      camelotTo: camelotTo == null && nullToAbsent
          ? const Value.absent()
          : Value(camelotTo),
      compatibility: compatibility == null && nullToAbsent
          ? const Value.absent()
          : Value(compatibility),
      energyFrom: energyFrom == null && nullToAbsent
          ? const Value.absent()
          : Value(energyFrom),
      energyTo: energyTo == null && nullToAbsent
          ? const Value.absent()
          : Value(energyTo),
      transitionNote: transitionNote == null && nullToAbsent
          ? const Value.absent()
          : Value(transitionNote),
      addedAt: addedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(addedAt),
    );
  }

  factory DJSetTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DJSetTrack(
      setId: serializer.fromJson<String>(json['setId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      position: serializer.fromJson<int>(json['position']),
      entryMs: serializer.fromJson<int>(json['entryMs']),
      exitMs: serializer.fromJson<int?>(json['exitMs']),
      deltaBpm: serializer.fromJson<double?>(json['deltaBpm']),
      camelotFrom: serializer.fromJson<String?>(json['camelotFrom']),
      camelotTo: serializer.fromJson<String?>(json['camelotTo']),
      compatibility: serializer.fromJson<double?>(json['compatibility']),
      energyFrom: serializer.fromJson<double?>(json['energyFrom']),
      energyTo: serializer.fromJson<double?>(json['energyTo']),
      transitionNote: serializer.fromJson<String?>(json['transitionNote']),
      addedAt: serializer.fromJson<int?>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'setId': serializer.toJson<String>(setId),
      'trackId': serializer.toJson<String>(trackId),
      'position': serializer.toJson<int>(position),
      'entryMs': serializer.toJson<int>(entryMs),
      'exitMs': serializer.toJson<int?>(exitMs),
      'deltaBpm': serializer.toJson<double?>(deltaBpm),
      'camelotFrom': serializer.toJson<String?>(camelotFrom),
      'camelotTo': serializer.toJson<String?>(camelotTo),
      'compatibility': serializer.toJson<double?>(compatibility),
      'energyFrom': serializer.toJson<double?>(energyFrom),
      'energyTo': serializer.toJson<double?>(energyTo),
      'transitionNote': serializer.toJson<String?>(transitionNote),
      'addedAt': serializer.toJson<int?>(addedAt),
    };
  }

  DJSetTrack copyWith({
    String? setId,
    String? trackId,
    int? position,
    int? entryMs,
    Value<int?> exitMs = const Value.absent(),
    Value<double?> deltaBpm = const Value.absent(),
    Value<String?> camelotFrom = const Value.absent(),
    Value<String?> camelotTo = const Value.absent(),
    Value<double?> compatibility = const Value.absent(),
    Value<double?> energyFrom = const Value.absent(),
    Value<double?> energyTo = const Value.absent(),
    Value<String?> transitionNote = const Value.absent(),
    Value<int?> addedAt = const Value.absent(),
  }) => DJSetTrack(
    setId: setId ?? this.setId,
    trackId: trackId ?? this.trackId,
    position: position ?? this.position,
    entryMs: entryMs ?? this.entryMs,
    exitMs: exitMs.present ? exitMs.value : this.exitMs,
    deltaBpm: deltaBpm.present ? deltaBpm.value : this.deltaBpm,
    camelotFrom: camelotFrom.present ? camelotFrom.value : this.camelotFrom,
    camelotTo: camelotTo.present ? camelotTo.value : this.camelotTo,
    compatibility: compatibility.present
        ? compatibility.value
        : this.compatibility,
    energyFrom: energyFrom.present ? energyFrom.value : this.energyFrom,
    energyTo: energyTo.present ? energyTo.value : this.energyTo,
    transitionNote: transitionNote.present
        ? transitionNote.value
        : this.transitionNote,
    addedAt: addedAt.present ? addedAt.value : this.addedAt,
  );
  DJSetTrack copyWithCompanion(SetTracksCompanion data) {
    return DJSetTrack(
      setId: data.setId.present ? data.setId.value : this.setId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      position: data.position.present ? data.position.value : this.position,
      entryMs: data.entryMs.present ? data.entryMs.value : this.entryMs,
      exitMs: data.exitMs.present ? data.exitMs.value : this.exitMs,
      deltaBpm: data.deltaBpm.present ? data.deltaBpm.value : this.deltaBpm,
      camelotFrom: data.camelotFrom.present
          ? data.camelotFrom.value
          : this.camelotFrom,
      camelotTo: data.camelotTo.present ? data.camelotTo.value : this.camelotTo,
      compatibility: data.compatibility.present
          ? data.compatibility.value
          : this.compatibility,
      energyFrom: data.energyFrom.present
          ? data.energyFrom.value
          : this.energyFrom,
      energyTo: data.energyTo.present ? data.energyTo.value : this.energyTo,
      transitionNote: data.transitionNote.present
          ? data.transitionNote.value
          : this.transitionNote,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DJSetTrack(')
          ..write('setId: $setId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('entryMs: $entryMs, ')
          ..write('exitMs: $exitMs, ')
          ..write('deltaBpm: $deltaBpm, ')
          ..write('camelotFrom: $camelotFrom, ')
          ..write('camelotTo: $camelotTo, ')
          ..write('compatibility: $compatibility, ')
          ..write('energyFrom: $energyFrom, ')
          ..write('energyTo: $energyTo, ')
          ..write('transitionNote: $transitionNote, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    setId,
    trackId,
    position,
    entryMs,
    exitMs,
    deltaBpm,
    camelotFrom,
    camelotTo,
    compatibility,
    energyFrom,
    energyTo,
    transitionNote,
    addedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DJSetTrack &&
          other.setId == this.setId &&
          other.trackId == this.trackId &&
          other.position == this.position &&
          other.entryMs == this.entryMs &&
          other.exitMs == this.exitMs &&
          other.deltaBpm == this.deltaBpm &&
          other.camelotFrom == this.camelotFrom &&
          other.camelotTo == this.camelotTo &&
          other.compatibility == this.compatibility &&
          other.energyFrom == this.energyFrom &&
          other.energyTo == this.energyTo &&
          other.transitionNote == this.transitionNote &&
          other.addedAt == this.addedAt);
}

class SetTracksCompanion extends UpdateCompanion<DJSetTrack> {
  final Value<String> setId;
  final Value<String> trackId;
  final Value<int> position;
  final Value<int> entryMs;
  final Value<int?> exitMs;
  final Value<double?> deltaBpm;
  final Value<String?> camelotFrom;
  final Value<String?> camelotTo;
  final Value<double?> compatibility;
  final Value<double?> energyFrom;
  final Value<double?> energyTo;
  final Value<String?> transitionNote;
  final Value<int?> addedAt;
  final Value<int> rowid;
  const SetTracksCompanion({
    this.setId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.position = const Value.absent(),
    this.entryMs = const Value.absent(),
    this.exitMs = const Value.absent(),
    this.deltaBpm = const Value.absent(),
    this.camelotFrom = const Value.absent(),
    this.camelotTo = const Value.absent(),
    this.compatibility = const Value.absent(),
    this.energyFrom = const Value.absent(),
    this.energyTo = const Value.absent(),
    this.transitionNote = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetTracksCompanion.insert({
    required String setId,
    required String trackId,
    required int position,
    this.entryMs = const Value.absent(),
    this.exitMs = const Value.absent(),
    this.deltaBpm = const Value.absent(),
    this.camelotFrom = const Value.absent(),
    this.camelotTo = const Value.absent(),
    this.compatibility = const Value.absent(),
    this.energyFrom = const Value.absent(),
    this.energyTo = const Value.absent(),
    this.transitionNote = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : setId = Value(setId),
       trackId = Value(trackId),
       position = Value(position);
  static Insertable<DJSetTrack> custom({
    Expression<String>? setId,
    Expression<String>? trackId,
    Expression<int>? position,
    Expression<int>? entryMs,
    Expression<int>? exitMs,
    Expression<double>? deltaBpm,
    Expression<String>? camelotFrom,
    Expression<String>? camelotTo,
    Expression<double>? compatibility,
    Expression<double>? energyFrom,
    Expression<double>? energyTo,
    Expression<String>? transitionNote,
    Expression<int>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (setId != null) 'set_id': setId,
      if (trackId != null) 'track_id': trackId,
      if (position != null) 'position': position,
      if (entryMs != null) 'entry_ms': entryMs,
      if (exitMs != null) 'exit_ms': exitMs,
      if (deltaBpm != null) 'delta_bpm': deltaBpm,
      if (camelotFrom != null) 'camelot_from': camelotFrom,
      if (camelotTo != null) 'camelot_to': camelotTo,
      if (compatibility != null) 'compatibility': compatibility,
      if (energyFrom != null) 'energy_from': energyFrom,
      if (energyTo != null) 'energy_to': energyTo,
      if (transitionNote != null) 'transition_note': transitionNote,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetTracksCompanion copyWith({
    Value<String>? setId,
    Value<String>? trackId,
    Value<int>? position,
    Value<int>? entryMs,
    Value<int?>? exitMs,
    Value<double?>? deltaBpm,
    Value<String?>? camelotFrom,
    Value<String?>? camelotTo,
    Value<double?>? compatibility,
    Value<double?>? energyFrom,
    Value<double?>? energyTo,
    Value<String?>? transitionNote,
    Value<int?>? addedAt,
    Value<int>? rowid,
  }) {
    return SetTracksCompanion(
      setId: setId ?? this.setId,
      trackId: trackId ?? this.trackId,
      position: position ?? this.position,
      entryMs: entryMs ?? this.entryMs,
      exitMs: exitMs ?? this.exitMs,
      deltaBpm: deltaBpm ?? this.deltaBpm,
      camelotFrom: camelotFrom ?? this.camelotFrom,
      camelotTo: camelotTo ?? this.camelotTo,
      compatibility: compatibility ?? this.compatibility,
      energyFrom: energyFrom ?? this.energyFrom,
      energyTo: energyTo ?? this.energyTo,
      transitionNote: transitionNote ?? this.transitionNote,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (setId.present) {
      map['set_id'] = Variable<String>(setId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (entryMs.present) {
      map['entry_ms'] = Variable<int>(entryMs.value);
    }
    if (exitMs.present) {
      map['exit_ms'] = Variable<int>(exitMs.value);
    }
    if (deltaBpm.present) {
      map['delta_bpm'] = Variable<double>(deltaBpm.value);
    }
    if (camelotFrom.present) {
      map['camelot_from'] = Variable<String>(camelotFrom.value);
    }
    if (camelotTo.present) {
      map['camelot_to'] = Variable<String>(camelotTo.value);
    }
    if (compatibility.present) {
      map['compatibility'] = Variable<double>(compatibility.value);
    }
    if (energyFrom.present) {
      map['energy_from'] = Variable<double>(energyFrom.value);
    }
    if (energyTo.present) {
      map['energy_to'] = Variable<double>(energyTo.value);
    }
    if (transitionNote.present) {
      map['transition_note'] = Variable<String>(transitionNote.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetTracksCompanion(')
          ..write('setId: $setId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('entryMs: $entryMs, ')
          ..write('exitMs: $exitMs, ')
          ..write('deltaBpm: $deltaBpm, ')
          ..write('camelotFrom: $camelotFrom, ')
          ..write('camelotTo: $camelotTo, ')
          ..write('compatibility: $compatibility, ')
          ..write('energyFrom: $energyFrom, ')
          ..write('energyTo: $energyTo, ')
          ..write('transitionNote: $transitionNote, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MarkersTable extends Markers with TableInfo<$MarkersTable, Marker> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MarkersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _markerIdMeta = const VerificationMeta(
    'markerId',
  );
  @override
  late final GeneratedColumn<String> markerId = GeneratedColumn<String>(
    'marker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _slotMeta = const VerificationMeta('slot');
  @override
  late final GeneratedColumn<int> slot = GeneratedColumn<int>(
    'slot',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (slot IS NULL OR (slot BETWEEN 1 AND 4))',
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hotCueMeta = const VerificationMeta('hotCue');
  @override
  late final GeneratedColumn<int> hotCue = GeneratedColumn<int>(
    'hot_cue',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _assertionIdMeta = const VerificationMeta(
    'assertionId',
  );
  @override
  late final GeneratedColumn<String> assertionId = GeneratedColumn<String>(
    'assertion_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES field_assertion (assertion_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _peaksRefMeta = const VerificationMeta(
    'peaksRef',
  );
  @override
  late final GeneratedColumn<String> peaksRef = GeneratedColumn<String>(
    'peaks_ref',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    markerId,
    trackId,
    slot,
    positionMs,
    label,
    hotCue,
    color,
    origin,
    confidence,
    assertionId,
    peaksRef,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'markers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Marker> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('marker_id')) {
      context.handle(
        _markerIdMeta,
        markerId.isAcceptableOrUnknown(data['marker_id']!, _markerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_markerIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('slot')) {
      context.handle(
        _slotMeta,
        slot.isAcceptableOrUnknown(data['slot']!, _slotMeta),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMsMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('hot_cue')) {
      context.handle(
        _hotCueMeta,
        hotCue.isAcceptableOrUnknown(data['hot_cue']!, _hotCueMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('assertion_id')) {
      context.handle(
        _assertionIdMeta,
        assertionId.isAcceptableOrUnknown(
          data['assertion_id']!,
          _assertionIdMeta,
        ),
      );
    }
    if (data.containsKey('peaks_ref')) {
      context.handle(
        _peaksRefMeta,
        peaksRef.isAcceptableOrUnknown(data['peaks_ref']!, _peaksRefMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
  Set<GeneratedColumn> get $primaryKey => {markerId};
  @override
  Marker map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Marker(
      markerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}marker_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      slot: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}slot'],
      ),
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      ),
      hotCue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hot_cue'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      ),
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      ),
      assertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assertion_id'],
      ),
      peaksRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peaks_ref'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MarkersTable createAlias(String alias) {
    return $MarkersTable(attachedDatabase, alias);
  }
}

class Marker extends DataClass implements Insertable<Marker> {
  final String markerId;
  final String trackId;
  final int? slot;
  final int positionMs;
  final String? label;
  final int hotCue;
  final String? color;
  final String? origin;
  final double? confidence;
  final String? assertionId;
  final String? peaksRef;
  final int createdAt;
  final int updatedAt;
  const Marker({
    required this.markerId,
    required this.trackId,
    this.slot,
    required this.positionMs,
    this.label,
    required this.hotCue,
    this.color,
    this.origin,
    this.confidence,
    this.assertionId,
    this.peaksRef,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['marker_id'] = Variable<String>(markerId);
    map['track_id'] = Variable<String>(trackId);
    if (!nullToAbsent || slot != null) {
      map['slot'] = Variable<int>(slot);
    }
    map['position_ms'] = Variable<int>(positionMs);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    map['hot_cue'] = Variable<int>(hotCue);
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    if (!nullToAbsent || origin != null) {
      map['origin'] = Variable<String>(origin);
    }
    if (!nullToAbsent || confidence != null) {
      map['confidence'] = Variable<double>(confidence);
    }
    if (!nullToAbsent || assertionId != null) {
      map['assertion_id'] = Variable<String>(assertionId);
    }
    if (!nullToAbsent || peaksRef != null) {
      map['peaks_ref'] = Variable<String>(peaksRef);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  MarkersCompanion toCompanion(bool nullToAbsent) {
    return MarkersCompanion(
      markerId: Value(markerId),
      trackId: Value(trackId),
      slot: slot == null && nullToAbsent ? const Value.absent() : Value(slot),
      positionMs: Value(positionMs),
      label: label == null && nullToAbsent
          ? const Value.absent()
          : Value(label),
      hotCue: Value(hotCue),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      origin: origin == null && nullToAbsent
          ? const Value.absent()
          : Value(origin),
      confidence: confidence == null && nullToAbsent
          ? const Value.absent()
          : Value(confidence),
      assertionId: assertionId == null && nullToAbsent
          ? const Value.absent()
          : Value(assertionId),
      peaksRef: peaksRef == null && nullToAbsent
          ? const Value.absent()
          : Value(peaksRef),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Marker.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Marker(
      markerId: serializer.fromJson<String>(json['markerId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      slot: serializer.fromJson<int?>(json['slot']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      label: serializer.fromJson<String?>(json['label']),
      hotCue: serializer.fromJson<int>(json['hotCue']),
      color: serializer.fromJson<String?>(json['color']),
      origin: serializer.fromJson<String?>(json['origin']),
      confidence: serializer.fromJson<double?>(json['confidence']),
      assertionId: serializer.fromJson<String?>(json['assertionId']),
      peaksRef: serializer.fromJson<String?>(json['peaksRef']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'markerId': serializer.toJson<String>(markerId),
      'trackId': serializer.toJson<String>(trackId),
      'slot': serializer.toJson<int?>(slot),
      'positionMs': serializer.toJson<int>(positionMs),
      'label': serializer.toJson<String?>(label),
      'hotCue': serializer.toJson<int>(hotCue),
      'color': serializer.toJson<String?>(color),
      'origin': serializer.toJson<String?>(origin),
      'confidence': serializer.toJson<double?>(confidence),
      'assertionId': serializer.toJson<String?>(assertionId),
      'peaksRef': serializer.toJson<String?>(peaksRef),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Marker copyWith({
    String? markerId,
    String? trackId,
    Value<int?> slot = const Value.absent(),
    int? positionMs,
    Value<String?> label = const Value.absent(),
    int? hotCue,
    Value<String?> color = const Value.absent(),
    Value<String?> origin = const Value.absent(),
    Value<double?> confidence = const Value.absent(),
    Value<String?> assertionId = const Value.absent(),
    Value<String?> peaksRef = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => Marker(
    markerId: markerId ?? this.markerId,
    trackId: trackId ?? this.trackId,
    slot: slot.present ? slot.value : this.slot,
    positionMs: positionMs ?? this.positionMs,
    label: label.present ? label.value : this.label,
    hotCue: hotCue ?? this.hotCue,
    color: color.present ? color.value : this.color,
    origin: origin.present ? origin.value : this.origin,
    confidence: confidence.present ? confidence.value : this.confidence,
    assertionId: assertionId.present ? assertionId.value : this.assertionId,
    peaksRef: peaksRef.present ? peaksRef.value : this.peaksRef,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Marker copyWithCompanion(MarkersCompanion data) {
    return Marker(
      markerId: data.markerId.present ? data.markerId.value : this.markerId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      slot: data.slot.present ? data.slot.value : this.slot,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      label: data.label.present ? data.label.value : this.label,
      hotCue: data.hotCue.present ? data.hotCue.value : this.hotCue,
      color: data.color.present ? data.color.value : this.color,
      origin: data.origin.present ? data.origin.value : this.origin,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      assertionId: data.assertionId.present
          ? data.assertionId.value
          : this.assertionId,
      peaksRef: data.peaksRef.present ? data.peaksRef.value : this.peaksRef,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Marker(')
          ..write('markerId: $markerId, ')
          ..write('trackId: $trackId, ')
          ..write('slot: $slot, ')
          ..write('positionMs: $positionMs, ')
          ..write('label: $label, ')
          ..write('hotCue: $hotCue, ')
          ..write('color: $color, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('peaksRef: $peaksRef, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    markerId,
    trackId,
    slot,
    positionMs,
    label,
    hotCue,
    color,
    origin,
    confidence,
    assertionId,
    peaksRef,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Marker &&
          other.markerId == this.markerId &&
          other.trackId == this.trackId &&
          other.slot == this.slot &&
          other.positionMs == this.positionMs &&
          other.label == this.label &&
          other.hotCue == this.hotCue &&
          other.color == this.color &&
          other.origin == this.origin &&
          other.confidence == this.confidence &&
          other.assertionId == this.assertionId &&
          other.peaksRef == this.peaksRef &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class MarkersCompanion extends UpdateCompanion<Marker> {
  final Value<String> markerId;
  final Value<String> trackId;
  final Value<int?> slot;
  final Value<int> positionMs;
  final Value<String?> label;
  final Value<int> hotCue;
  final Value<String?> color;
  final Value<String?> origin;
  final Value<double?> confidence;
  final Value<String?> assertionId;
  final Value<String?> peaksRef;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const MarkersCompanion({
    this.markerId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.slot = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.label = const Value.absent(),
    this.hotCue = const Value.absent(),
    this.color = const Value.absent(),
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.assertionId = const Value.absent(),
    this.peaksRef = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MarkersCompanion.insert({
    required String markerId,
    required String trackId,
    this.slot = const Value.absent(),
    required int positionMs,
    this.label = const Value.absent(),
    this.hotCue = const Value.absent(),
    this.color = const Value.absent(),
    this.origin = const Value.absent(),
    this.confidence = const Value.absent(),
    this.assertionId = const Value.absent(),
    this.peaksRef = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : markerId = Value(markerId),
       trackId = Value(trackId),
       positionMs = Value(positionMs),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Marker> custom({
    Expression<String>? markerId,
    Expression<String>? trackId,
    Expression<int>? slot,
    Expression<int>? positionMs,
    Expression<String>? label,
    Expression<int>? hotCue,
    Expression<String>? color,
    Expression<String>? origin,
    Expression<double>? confidence,
    Expression<String>? assertionId,
    Expression<String>? peaksRef,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (markerId != null) 'marker_id': markerId,
      if (trackId != null) 'track_id': trackId,
      if (slot != null) 'slot': slot,
      if (positionMs != null) 'position_ms': positionMs,
      if (label != null) 'label': label,
      if (hotCue != null) 'hot_cue': hotCue,
      if (color != null) 'color': color,
      if (origin != null) 'origin': origin,
      if (confidence != null) 'confidence': confidence,
      if (assertionId != null) 'assertion_id': assertionId,
      if (peaksRef != null) 'peaks_ref': peaksRef,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MarkersCompanion copyWith({
    Value<String>? markerId,
    Value<String>? trackId,
    Value<int?>? slot,
    Value<int>? positionMs,
    Value<String?>? label,
    Value<int>? hotCue,
    Value<String?>? color,
    Value<String?>? origin,
    Value<double?>? confidence,
    Value<String?>? assertionId,
    Value<String?>? peaksRef,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return MarkersCompanion(
      markerId: markerId ?? this.markerId,
      trackId: trackId ?? this.trackId,
      slot: slot ?? this.slot,
      positionMs: positionMs ?? this.positionMs,
      label: label ?? this.label,
      hotCue: hotCue ?? this.hotCue,
      color: color ?? this.color,
      origin: origin ?? this.origin,
      confidence: confidence ?? this.confidence,
      assertionId: assertionId ?? this.assertionId,
      peaksRef: peaksRef ?? this.peaksRef,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (markerId.present) {
      map['marker_id'] = Variable<String>(markerId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (slot.present) {
      map['slot'] = Variable<int>(slot.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (hotCue.present) {
      map['hot_cue'] = Variable<int>(hotCue.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (assertionId.present) {
      map['assertion_id'] = Variable<String>(assertionId.value);
    }
    if (peaksRef.present) {
      map['peaks_ref'] = Variable<String>(peaksRef.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MarkersCompanion(')
          ..write('markerId: $markerId, ')
          ..write('trackId: $trackId, ')
          ..write('slot: $slot, ')
          ..write('positionMs: $positionMs, ')
          ..write('label: $label, ')
          ..write('hotCue: $hotCue, ')
          ..write('color: $color, ')
          ..write('origin: $origin, ')
          ..write('confidence: $confidence, ')
          ..write('assertionId: $assertionId, ')
          ..write('peaksRef: $peaksRef, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JobsTable extends Jobs with TableInfo<$JobsTable, Job> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (kind IN (\'import\',\'analyze\',\'id3_write\',\'sidecar_write\',\'fts_reindex\',\'smart_refresh\',\'set_export\',\'seed\'))',
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (status IN (\'queued\',\'running\',\'done\',\'failed\',\'canceled\'))',
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<double> progress = GeneratedColumn<double>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _attemptMeta = const VerificationMeta(
    'attempt',
  );
  @override
  late final GeneratedColumn<int> attempt = GeneratedColumn<int>(
    'attempt',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _maxAttemptsMeta = const VerificationMeta(
    'maxAttempts',
  );
  @override
  late final GeneratedColumn<int> maxAttempts = GeneratedColumn<int>(
    'max_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _idempotencyKeyMeta = const VerificationMeta(
    'idempotencyKey',
  );
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
    'idempotency_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<int> finishedAt = GeneratedColumn<int>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    jobId,
    kind,
    status,
    payloadJson,
    progress,
    attempt,
    maxAttempts,
    idempotencyKey,
    error,
    createdAt,
    updatedAt,
    finishedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'jobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<Job> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    }
    if (data.containsKey('attempt')) {
      context.handle(
        _attemptMeta,
        attempt.isAcceptableOrUnknown(data['attempt']!, _attemptMeta),
      );
    }
    if (data.containsKey('max_attempts')) {
      context.handle(
        _maxAttemptsMeta,
        maxAttempts.isAcceptableOrUnknown(
          data['max_attempts']!,
          _maxAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('idempotency_key')) {
      context.handle(
        _idempotencyKeyMeta,
        idempotencyKey.isAcceptableOrUnknown(
          data['idempotency_key']!,
          _idempotencyKeyMeta,
        ),
      );
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {jobId};
  @override
  Job map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Job(
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progress'],
      )!,
      attempt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt'],
      )!,
      maxAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_attempts'],
      )!,
      idempotencyKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}idempotency_key'],
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}finished_at'],
      ),
    );
  }

  @override
  $JobsTable createAlias(String alias) {
    return $JobsTable(attachedDatabase, alias);
  }
}

class Job extends DataClass implements Insertable<Job> {
  final String jobId;
  final String kind;
  final String status;
  final String? payloadJson;
  final double progress;
  final int attempt;
  final int maxAttempts;
  final String? idempotencyKey;
  final String? error;
  final int createdAt;
  final int updatedAt;
  final int? finishedAt;
  const Job({
    required this.jobId,
    required this.kind,
    required this.status,
    this.payloadJson,
    required this.progress,
    required this.attempt,
    required this.maxAttempts,
    this.idempotencyKey,
    this.error,
    required this.createdAt,
    required this.updatedAt,
    this.finishedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['job_id'] = Variable<String>(jobId);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    map['progress'] = Variable<double>(progress);
    map['attempt'] = Variable<int>(attempt);
    map['max_attempts'] = Variable<int>(maxAttempts);
    if (!nullToAbsent || idempotencyKey != null) {
      map['idempotency_key'] = Variable<String>(idempotencyKey);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<int>(finishedAt);
    }
    return map;
  }

  JobsCompanion toCompanion(bool nullToAbsent) {
    return JobsCompanion(
      jobId: Value(jobId),
      kind: Value(kind),
      status: Value(status),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
      progress: Value(progress),
      attempt: Value(attempt),
      maxAttempts: Value(maxAttempts),
      idempotencyKey: idempotencyKey == null && nullToAbsent
          ? const Value.absent()
          : Value(idempotencyKey),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
    );
  }

  factory Job.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Job(
      jobId: serializer.fromJson<String>(json['jobId']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
      progress: serializer.fromJson<double>(json['progress']),
      attempt: serializer.fromJson<int>(json['attempt']),
      maxAttempts: serializer.fromJson<int>(json['maxAttempts']),
      idempotencyKey: serializer.fromJson<String?>(json['idempotencyKey']),
      error: serializer.fromJson<String?>(json['error']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      finishedAt: serializer.fromJson<int?>(json['finishedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'jobId': serializer.toJson<String>(jobId),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'payloadJson': serializer.toJson<String?>(payloadJson),
      'progress': serializer.toJson<double>(progress),
      'attempt': serializer.toJson<int>(attempt),
      'maxAttempts': serializer.toJson<int>(maxAttempts),
      'idempotencyKey': serializer.toJson<String?>(idempotencyKey),
      'error': serializer.toJson<String?>(error),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'finishedAt': serializer.toJson<int?>(finishedAt),
    };
  }

  Job copyWith({
    String? jobId,
    String? kind,
    String? status,
    Value<String?> payloadJson = const Value.absent(),
    double? progress,
    int? attempt,
    int? maxAttempts,
    Value<String?> idempotencyKey = const Value.absent(),
    Value<String?> error = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> finishedAt = const Value.absent(),
  }) => Job(
    jobId: jobId ?? this.jobId,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
    progress: progress ?? this.progress,
    attempt: attempt ?? this.attempt,
    maxAttempts: maxAttempts ?? this.maxAttempts,
    idempotencyKey: idempotencyKey.present
        ? idempotencyKey.value
        : this.idempotencyKey,
    error: error.present ? error.value : this.error,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
  );
  Job copyWithCompanion(JobsCompanion data) {
    return Job(
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      progress: data.progress.present ? data.progress.value : this.progress,
      attempt: data.attempt.present ? data.attempt.value : this.attempt,
      maxAttempts: data.maxAttempts.present
          ? data.maxAttempts.value
          : this.maxAttempts,
      idempotencyKey: data.idempotencyKey.present
          ? data.idempotencyKey.value
          : this.idempotencyKey,
      error: data.error.present ? data.error.value : this.error,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Job(')
          ..write('jobId: $jobId, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('progress: $progress, ')
          ..write('attempt: $attempt, ')
          ..write('maxAttempts: $maxAttempts, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('finishedAt: $finishedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    jobId,
    kind,
    status,
    payloadJson,
    progress,
    attempt,
    maxAttempts,
    idempotencyKey,
    error,
    createdAt,
    updatedAt,
    finishedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Job &&
          other.jobId == this.jobId &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.payloadJson == this.payloadJson &&
          other.progress == this.progress &&
          other.attempt == this.attempt &&
          other.maxAttempts == this.maxAttempts &&
          other.idempotencyKey == this.idempotencyKey &&
          other.error == this.error &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.finishedAt == this.finishedAt);
}

class JobsCompanion extends UpdateCompanion<Job> {
  final Value<String> jobId;
  final Value<String> kind;
  final Value<String> status;
  final Value<String?> payloadJson;
  final Value<double> progress;
  final Value<int> attempt;
  final Value<int> maxAttempts;
  final Value<String?> idempotencyKey;
  final Value<String?> error;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> finishedAt;
  final Value<int> rowid;
  const JobsCompanion({
    this.jobId = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.progress = const Value.absent(),
    this.attempt = const Value.absent(),
    this.maxAttempts = const Value.absent(),
    this.idempotencyKey = const Value.absent(),
    this.error = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JobsCompanion.insert({
    required String jobId,
    required String kind,
    required String status,
    this.payloadJson = const Value.absent(),
    this.progress = const Value.absent(),
    this.attempt = const Value.absent(),
    this.maxAttempts = const Value.absent(),
    this.idempotencyKey = const Value.absent(),
    this.error = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.finishedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : jobId = Value(jobId),
       kind = Value(kind),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Job> custom({
    Expression<String>? jobId,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? payloadJson,
    Expression<double>? progress,
    Expression<int>? attempt,
    Expression<int>? maxAttempts,
    Expression<String>? idempotencyKey,
    Expression<String>? error,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? finishedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (jobId != null) 'job_id': jobId,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (progress != null) 'progress': progress,
      if (attempt != null) 'attempt': attempt,
      if (maxAttempts != null) 'max_attempts': maxAttempts,
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (error != null) 'error': error,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JobsCompanion copyWith({
    Value<String>? jobId,
    Value<String>? kind,
    Value<String>? status,
    Value<String?>? payloadJson,
    Value<double>? progress,
    Value<int>? attempt,
    Value<int>? maxAttempts,
    Value<String?>? idempotencyKey,
    Value<String?>? error,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? finishedAt,
    Value<int>? rowid,
  }) {
    return JobsCompanion(
      jobId: jobId ?? this.jobId,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      payloadJson: payloadJson ?? this.payloadJson,
      progress: progress ?? this.progress,
      attempt: attempt ?? this.attempt,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      error: error ?? this.error,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (progress.present) {
      map['progress'] = Variable<double>(progress.value);
    }
    if (attempt.present) {
      map['attempt'] = Variable<int>(attempt.value);
    }
    if (maxAttempts.present) {
      map['max_attempts'] = Variable<int>(maxAttempts.value);
    }
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<int>(finishedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobsCompanion(')
          ..write('jobId: $jobId, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('progress: $progress, ')
          ..write('attempt: $attempt, ')
          ..write('maxAttempts: $maxAttempts, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('error: $error, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $JobEventTable extends JobEvent
    with TableInfo<$JobEventTable, JobEventData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JobEventTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES jobs (job_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<String> level = GeneratedColumn<String>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    jobId,
    level,
    message,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'job_event';
  @override
  VerificationContext validateIntegrity(
    Insertable<JobEventData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    } else if (isInserting) {
      context.missing(_levelMeta);
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    } else if (isInserting) {
      context.missing(_messageMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  JobEventData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JobEventData(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level'],
      )!,
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $JobEventTable createAlias(String alias) {
    return $JobEventTable(attachedDatabase, alias);
  }
}

class JobEventData extends DataClass implements Insertable<JobEventData> {
  final String eventId;
  final String jobId;
  final String level;
  final String message;
  final int createdAt;
  const JobEventData({
    required this.eventId,
    required this.jobId,
    required this.level,
    required this.message,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['job_id'] = Variable<String>(jobId);
    map['level'] = Variable<String>(level);
    map['message'] = Variable<String>(message);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  JobEventCompanion toCompanion(bool nullToAbsent) {
    return JobEventCompanion(
      eventId: Value(eventId),
      jobId: Value(jobId),
      level: Value(level),
      message: Value(message),
      createdAt: Value(createdAt),
    );
  }

  factory JobEventData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JobEventData(
      eventId: serializer.fromJson<String>(json['eventId']),
      jobId: serializer.fromJson<String>(json['jobId']),
      level: serializer.fromJson<String>(json['level']),
      message: serializer.fromJson<String>(json['message']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'jobId': serializer.toJson<String>(jobId),
      'level': serializer.toJson<String>(level),
      'message': serializer.toJson<String>(message),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  JobEventData copyWith({
    String? eventId,
    String? jobId,
    String? level,
    String? message,
    int? createdAt,
  }) => JobEventData(
    eventId: eventId ?? this.eventId,
    jobId: jobId ?? this.jobId,
    level: level ?? this.level,
    message: message ?? this.message,
    createdAt: createdAt ?? this.createdAt,
  );
  JobEventData copyWithCompanion(JobEventCompanion data) {
    return JobEventData(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      level: data.level.present ? data.level.value : this.level,
      message: data.message.present ? data.message.value : this.message,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JobEventData(')
          ..write('eventId: $eventId, ')
          ..write('jobId: $jobId, ')
          ..write('level: $level, ')
          ..write('message: $message, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(eventId, jobId, level, message, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JobEventData &&
          other.eventId == this.eventId &&
          other.jobId == this.jobId &&
          other.level == this.level &&
          other.message == this.message &&
          other.createdAt == this.createdAt);
}

class JobEventCompanion extends UpdateCompanion<JobEventData> {
  final Value<String> eventId;
  final Value<String> jobId;
  final Value<String> level;
  final Value<String> message;
  final Value<int> createdAt;
  final Value<int> rowid;
  const JobEventCompanion({
    this.eventId = const Value.absent(),
    this.jobId = const Value.absent(),
    this.level = const Value.absent(),
    this.message = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  JobEventCompanion.insert({
    required String eventId,
    required String jobId,
    required String level,
    required String message,
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       jobId = Value(jobId),
       level = Value(level),
       message = Value(message),
       createdAt = Value(createdAt);
  static Insertable<JobEventData> custom({
    Expression<String>? eventId,
    Expression<String>? jobId,
    Expression<String>? level,
    Expression<String>? message,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (jobId != null) 'job_id': jobId,
      if (level != null) 'level': level,
      if (message != null) 'message': message,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  JobEventCompanion copyWith({
    Value<String>? eventId,
    Value<String>? jobId,
    Value<String>? level,
    Value<String>? message,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return JobEventCompanion(
      eventId: eventId ?? this.eventId,
      jobId: jobId ?? this.jobId,
      level: level ?? this.level,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (level.present) {
      map['level'] = Variable<String>(level.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JobEventCompanion(')
          ..write('eventId: $eventId, ')
          ..write('jobId: $jobId, ')
          ..write('level: $level, ')
          ..write('message: $message, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CoverCacheTable extends CoverCache
    with TableInfo<$CoverCacheTable, CoverCacheData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CoverCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pathRelMeta = const VerificationMeta(
    'pathRel',
  );
  @override
  late final GeneratedColumn<String> pathRel = GeneratedColumn<String>(
    'path_rel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (length(sha256) = 64)',
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (source IN (\'mp3_embedded\',\'file\',\'generated\',\'placeholder\'))',
  );
  static const VerificationMeta _mimeMeta = const VerificationMeta('mime');
  @override
  late final GeneratedColumn<String> mime = GeneratedColumn<String>(
    'mime',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dominantColorMeta = const VerificationMeta(
    'dominantColor',
  );
  @override
  late final GeneratedColumn<int> dominantColor = GeneratedColumn<int>(
    'dominant_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _observedAtMeta = const VerificationMeta(
    'observedAt',
  );
  @override
  late final GeneratedColumn<int> observedAt = GeneratedColumn<int>(
    'observed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    pathRel,
    sha256,
    source,
    mime,
    width,
    height,
    dominantColor,
    bytes,
    observedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cover_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<CoverCacheData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('path_rel')) {
      context.handle(
        _pathRelMeta,
        pathRel.isAcceptableOrUnknown(data['path_rel']!, _pathRelMeta),
      );
    } else if (isInserting) {
      context.missing(_pathRelMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('mime')) {
      context.handle(
        _mimeMeta,
        mime.isAcceptableOrUnknown(data['mime']!, _mimeMeta),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('dominant_color')) {
      context.handle(
        _dominantColorMeta,
        dominantColor.isAcceptableOrUnknown(
          data['dominant_color']!,
          _dominantColorMeta,
        ),
      );
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    }
    if (data.containsKey('observed_at')) {
      context.handle(
        _observedAtMeta,
        observedAt.isAcceptableOrUnknown(data['observed_at']!, _observedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_observedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  CoverCacheData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CoverCacheData(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      pathRel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path_rel'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      mime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime'],
      ),
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      dominantColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dominant_color'],
      ),
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      ),
      observedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}observed_at'],
      )!,
    );
  }

  @override
  $CoverCacheTable createAlias(String alias) {
    return $CoverCacheTable(attachedDatabase, alias);
  }
}

class CoverCacheData extends DataClass implements Insertable<CoverCacheData> {
  final String trackId;
  final String pathRel;
  final String sha256;
  final String source;
  final String? mime;
  final int? width;
  final int? height;
  final int? dominantColor;
  final Uint8List? bytes;
  final int observedAt;
  const CoverCacheData({
    required this.trackId,
    required this.pathRel,
    required this.sha256,
    required this.source,
    this.mime,
    this.width,
    this.height,
    this.dominantColor,
    this.bytes,
    required this.observedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['path_rel'] = Variable<String>(pathRel);
    map['sha256'] = Variable<String>(sha256);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || mime != null) {
      map['mime'] = Variable<String>(mime);
    }
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    if (!nullToAbsent || dominantColor != null) {
      map['dominant_color'] = Variable<int>(dominantColor);
    }
    if (!nullToAbsent || bytes != null) {
      map['bytes'] = Variable<Uint8List>(bytes);
    }
    map['observed_at'] = Variable<int>(observedAt);
    return map;
  }

  CoverCacheCompanion toCompanion(bool nullToAbsent) {
    return CoverCacheCompanion(
      trackId: Value(trackId),
      pathRel: Value(pathRel),
      sha256: Value(sha256),
      source: Value(source),
      mime: mime == null && nullToAbsent ? const Value.absent() : Value(mime),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      dominantColor: dominantColor == null && nullToAbsent
          ? const Value.absent()
          : Value(dominantColor),
      bytes: bytes == null && nullToAbsent
          ? const Value.absent()
          : Value(bytes),
      observedAt: Value(observedAt),
    );
  }

  factory CoverCacheData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CoverCacheData(
      trackId: serializer.fromJson<String>(json['trackId']),
      pathRel: serializer.fromJson<String>(json['pathRel']),
      sha256: serializer.fromJson<String>(json['sha256']),
      source: serializer.fromJson<String>(json['source']),
      mime: serializer.fromJson<String?>(json['mime']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      dominantColor: serializer.fromJson<int?>(json['dominantColor']),
      bytes: serializer.fromJson<Uint8List?>(json['bytes']),
      observedAt: serializer.fromJson<int>(json['observedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'pathRel': serializer.toJson<String>(pathRel),
      'sha256': serializer.toJson<String>(sha256),
      'source': serializer.toJson<String>(source),
      'mime': serializer.toJson<String?>(mime),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'dominantColor': serializer.toJson<int?>(dominantColor),
      'bytes': serializer.toJson<Uint8List?>(bytes),
      'observedAt': serializer.toJson<int>(observedAt),
    };
  }

  CoverCacheData copyWith({
    String? trackId,
    String? pathRel,
    String? sha256,
    String? source,
    Value<String?> mime = const Value.absent(),
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    Value<int?> dominantColor = const Value.absent(),
    Value<Uint8List?> bytes = const Value.absent(),
    int? observedAt,
  }) => CoverCacheData(
    trackId: trackId ?? this.trackId,
    pathRel: pathRel ?? this.pathRel,
    sha256: sha256 ?? this.sha256,
    source: source ?? this.source,
    mime: mime.present ? mime.value : this.mime,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    dominantColor: dominantColor.present
        ? dominantColor.value
        : this.dominantColor,
    bytes: bytes.present ? bytes.value : this.bytes,
    observedAt: observedAt ?? this.observedAt,
  );
  CoverCacheData copyWithCompanion(CoverCacheCompanion data) {
    return CoverCacheData(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      pathRel: data.pathRel.present ? data.pathRel.value : this.pathRel,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      source: data.source.present ? data.source.value : this.source,
      mime: data.mime.present ? data.mime.value : this.mime,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      dominantColor: data.dominantColor.present
          ? data.dominantColor.value
          : this.dominantColor,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      observedAt: data.observedAt.present
          ? data.observedAt.value
          : this.observedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CoverCacheData(')
          ..write('trackId: $trackId, ')
          ..write('pathRel: $pathRel, ')
          ..write('sha256: $sha256, ')
          ..write('source: $source, ')
          ..write('mime: $mime, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('dominantColor: $dominantColor, ')
          ..write('bytes: $bytes, ')
          ..write('observedAt: $observedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    pathRel,
    sha256,
    source,
    mime,
    width,
    height,
    dominantColor,
    $driftBlobEquality.hash(bytes),
    observedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CoverCacheData &&
          other.trackId == this.trackId &&
          other.pathRel == this.pathRel &&
          other.sha256 == this.sha256 &&
          other.source == this.source &&
          other.mime == this.mime &&
          other.width == this.width &&
          other.height == this.height &&
          other.dominantColor == this.dominantColor &&
          $driftBlobEquality.equals(other.bytes, this.bytes) &&
          other.observedAt == this.observedAt);
}

class CoverCacheCompanion extends UpdateCompanion<CoverCacheData> {
  final Value<String> trackId;
  final Value<String> pathRel;
  final Value<String> sha256;
  final Value<String> source;
  final Value<String?> mime;
  final Value<int?> width;
  final Value<int?> height;
  final Value<int?> dominantColor;
  final Value<Uint8List?> bytes;
  final Value<int> observedAt;
  final Value<int> rowid;
  const CoverCacheCompanion({
    this.trackId = const Value.absent(),
    this.pathRel = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.source = const Value.absent(),
    this.mime = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.dominantColor = const Value.absent(),
    this.bytes = const Value.absent(),
    this.observedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CoverCacheCompanion.insert({
    required String trackId,
    required String pathRel,
    required String sha256,
    required String source,
    this.mime = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.dominantColor = const Value.absent(),
    this.bytes = const Value.absent(),
    required int observedAt,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       pathRel = Value(pathRel),
       sha256 = Value(sha256),
       source = Value(source),
       observedAt = Value(observedAt);
  static Insertable<CoverCacheData> custom({
    Expression<String>? trackId,
    Expression<String>? pathRel,
    Expression<String>? sha256,
    Expression<String>? source,
    Expression<String>? mime,
    Expression<int>? width,
    Expression<int>? height,
    Expression<int>? dominantColor,
    Expression<Uint8List>? bytes,
    Expression<int>? observedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (pathRel != null) 'path_rel': pathRel,
      if (sha256 != null) 'sha256': sha256,
      if (source != null) 'source': source,
      if (mime != null) 'mime': mime,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (dominantColor != null) 'dominant_color': dominantColor,
      if (bytes != null) 'bytes': bytes,
      if (observedAt != null) 'observed_at': observedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CoverCacheCompanion copyWith({
    Value<String>? trackId,
    Value<String>? pathRel,
    Value<String>? sha256,
    Value<String>? source,
    Value<String?>? mime,
    Value<int?>? width,
    Value<int?>? height,
    Value<int?>? dominantColor,
    Value<Uint8List?>? bytes,
    Value<int>? observedAt,
    Value<int>? rowid,
  }) {
    return CoverCacheCompanion(
      trackId: trackId ?? this.trackId,
      pathRel: pathRel ?? this.pathRel,
      sha256: sha256 ?? this.sha256,
      source: source ?? this.source,
      mime: mime ?? this.mime,
      width: width ?? this.width,
      height: height ?? this.height,
      dominantColor: dominantColor ?? this.dominantColor,
      bytes: bytes ?? this.bytes,
      observedAt: observedAt ?? this.observedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (pathRel.present) {
      map['path_rel'] = Variable<String>(pathRel.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (mime.present) {
      map['mime'] = Variable<String>(mime.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (dominantColor.present) {
      map['dominant_color'] = Variable<int>(dominantColor.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (observedAt.present) {
      map['observed_at'] = Variable<int>(observedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CoverCacheCompanion(')
          ..write('trackId: $trackId, ')
          ..write('pathRel: $pathRel, ')
          ..write('sha256: $sha256, ')
          ..write('source: $source, ')
          ..write('mime: $mime, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('dominantColor: $dominantColor, ')
          ..write('bytes: $bytes, ')
          ..write('observedAt: $observedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CompletenessConfigTable extends CompletenessConfig
    with TableInfo<$CompletenessConfigTable, CompletenessConfigData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CompletenessConfigTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<int> weight = GeneratedColumn<int>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _requiredMeta = const VerificationMeta(
    'required',
  );
  @override
  late final GeneratedColumn<int> required = GeneratedColumn<int>(
    'required',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [field, weight, required];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'completeness_config';
  @override
  VerificationContext validateIntegrity(
    Insertable<CompletenessConfigData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
      );
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('required')) {
      context.handle(
        _requiredMeta,
        required.isAcceptableOrUnknown(data['required']!, _requiredMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {field};
  @override
  CompletenessConfigData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CompletenessConfigData(
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight'],
      )!,
      required: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}required'],
      )!,
    );
  }

  @override
  $CompletenessConfigTable createAlias(String alias) {
    return $CompletenessConfigTable(attachedDatabase, alias);
  }
}

class CompletenessConfigData extends DataClass
    implements Insertable<CompletenessConfigData> {
  final String field;
  final int weight;
  final int required;
  const CompletenessConfigData({
    required this.field,
    required this.weight,
    required this.required,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['field'] = Variable<String>(field);
    map['weight'] = Variable<int>(weight);
    map['required'] = Variable<int>(required);
    return map;
  }

  CompletenessConfigCompanion toCompanion(bool nullToAbsent) {
    return CompletenessConfigCompanion(
      field: Value(field),
      weight: Value(weight),
      required: Value(required),
    );
  }

  factory CompletenessConfigData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CompletenessConfigData(
      field: serializer.fromJson<String>(json['field']),
      weight: serializer.fromJson<int>(json['weight']),
      required: serializer.fromJson<int>(json['required']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'field': serializer.toJson<String>(field),
      'weight': serializer.toJson<int>(weight),
      'required': serializer.toJson<int>(required),
    };
  }

  CompletenessConfigData copyWith({
    String? field,
    int? weight,
    int? required,
  }) => CompletenessConfigData(
    field: field ?? this.field,
    weight: weight ?? this.weight,
    required: required ?? this.required,
  );
  CompletenessConfigData copyWithCompanion(CompletenessConfigCompanion data) {
    return CompletenessConfigData(
      field: data.field.present ? data.field.value : this.field,
      weight: data.weight.present ? data.weight.value : this.weight,
      required: data.required.present ? data.required.value : this.required,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CompletenessConfigData(')
          ..write('field: $field, ')
          ..write('weight: $weight, ')
          ..write('required: $required')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(field, weight, required);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CompletenessConfigData &&
          other.field == this.field &&
          other.weight == this.weight &&
          other.required == this.required);
}

class CompletenessConfigCompanion
    extends UpdateCompanion<CompletenessConfigData> {
  final Value<String> field;
  final Value<int> weight;
  final Value<int> required;
  final Value<int> rowid;
  const CompletenessConfigCompanion({
    this.field = const Value.absent(),
    this.weight = const Value.absent(),
    this.required = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CompletenessConfigCompanion.insert({
    required String field,
    required int weight,
    this.required = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : field = Value(field),
       weight = Value(weight);
  static Insertable<CompletenessConfigData> custom({
    Expression<String>? field,
    Expression<int>? weight,
    Expression<int>? required,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (field != null) 'field': field,
      if (weight != null) 'weight': weight,
      if (required != null) 'required': required,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CompletenessConfigCompanion copyWith({
    Value<String>? field,
    Value<int>? weight,
    Value<int>? required,
    Value<int>? rowid,
  }) {
    return CompletenessConfigCompanion(
      field: field ?? this.field,
      weight: weight ?? this.weight,
      required: required ?? this.required,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (weight.present) {
      map['weight'] = Variable<int>(weight.value);
    }
    if (required.present) {
      map['required'] = Variable<int>(required.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CompletenessConfigCompanion(')
          ..write('field: $field, ')
          ..write('weight: $weight, ')
          ..write('required: $required, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadedFileTable extends DownloadedFile
    with TableInfo<$DownloadedFileTable, DownloadedFileData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadedFileTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pathRelMeta = const VerificationMeta(
    'pathRel',
  );
  @override
  late final GeneratedColumn<String> pathRel = GeneratedColumn<String>(
    'path_rel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'CHECK (sha256 IS NULL OR length(sha256) = 64)',
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('mp3'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT \'present\' CHECK (status IN (\'present\',\'absent\',\'stale\'))',
    defaultValue: const CustomExpression('\'present\''),
  );
  static const VerificationMeta _validatedAtMeta = const VerificationMeta(
    'validatedAt',
  );
  @override
  late final GeneratedColumn<int> validatedAt = GeneratedColumn<int>(
    'validated_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    pathRel,
    sha256,
    size,
    kind,
    status,
    validatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloaded_file';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadedFileData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('path_rel')) {
      context.handle(
        _pathRelMeta,
        pathRel.isAcceptableOrUnknown(data['path_rel']!, _pathRelMeta),
      );
    } else if (isInserting) {
      context.missing(_pathRelMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('validated_at')) {
      context.handle(
        _validatedAtMeta,
        validatedAt.isAcceptableOrUnknown(
          data['validated_at']!,
          _validatedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  DownloadedFileData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadedFileData(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      pathRel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path_rel'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      validatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}validated_at'],
      ),
    );
  }

  @override
  $DownloadedFileTable createAlias(String alias) {
    return $DownloadedFileTable(attachedDatabase, alias);
  }
}

class DownloadedFileData extends DataClass
    implements Insertable<DownloadedFileData> {
  final String trackId;
  final String pathRel;
  final String? sha256;
  final int size;
  final String kind;
  final String status;
  final int? validatedAt;
  const DownloadedFileData({
    required this.trackId,
    required this.pathRel,
    this.sha256,
    required this.size,
    required this.kind,
    required this.status,
    this.validatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['path_rel'] = Variable<String>(pathRel);
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    map['size'] = Variable<int>(size);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || validatedAt != null) {
      map['validated_at'] = Variable<int>(validatedAt);
    }
    return map;
  }

  DownloadedFileCompanion toCompanion(bool nullToAbsent) {
    return DownloadedFileCompanion(
      trackId: Value(trackId),
      pathRel: Value(pathRel),
      sha256: sha256 == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256),
      size: Value(size),
      kind: Value(kind),
      status: Value(status),
      validatedAt: validatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(validatedAt),
    );
  }

  factory DownloadedFileData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadedFileData(
      trackId: serializer.fromJson<String>(json['trackId']),
      pathRel: serializer.fromJson<String>(json['pathRel']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      size: serializer.fromJson<int>(json['size']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      validatedAt: serializer.fromJson<int?>(json['validatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'pathRel': serializer.toJson<String>(pathRel),
      'sha256': serializer.toJson<String?>(sha256),
      'size': serializer.toJson<int>(size),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'validatedAt': serializer.toJson<int?>(validatedAt),
    };
  }

  DownloadedFileData copyWith({
    String? trackId,
    String? pathRel,
    Value<String?> sha256 = const Value.absent(),
    int? size,
    String? kind,
    String? status,
    Value<int?> validatedAt = const Value.absent(),
  }) => DownloadedFileData(
    trackId: trackId ?? this.trackId,
    pathRel: pathRel ?? this.pathRel,
    sha256: sha256.present ? sha256.value : this.sha256,
    size: size ?? this.size,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    validatedAt: validatedAt.present ? validatedAt.value : this.validatedAt,
  );
  DownloadedFileData copyWithCompanion(DownloadedFileCompanion data) {
    return DownloadedFileData(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      pathRel: data.pathRel.present ? data.pathRel.value : this.pathRel,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      size: data.size.present ? data.size.value : this.size,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      validatedAt: data.validatedAt.present
          ? data.validatedAt.value
          : this.validatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedFileData(')
          ..write('trackId: $trackId, ')
          ..write('pathRel: $pathRel, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('validatedAt: $validatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(trackId, pathRel, sha256, size, kind, status, validatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadedFileData &&
          other.trackId == this.trackId &&
          other.pathRel == this.pathRel &&
          other.sha256 == this.sha256 &&
          other.size == this.size &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.validatedAt == this.validatedAt);
}

class DownloadedFileCompanion extends UpdateCompanion<DownloadedFileData> {
  final Value<String> trackId;
  final Value<String> pathRel;
  final Value<String?> sha256;
  final Value<int> size;
  final Value<String> kind;
  final Value<String> status;
  final Value<int?> validatedAt;
  final Value<int> rowid;
  const DownloadedFileCompanion({
    this.trackId = const Value.absent(),
    this.pathRel = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.size = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.validatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadedFileCompanion.insert({
    required String trackId,
    required String pathRel,
    this.sha256 = const Value.absent(),
    required int size,
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.validatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       pathRel = Value(pathRel),
       size = Value(size);
  static Insertable<DownloadedFileData> custom({
    Expression<String>? trackId,
    Expression<String>? pathRel,
    Expression<String>? sha256,
    Expression<int>? size,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<int>? validatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (pathRel != null) 'path_rel': pathRel,
      if (sha256 != null) 'sha256': sha256,
      if (size != null) 'size': size,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (validatedAt != null) 'validated_at': validatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadedFileCompanion copyWith({
    Value<String>? trackId,
    Value<String>? pathRel,
    Value<String?>? sha256,
    Value<int>? size,
    Value<String>? kind,
    Value<String>? status,
    Value<int?>? validatedAt,
    Value<int>? rowid,
  }) {
    return DownloadedFileCompanion(
      trackId: trackId ?? this.trackId,
      pathRel: pathRel ?? this.pathRel,
      sha256: sha256 ?? this.sha256,
      size: size ?? this.size,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      validatedAt: validatedAt ?? this.validatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (pathRel.present) {
      map['path_rel'] = Variable<String>(pathRel.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (validatedAt.present) {
      map['validated_at'] = Variable<int>(validatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedFileCompanion(')
          ..write('trackId: $trackId, ')
          ..write('pathRel: $pathRel, ')
          ..write('sha256: $sha256, ')
          ..write('size: $size, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('validatedAt: $validatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UndoLogTable extends UndoLog with TableInfo<$UndoLogTable, UndoLogData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UndoLogTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldMeta = const VerificationMeta('field');
  @override
  late final GeneratedColumn<String> field = GeneratedColumn<String>(
    'field',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _previousAssertionIdMeta =
      const VerificationMeta('previousAssertionId');
  @override
  late final GeneratedColumn<String> previousAssertionId =
      GeneratedColumn<String>(
        'previous_assertion_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _previousValueJsonMeta = const VerificationMeta(
    'previousValueJson',
  );
  @override
  late final GeneratedColumn<String> previousValueJson =
      GeneratedColumn<String>(
        'previous_value_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _previousOriginMeta = const VerificationMeta(
    'previousOrigin',
  );
  @override
  late final GeneratedColumn<String> previousOrigin = GeneratedColumn<String>(
    'previous_origin',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _previousConfidenceMeta =
      const VerificationMeta('previousConfidence');
  @override
  late final GeneratedColumn<double> previousConfidence =
      GeneratedColumn<double>(
        'previous_confidence',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _newAssertionIdMeta = const VerificationMeta(
    'newAssertionId',
  );
  @override
  late final GeneratedColumn<String> newAssertionId = GeneratedColumn<String>(
    'new_assertion_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    batchId,
    seq,
    trackId,
    field,
    previousAssertionId,
    previousValueJson,
    previousOrigin,
    previousConfidence,
    newAssertionId,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'undo_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<UndoLogData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('field')) {
      context.handle(
        _fieldMeta,
        field.isAcceptableOrUnknown(data['field']!, _fieldMeta),
      );
    } else if (isInserting) {
      context.missing(_fieldMeta);
    }
    if (data.containsKey('previous_assertion_id')) {
      context.handle(
        _previousAssertionIdMeta,
        previousAssertionId.isAcceptableOrUnknown(
          data['previous_assertion_id']!,
          _previousAssertionIdMeta,
        ),
      );
    }
    if (data.containsKey('previous_value_json')) {
      context.handle(
        _previousValueJsonMeta,
        previousValueJson.isAcceptableOrUnknown(
          data['previous_value_json']!,
          _previousValueJsonMeta,
        ),
      );
    }
    if (data.containsKey('previous_origin')) {
      context.handle(
        _previousOriginMeta,
        previousOrigin.isAcceptableOrUnknown(
          data['previous_origin']!,
          _previousOriginMeta,
        ),
      );
    }
    if (data.containsKey('previous_confidence')) {
      context.handle(
        _previousConfidenceMeta,
        previousConfidence.isAcceptableOrUnknown(
          data['previous_confidence']!,
          _previousConfidenceMeta,
        ),
      );
    }
    if (data.containsKey('new_assertion_id')) {
      context.handle(
        _newAssertionIdMeta,
        newAssertionId.isAcceptableOrUnknown(
          data['new_assertion_id']!,
          _newAssertionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_newAssertionIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UndoLogData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UndoLogData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      field: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field'],
      )!,
      previousAssertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_assertion_id'],
      ),
      previousValueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_value_json'],
      ),
      previousOrigin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_origin'],
      ),
      previousConfidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}previous_confidence'],
      ),
      newAssertionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}new_assertion_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $UndoLogTable createAlias(String alias) {
    return $UndoLogTable(attachedDatabase, alias);
  }
}

class UndoLogData extends DataClass implements Insertable<UndoLogData> {
  final int id;
  final String batchId;
  final int seq;
  final String trackId;
  final String field;
  final String? previousAssertionId;
  final String? previousValueJson;
  final String? previousOrigin;
  final double? previousConfidence;
  final String newAssertionId;
  final int createdAt;
  const UndoLogData({
    required this.id,
    required this.batchId,
    required this.seq,
    required this.trackId,
    required this.field,
    this.previousAssertionId,
    this.previousValueJson,
    this.previousOrigin,
    this.previousConfidence,
    required this.newAssertionId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['batch_id'] = Variable<String>(batchId);
    map['seq'] = Variable<int>(seq);
    map['track_id'] = Variable<String>(trackId);
    map['field'] = Variable<String>(field);
    if (!nullToAbsent || previousAssertionId != null) {
      map['previous_assertion_id'] = Variable<String>(previousAssertionId);
    }
    if (!nullToAbsent || previousValueJson != null) {
      map['previous_value_json'] = Variable<String>(previousValueJson);
    }
    if (!nullToAbsent || previousOrigin != null) {
      map['previous_origin'] = Variable<String>(previousOrigin);
    }
    if (!nullToAbsent || previousConfidence != null) {
      map['previous_confidence'] = Variable<double>(previousConfidence);
    }
    map['new_assertion_id'] = Variable<String>(newAssertionId);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  UndoLogCompanion toCompanion(bool nullToAbsent) {
    return UndoLogCompanion(
      id: Value(id),
      batchId: Value(batchId),
      seq: Value(seq),
      trackId: Value(trackId),
      field: Value(field),
      previousAssertionId: previousAssertionId == null && nullToAbsent
          ? const Value.absent()
          : Value(previousAssertionId),
      previousValueJson: previousValueJson == null && nullToAbsent
          ? const Value.absent()
          : Value(previousValueJson),
      previousOrigin: previousOrigin == null && nullToAbsent
          ? const Value.absent()
          : Value(previousOrigin),
      previousConfidence: previousConfidence == null && nullToAbsent
          ? const Value.absent()
          : Value(previousConfidence),
      newAssertionId: Value(newAssertionId),
      createdAt: Value(createdAt),
    );
  }

  factory UndoLogData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UndoLogData(
      id: serializer.fromJson<int>(json['id']),
      batchId: serializer.fromJson<String>(json['batchId']),
      seq: serializer.fromJson<int>(json['seq']),
      trackId: serializer.fromJson<String>(json['trackId']),
      field: serializer.fromJson<String>(json['field']),
      previousAssertionId: serializer.fromJson<String?>(
        json['previousAssertionId'],
      ),
      previousValueJson: serializer.fromJson<String?>(
        json['previousValueJson'],
      ),
      previousOrigin: serializer.fromJson<String?>(json['previousOrigin']),
      previousConfidence: serializer.fromJson<double?>(
        json['previousConfidence'],
      ),
      newAssertionId: serializer.fromJson<String>(json['newAssertionId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'batchId': serializer.toJson<String>(batchId),
      'seq': serializer.toJson<int>(seq),
      'trackId': serializer.toJson<String>(trackId),
      'field': serializer.toJson<String>(field),
      'previousAssertionId': serializer.toJson<String?>(previousAssertionId),
      'previousValueJson': serializer.toJson<String?>(previousValueJson),
      'previousOrigin': serializer.toJson<String?>(previousOrigin),
      'previousConfidence': serializer.toJson<double?>(previousConfidence),
      'newAssertionId': serializer.toJson<String>(newAssertionId),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  UndoLogData copyWith({
    int? id,
    String? batchId,
    int? seq,
    String? trackId,
    String? field,
    Value<String?> previousAssertionId = const Value.absent(),
    Value<String?> previousValueJson = const Value.absent(),
    Value<String?> previousOrigin = const Value.absent(),
    Value<double?> previousConfidence = const Value.absent(),
    String? newAssertionId,
    int? createdAt,
  }) => UndoLogData(
    id: id ?? this.id,
    batchId: batchId ?? this.batchId,
    seq: seq ?? this.seq,
    trackId: trackId ?? this.trackId,
    field: field ?? this.field,
    previousAssertionId: previousAssertionId.present
        ? previousAssertionId.value
        : this.previousAssertionId,
    previousValueJson: previousValueJson.present
        ? previousValueJson.value
        : this.previousValueJson,
    previousOrigin: previousOrigin.present
        ? previousOrigin.value
        : this.previousOrigin,
    previousConfidence: previousConfidence.present
        ? previousConfidence.value
        : this.previousConfidence,
    newAssertionId: newAssertionId ?? this.newAssertionId,
    createdAt: createdAt ?? this.createdAt,
  );
  UndoLogData copyWithCompanion(UndoLogCompanion data) {
    return UndoLogData(
      id: data.id.present ? data.id.value : this.id,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      seq: data.seq.present ? data.seq.value : this.seq,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      field: data.field.present ? data.field.value : this.field,
      previousAssertionId: data.previousAssertionId.present
          ? data.previousAssertionId.value
          : this.previousAssertionId,
      previousValueJson: data.previousValueJson.present
          ? data.previousValueJson.value
          : this.previousValueJson,
      previousOrigin: data.previousOrigin.present
          ? data.previousOrigin.value
          : this.previousOrigin,
      previousConfidence: data.previousConfidence.present
          ? data.previousConfidence.value
          : this.previousConfidence,
      newAssertionId: data.newAssertionId.present
          ? data.newAssertionId.value
          : this.newAssertionId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UndoLogData(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('seq: $seq, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('previousAssertionId: $previousAssertionId, ')
          ..write('previousValueJson: $previousValueJson, ')
          ..write('previousOrigin: $previousOrigin, ')
          ..write('previousConfidence: $previousConfidence, ')
          ..write('newAssertionId: $newAssertionId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    batchId,
    seq,
    trackId,
    field,
    previousAssertionId,
    previousValueJson,
    previousOrigin,
    previousConfidence,
    newAssertionId,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UndoLogData &&
          other.id == this.id &&
          other.batchId == this.batchId &&
          other.seq == this.seq &&
          other.trackId == this.trackId &&
          other.field == this.field &&
          other.previousAssertionId == this.previousAssertionId &&
          other.previousValueJson == this.previousValueJson &&
          other.previousOrigin == this.previousOrigin &&
          other.previousConfidence == this.previousConfidence &&
          other.newAssertionId == this.newAssertionId &&
          other.createdAt == this.createdAt);
}

class UndoLogCompanion extends UpdateCompanion<UndoLogData> {
  final Value<int> id;
  final Value<String> batchId;
  final Value<int> seq;
  final Value<String> trackId;
  final Value<String> field;
  final Value<String?> previousAssertionId;
  final Value<String?> previousValueJson;
  final Value<String?> previousOrigin;
  final Value<double?> previousConfidence;
  final Value<String> newAssertionId;
  final Value<int> createdAt;
  const UndoLogCompanion({
    this.id = const Value.absent(),
    this.batchId = const Value.absent(),
    this.seq = const Value.absent(),
    this.trackId = const Value.absent(),
    this.field = const Value.absent(),
    this.previousAssertionId = const Value.absent(),
    this.previousValueJson = const Value.absent(),
    this.previousOrigin = const Value.absent(),
    this.previousConfidence = const Value.absent(),
    this.newAssertionId = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  UndoLogCompanion.insert({
    this.id = const Value.absent(),
    required String batchId,
    required int seq,
    required String trackId,
    required String field,
    this.previousAssertionId = const Value.absent(),
    this.previousValueJson = const Value.absent(),
    this.previousOrigin = const Value.absent(),
    this.previousConfidence = const Value.absent(),
    required String newAssertionId,
    required int createdAt,
  }) : batchId = Value(batchId),
       seq = Value(seq),
       trackId = Value(trackId),
       field = Value(field),
       newAssertionId = Value(newAssertionId),
       createdAt = Value(createdAt);
  static Insertable<UndoLogData> custom({
    Expression<int>? id,
    Expression<String>? batchId,
    Expression<int>? seq,
    Expression<String>? trackId,
    Expression<String>? field,
    Expression<String>? previousAssertionId,
    Expression<String>? previousValueJson,
    Expression<String>? previousOrigin,
    Expression<double>? previousConfidence,
    Expression<String>? newAssertionId,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (batchId != null) 'batch_id': batchId,
      if (seq != null) 'seq': seq,
      if (trackId != null) 'track_id': trackId,
      if (field != null) 'field': field,
      if (previousAssertionId != null)
        'previous_assertion_id': previousAssertionId,
      if (previousValueJson != null) 'previous_value_json': previousValueJson,
      if (previousOrigin != null) 'previous_origin': previousOrigin,
      if (previousConfidence != null) 'previous_confidence': previousConfidence,
      if (newAssertionId != null) 'new_assertion_id': newAssertionId,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  UndoLogCompanion copyWith({
    Value<int>? id,
    Value<String>? batchId,
    Value<int>? seq,
    Value<String>? trackId,
    Value<String>? field,
    Value<String?>? previousAssertionId,
    Value<String?>? previousValueJson,
    Value<String?>? previousOrigin,
    Value<double?>? previousConfidence,
    Value<String>? newAssertionId,
    Value<int>? createdAt,
  }) {
    return UndoLogCompanion(
      id: id ?? this.id,
      batchId: batchId ?? this.batchId,
      seq: seq ?? this.seq,
      trackId: trackId ?? this.trackId,
      field: field ?? this.field,
      previousAssertionId: previousAssertionId ?? this.previousAssertionId,
      previousValueJson: previousValueJson ?? this.previousValueJson,
      previousOrigin: previousOrigin ?? this.previousOrigin,
      previousConfidence: previousConfidence ?? this.previousConfidence,
      newAssertionId: newAssertionId ?? this.newAssertionId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (field.present) {
      map['field'] = Variable<String>(field.value);
    }
    if (previousAssertionId.present) {
      map['previous_assertion_id'] = Variable<String>(
        previousAssertionId.value,
      );
    }
    if (previousValueJson.present) {
      map['previous_value_json'] = Variable<String>(previousValueJson.value);
    }
    if (previousOrigin.present) {
      map['previous_origin'] = Variable<String>(previousOrigin.value);
    }
    if (previousConfidence.present) {
      map['previous_confidence'] = Variable<double>(previousConfidence.value);
    }
    if (newAssertionId.present) {
      map['new_assertion_id'] = Variable<String>(newAssertionId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UndoLogCompanion(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('seq: $seq, ')
          ..write('trackId: $trackId, ')
          ..write('field: $field, ')
          ..write('previousAssertionId: $previousAssertionId, ')
          ..write('previousValueJson: $previousValueJson, ')
          ..write('previousOrigin: $previousOrigin, ')
          ..write('previousConfidence: $previousConfidence, ')
          ..write('newAssertionId: $newAssertionId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $UndoEventTable extends UndoEvent
    with TableInfo<$UndoEventTable, UndoEventData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UndoEventTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    batchId,
    kind,
    detail,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'undo_event';
  @override
  VerificationContext validateIntegrity(
    Insertable<UndoEventData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  UndoEventData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UndoEventData(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $UndoEventTable createAlias(String alias) {
    return $UndoEventTable(attachedDatabase, alias);
  }
}

class UndoEventData extends DataClass implements Insertable<UndoEventData> {
  final String eventId;
  final String batchId;
  final String kind;
  final String? detail;
  final int createdAt;
  const UndoEventData({
    required this.eventId,
    required this.batchId,
    required this.kind,
    this.detail,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['batch_id'] = Variable<String>(batchId);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || detail != null) {
      map['detail'] = Variable<String>(detail);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  UndoEventCompanion toCompanion(bool nullToAbsent) {
    return UndoEventCompanion(
      eventId: Value(eventId),
      batchId: Value(batchId),
      kind: Value(kind),
      detail: detail == null && nullToAbsent
          ? const Value.absent()
          : Value(detail),
      createdAt: Value(createdAt),
    );
  }

  factory UndoEventData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UndoEventData(
      eventId: serializer.fromJson<String>(json['eventId']),
      batchId: serializer.fromJson<String>(json['batchId']),
      kind: serializer.fromJson<String>(json['kind']),
      detail: serializer.fromJson<String?>(json['detail']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'batchId': serializer.toJson<String>(batchId),
      'kind': serializer.toJson<String>(kind),
      'detail': serializer.toJson<String?>(detail),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  UndoEventData copyWith({
    String? eventId,
    String? batchId,
    String? kind,
    Value<String?> detail = const Value.absent(),
    int? createdAt,
  }) => UndoEventData(
    eventId: eventId ?? this.eventId,
    batchId: batchId ?? this.batchId,
    kind: kind ?? this.kind,
    detail: detail.present ? detail.value : this.detail,
    createdAt: createdAt ?? this.createdAt,
  );
  UndoEventData copyWithCompanion(UndoEventCompanion data) {
    return UndoEventData(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      kind: data.kind.present ? data.kind.value : this.kind,
      detail: data.detail.present ? data.detail.value : this.detail,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UndoEventData(')
          ..write('eventId: $eventId, ')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('detail: $detail, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(eventId, batchId, kind, detail, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UndoEventData &&
          other.eventId == this.eventId &&
          other.batchId == this.batchId &&
          other.kind == this.kind &&
          other.detail == this.detail &&
          other.createdAt == this.createdAt);
}

class UndoEventCompanion extends UpdateCompanion<UndoEventData> {
  final Value<String> eventId;
  final Value<String> batchId;
  final Value<String> kind;
  final Value<String?> detail;
  final Value<int> createdAt;
  final Value<int> rowid;
  const UndoEventCompanion({
    this.eventId = const Value.absent(),
    this.batchId = const Value.absent(),
    this.kind = const Value.absent(),
    this.detail = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UndoEventCompanion.insert({
    required String eventId,
    required String batchId,
    required String kind,
    this.detail = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       batchId = Value(batchId),
       kind = Value(kind),
       createdAt = Value(createdAt);
  static Insertable<UndoEventData> custom({
    Expression<String>? eventId,
    Expression<String>? batchId,
    Expression<String>? kind,
    Expression<String>? detail,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (batchId != null) 'batch_id': batchId,
      if (kind != null) 'kind': kind,
      if (detail != null) 'detail': detail,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UndoEventCompanion copyWith({
    Value<String>? eventId,
    Value<String>? batchId,
    Value<String>? kind,
    Value<String?>? detail,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return UndoEventCompanion(
      eventId: eventId ?? this.eventId,
      batchId: batchId ?? this.batchId,
      kind: kind ?? this.kind,
      detail: detail ?? this.detail,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UndoEventCompanion(')
          ..write('eventId: $eventId, ')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('detail: $detail, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeedMapTable extends SeedMap with TableInfo<$SeedMapTable, SeedMapData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeedMapTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceKeyMeta = const VerificationMeta(
    'sourceKey',
  );
  @override
  late final GeneratedColumn<String> sourceKey = GeneratedColumn<String>(
    'source_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (track_id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [source, sourceKey, trackId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seed_map';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeedMapData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('source_key')) {
      context.handle(
        _sourceKeyMeta,
        sourceKey.isAcceptableOrUnknown(data['source_key']!, _sourceKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceKeyMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {source, sourceKey};
  @override
  SeedMapData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeedMapData(
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      sourceKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_key'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
    );
  }

  @override
  $SeedMapTable createAlias(String alias) {
    return $SeedMapTable(attachedDatabase, alias);
  }
}

class SeedMapData extends DataClass implements Insertable<SeedMapData> {
  final String source;
  final String sourceKey;
  final String trackId;
  const SeedMapData({
    required this.source,
    required this.sourceKey,
    required this.trackId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source'] = Variable<String>(source);
    map['source_key'] = Variable<String>(sourceKey);
    map['track_id'] = Variable<String>(trackId);
    return map;
  }

  SeedMapCompanion toCompanion(bool nullToAbsent) {
    return SeedMapCompanion(
      source: Value(source),
      sourceKey: Value(sourceKey),
      trackId: Value(trackId),
    );
  }

  factory SeedMapData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeedMapData(
      source: serializer.fromJson<String>(json['source']),
      sourceKey: serializer.fromJson<String>(json['sourceKey']),
      trackId: serializer.fromJson<String>(json['trackId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source': serializer.toJson<String>(source),
      'sourceKey': serializer.toJson<String>(sourceKey),
      'trackId': serializer.toJson<String>(trackId),
    };
  }

  SeedMapData copyWith({String? source, String? sourceKey, String? trackId}) =>
      SeedMapData(
        source: source ?? this.source,
        sourceKey: sourceKey ?? this.sourceKey,
        trackId: trackId ?? this.trackId,
      );
  SeedMapData copyWithCompanion(SeedMapCompanion data) {
    return SeedMapData(
      source: data.source.present ? data.source.value : this.source,
      sourceKey: data.sourceKey.present ? data.sourceKey.value : this.sourceKey,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeedMapData(')
          ..write('source: $source, ')
          ..write('sourceKey: $sourceKey, ')
          ..write('trackId: $trackId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(source, sourceKey, trackId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeedMapData &&
          other.source == this.source &&
          other.sourceKey == this.sourceKey &&
          other.trackId == this.trackId);
}

class SeedMapCompanion extends UpdateCompanion<SeedMapData> {
  final Value<String> source;
  final Value<String> sourceKey;
  final Value<String> trackId;
  final Value<int> rowid;
  const SeedMapCompanion({
    this.source = const Value.absent(),
    this.sourceKey = const Value.absent(),
    this.trackId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeedMapCompanion.insert({
    required String source,
    required String sourceKey,
    required String trackId,
    this.rowid = const Value.absent(),
  }) : source = Value(source),
       sourceKey = Value(sourceKey),
       trackId = Value(trackId);
  static Insertable<SeedMapData> custom({
    Expression<String>? source,
    Expression<String>? sourceKey,
    Expression<String>? trackId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (source != null) 'source': source,
      if (sourceKey != null) 'source_key': sourceKey,
      if (trackId != null) 'track_id': trackId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeedMapCompanion copyWith({
    Value<String>? source,
    Value<String>? sourceKey,
    Value<String>? trackId,
    Value<int>? rowid,
  }) {
    return SeedMapCompanion(
      source: source ?? this.source,
      sourceKey: sourceKey ?? this.sourceKey,
      trackId: trackId ?? this.trackId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (sourceKey.present) {
      map['source_key'] = Variable<String>(sourceKey.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeedMapCompanion(')
          ..write('source: $source, ')
          ..write('sourceKey: $sourceKey, ')
          ..write('trackId: $trackId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BatchLogTable extends BatchLog
    with TableInfo<$BatchLogTable, BatchLogData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BatchLogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _undoableMeta = const VerificationMeta(
    'undoable',
  );
  @override
  late final GeneratedColumn<int> undoable = GeneratedColumn<int>(
    'undoable',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('open'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    batchId,
    kind,
    origin,
    undoable,
    status,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'batch_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<BatchLogData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('undoable')) {
      context.handle(
        _undoableMeta,
        undoable.isAcceptableOrUnknown(data['undoable']!, _undoableMeta),
      );
    } else if (isInserting) {
      context.missing(_undoableMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {batchId};
  @override
  BatchLogData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BatchLogData(
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      undoable: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}undoable'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $BatchLogTable createAlias(String alias) {
    return $BatchLogTable(attachedDatabase, alias);
  }
}

class BatchLogData extends DataClass implements Insertable<BatchLogData> {
  final String batchId;
  final String kind;
  final String origin;
  final int undoable;
  final String status;
  final int createdAt;
  const BatchLogData({
    required this.batchId,
    required this.kind,
    required this.origin,
    required this.undoable,
    required this.status,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['batch_id'] = Variable<String>(batchId);
    map['kind'] = Variable<String>(kind);
    map['origin'] = Variable<String>(origin);
    map['undoable'] = Variable<int>(undoable);
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  BatchLogCompanion toCompanion(bool nullToAbsent) {
    return BatchLogCompanion(
      batchId: Value(batchId),
      kind: Value(kind),
      origin: Value(origin),
      undoable: Value(undoable),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory BatchLogData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BatchLogData(
      batchId: serializer.fromJson<String>(json['batchId']),
      kind: serializer.fromJson<String>(json['kind']),
      origin: serializer.fromJson<String>(json['origin']),
      undoable: serializer.fromJson<int>(json['undoable']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'batchId': serializer.toJson<String>(batchId),
      'kind': serializer.toJson<String>(kind),
      'origin': serializer.toJson<String>(origin),
      'undoable': serializer.toJson<int>(undoable),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  BatchLogData copyWith({
    String? batchId,
    String? kind,
    String? origin,
    int? undoable,
    String? status,
    int? createdAt,
  }) => BatchLogData(
    batchId: batchId ?? this.batchId,
    kind: kind ?? this.kind,
    origin: origin ?? this.origin,
    undoable: undoable ?? this.undoable,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
  );
  BatchLogData copyWithCompanion(BatchLogCompanion data) {
    return BatchLogData(
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      kind: data.kind.present ? data.kind.value : this.kind,
      origin: data.origin.present ? data.origin.value : this.origin,
      undoable: data.undoable.present ? data.undoable.value : this.undoable,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BatchLogData(')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('origin: $origin, ')
          ..write('undoable: $undoable, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(batchId, kind, origin, undoable, status, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BatchLogData &&
          other.batchId == this.batchId &&
          other.kind == this.kind &&
          other.origin == this.origin &&
          other.undoable == this.undoable &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class BatchLogCompanion extends UpdateCompanion<BatchLogData> {
  final Value<String> batchId;
  final Value<String> kind;
  final Value<String> origin;
  final Value<int> undoable;
  final Value<String> status;
  final Value<int> createdAt;
  final Value<int> rowid;
  const BatchLogCompanion({
    this.batchId = const Value.absent(),
    this.kind = const Value.absent(),
    this.origin = const Value.absent(),
    this.undoable = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BatchLogCompanion.insert({
    required String batchId,
    required String kind,
    required String origin,
    required int undoable,
    this.status = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : batchId = Value(batchId),
       kind = Value(kind),
       origin = Value(origin),
       undoable = Value(undoable),
       createdAt = Value(createdAt);
  static Insertable<BatchLogData> custom({
    Expression<String>? batchId,
    Expression<String>? kind,
    Expression<String>? origin,
    Expression<int>? undoable,
    Expression<String>? status,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (batchId != null) 'batch_id': batchId,
      if (kind != null) 'kind': kind,
      if (origin != null) 'origin': origin,
      if (undoable != null) 'undoable': undoable,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BatchLogCompanion copyWith({
    Value<String>? batchId,
    Value<String>? kind,
    Value<String>? origin,
    Value<int>? undoable,
    Value<String>? status,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return BatchLogCompanion(
      batchId: batchId ?? this.batchId,
      kind: kind ?? this.kind,
      origin: origin ?? this.origin,
      undoable: undoable ?? this.undoable,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (undoable.present) {
      map['undoable'] = Variable<int>(undoable.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BatchLogCompanion(')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('origin: $origin, ')
          ..write('undoable: $undoable, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalDatabase extends GeneratedDatabase {
  _$LocalDatabase(QueryExecutor e) : super(e);
  $LocalDatabaseManager get managers => $LocalDatabaseManager(this);
  late final $FoldersTable folders = $FoldersTable(this);
  late final $TracksTable tracks = $TracksTable(this);
  late final $SourceRefTable sourceRef = $SourceRefTable(this);
  late final $TrackProvenanceTable trackProvenance = $TrackProvenanceTable(
    this,
  );
  late final $ChartSnapshotsTable chartSnapshots = $ChartSnapshotsTable(this);
  late final $ChartEntriesTable chartEntries = $ChartEntriesTable(this);
  late final $MediaMetricsTable mediaMetrics = $MediaMetricsTable(this);
  late final $SyncStateTable syncState = $SyncStateTable(this);
  late final $FieldAssertionTable fieldAssertion = $FieldAssertionTable(this);
  late final $FieldEffectiveTable fieldEffective = $FieldEffectiveTable(this);
  late final $ConflictEventTable conflictEvent = $ConflictEventTable(this);
  late final $DeviceSyncStateTable deviceSyncState = $DeviceSyncStateTable(
    this,
  );
  late final $FolderTrackTable folderTrack = $FolderTrackTable(this);
  late final $PlaylistsTable playlists = $PlaylistsTable(this);
  late final $PlaylistTrackTable playlistTrack = $PlaylistTrackTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $TrackTagTable trackTag = $TrackTagTable(this);
  late final $SmartRulesTable smartRules = $SmartRulesTable(this);
  late final $SetsTable sets = $SetsTable(this);
  late final $SetTracksTable setTracks = $SetTracksTable(this);
  late final $MarkersTable markers = $MarkersTable(this);
  late final $JobsTable jobs = $JobsTable(this);
  late final $JobEventTable jobEvent = $JobEventTable(this);
  late final $CoverCacheTable coverCache = $CoverCacheTable(this);
  late final $CompletenessConfigTable completenessConfig =
      $CompletenessConfigTable(this);
  late final $DownloadedFileTable downloadedFile = $DownloadedFileTable(this);
  late final $UndoLogTable undoLog = $UndoLogTable(this);
  late final $UndoEventTable undoEvent = $UndoEventTable(this);
  late final $SeedMapTable seedMap = $SeedMapTable(this);
  late final $BatchLogTable batchLog = $BatchLogTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    folders,
    tracks,
    sourceRef,
    trackProvenance,
    chartSnapshots,
    chartEntries,
    mediaMetrics,
    syncState,
    fieldAssertion,
    fieldEffective,
    conflictEvent,
    deviceSyncState,
    folderTrack,
    playlists,
    playlistTrack,
    tags,
    trackTag,
    smartRules,
    sets,
    setTracks,
    markers,
    jobs,
    jobEvent,
    coverCache,
    completenessConfig,
    downloadedFile,
    undoLog,
    undoEvent,
    seedMap,
    batchLog,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'folders',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('tracks', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('source_ref', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_provenance', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'chart_snapshots',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chart_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('media_metrics', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('field_assertion', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('field_effective', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'field_assertion',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('field_effective', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('conflict_event', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'folders',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('folder_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('folder_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'source_ref',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlists', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlist_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlist_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_tag', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tags',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_tag', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'field_assertion',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_tag', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('smart_rules', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'sets',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('set_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('set_track', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('markers', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'field_assertion',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('markers', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'jobs',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('job_event', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('cover_cache', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('downloaded_file', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('seed_map', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$FoldersTableCreateCompanionBuilder = FoldersCompanion Function({
  Value<int> id,
  Value<int?> parentId,
  required String name,
  required String pathRel,
  Value<int> sortOrder,
  required int createdAt,
  required int updatedAt,
});
typedef $$FoldersTableUpdateCompanionBuilder = FoldersCompanion Function({
  Value<int> id,
  Value<int?> parentId,
  Value<String> name,
  Value<String> pathRel,
  Value<int> sortOrder,
  Value<int> createdAt,
  Value<int> updatedAt,
});

final class $$FoldersTableReferences
    extends BaseReferences<_$LocalDatabase, $FoldersTable, Folder> {
  $$FoldersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TracksTable, List<Track>> _tracksRefsTable(
    _$LocalDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.tracks,
    aliasName: 'folders__id__tracks__folder_id',
  );

  $$TracksTableProcessedTableManager get tracksRefs {
    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.folderId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_tracksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$FolderTrackTable, List<FolderTrackData>>
  _folderTrackRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.folderTrack,
    aliasName: 'folders__id__folder_track__folder_id',
  );

  $$FolderTrackTableProcessedTableManager get folderTrackRefs {
    final manager = $$FolderTrackTableTableManager(
      $_db,
      $_db.folderTrack,
    ).filter((f) => f.folderId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_folderTrackRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$FoldersTableFilterComposer
    extends Composer<_$LocalDatabase, $FoldersTable> {
  $$FoldersTableFilterComposer({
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

  ColumnFilters<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> tracksRefs(
    Expression<bool> Function($$TracksTableFilterComposer f) f,
  ) {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> folderTrackRefs(
    Expression<bool> Function($$FolderTrackTableFilterComposer f) f,
  ) {
    final $$FolderTrackTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.folderTrack,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FolderTrackTableFilterComposer(
            $db: $db,
            $table: $db.folderTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FoldersTableOrderingComposer
    extends Composer<_$LocalDatabase, $FoldersTable> {
  $$FoldersTableOrderingComposer({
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

  ColumnOrderings<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FoldersTableAnnotationComposer
    extends Composer<_$LocalDatabase, $FoldersTable> {
  $$FoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get pathRel =>
      $composableBuilder(column: $table.pathRel, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> tracksRefs<T extends Object>(
    Expression<T> Function($$TracksTableAnnotationComposer a) f,
  ) {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> folderTrackRefs<T extends Object>(
    Expression<T> Function($$FolderTrackTableAnnotationComposer a) f,
  ) {
    final $$FolderTrackTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.folderTrack,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FolderTrackTableAnnotationComposer(
            $db: $db,
            $table: $db.folderTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FoldersTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $FoldersTable,
          Folder,
          $$FoldersTableFilterComposer,
          $$FoldersTableOrderingComposer,
          $$FoldersTableAnnotationComposer,
          $$FoldersTableCreateCompanionBuilder,
          $$FoldersTableUpdateCompanionBuilder,
          (Folder, $$FoldersTableReferences),
          Folder,
          PrefetchHooks Function({bool tracksRefs, bool folderTrackRefs})
        > {
  $$FoldersTableTableManager(_$LocalDatabase db, $FoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> parentId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> pathRel = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
              }) => FoldersCompanion(
                id: id,
                parentId: parentId,
                name: name,
                pathRel: pathRel,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> parentId = const Value.absent(),
                required String name,
                required String pathRel,
                Value<int> sortOrder = const Value.absent(),
                required int createdAt,
                required int updatedAt,
              }) => FoldersCompanion.insert(
                id: id,
                parentId: parentId,
                name: name,
                pathRel: pathRel,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FoldersTable, Folder>(table),
                  $$FoldersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({tracksRefs = false, folderTrackRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (tracksRefs) db.tracks,
                    if (folderTrackRefs) db.folderTrack,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (tracksRefs)
                        await $_getPrefetchedDataByColumns<
                          Folder,
                          $FoldersTable,
                          Track,
                          $TracksTable
                        >(
                          currentTable: table,
                          referencedTable: $$FoldersTableReferences
                              ._tracksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FoldersTableReferences(
                                db,
                                table,
                                p0,
                              ).tracksRefs,
                          currentColumn: 'id',
                          referencedColumn: 'folder_id',
                          typedResults: items,
                        ),
                      if (folderTrackRefs)
                        await $_getPrefetchedDataByColumns<
                          Folder,
                          $FoldersTable,
                          FolderTrackData,
                          $FolderTrackTable
                        >(
                          currentTable: table,
                          referencedTable: $$FoldersTableReferences
                              ._folderTrackRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FoldersTableReferences(
                                db,
                                table,
                                p0,
                              ).folderTrackRefs,
                          currentColumn: 'id',
                          referencedColumn: 'folder_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$FoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $FoldersTable,
      Folder,
      $$FoldersTableFilterComposer,
      $$FoldersTableOrderingComposer,
      $$FoldersTableAnnotationComposer,
      $$FoldersTableCreateCompanionBuilder,
      $$FoldersTableUpdateCompanionBuilder,
      (Folder, $$FoldersTableReferences),
      Folder,
      PrefetchHooks Function({bool tracksRefs, bool folderTrackRefs})
    >;
typedef $$TracksTableCreateCompanionBuilder = TracksCompanion Function({
  Value<int> id,
  required String trackId,
  required String title,
  Value<String> titleNorm,
  Value<String?> channel,
  Value<int?> durationMs,
  Value<String?> publishedAt,
  Value<int?> folderId,
  required int createdAt,
  required int updatedAt,
  Value<int?> userEditedAt,
  Value<int?> deletedAt,
  Value<int> ftsDirty,
  Value<int> completenessDirty,
});
typedef $$TracksTableUpdateCompanionBuilder = TracksCompanion Function({
  Value<int> id,
  Value<String> trackId,
  Value<String> title,
  Value<String> titleNorm,
  Value<String?> channel,
  Value<int?> durationMs,
  Value<String?> publishedAt,
  Value<int?> folderId,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> userEditedAt,
  Value<int?> deletedAt,
  Value<int> ftsDirty,
  Value<int> completenessDirty,
});

final class $$TracksTableReferences
    extends BaseReferences<_$LocalDatabase, $TracksTable, Track> {
  $$TracksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $FoldersTable _folderIdTable(_$LocalDatabase db) =>
      db.folders.createAlias('tracks__folder_id__folders__id');

  $$FoldersTableProcessedTableManager? get folderId {
    final $_column = $_itemColumn<int>('folder_id');
    if ($_column == null) return null;
    final manager = $$FoldersTableTableManager(
      $_db,
      $_db.folders,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_folderIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SourceRefTable, List<SourceRefData>>
  _sourceRefRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.sourceRef,
    aliasName: 'tracks__track_id__source_ref__track_id',
  );

  $$SourceRefTableProcessedTableManager get sourceRefRefs {
    final manager = $$SourceRefTableTableManager($_db, $_db.sourceRef).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_sourceRefRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TrackProvenanceTable, List<TrackProvenanceData>>
  _trackProvenanceRefsTable(_$LocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.trackProvenance,
        aliasName: 'tracks__track_id__track_provenance__track_id',
      );

  $$TrackProvenanceTableProcessedTableManager get trackProvenanceRefs {
    final manager =
        $$TrackProvenanceTableTableManager($_db, $_db.trackProvenance).filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _trackProvenanceRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MediaMetricsTable, List<MediaMetric>>
  _mediaMetricsRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.mediaMetrics,
    aliasName: 'tracks__track_id__media_metrics__entity_id',
  );

  $$MediaMetricsTableProcessedTableManager get mediaMetricsRefs {
    final manager = $$MediaMetricsTableTableManager($_db, $_db.mediaMetrics)
        .filter(
          (f) =>
              f.entityId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_mediaMetricsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$FieldAssertionTable, List<FieldAssertionData>>
  _fieldAssertionRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.fieldAssertion,
    aliasName: 'tracks__track_id__field_assertion__track_id',
  );

  $$FieldAssertionTableProcessedTableManager get fieldAssertionRefs {
    final manager = $$FieldAssertionTableTableManager($_db, $_db.fieldAssertion)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_fieldAssertionRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$FieldEffectiveTable, List<FieldEffectiveData>>
  _fieldEffectiveRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.fieldEffective,
    aliasName: 'tracks__track_id__field_effective__track_id',
  );

  $$FieldEffectiveTableProcessedTableManager get fieldEffectiveRefs {
    final manager = $$FieldEffectiveTableTableManager($_db, $_db.fieldEffective)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_fieldEffectiveRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ConflictEventTable, List<ConflictEventData>>
  _conflictEventRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.conflictEvent,
    aliasName: 'tracks__track_id__conflict_event__track_id',
  );

  $$ConflictEventTableProcessedTableManager get conflictEventRefs {
    final manager = $$ConflictEventTableTableManager($_db, $_db.conflictEvent)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_conflictEventRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$FolderTrackTable, List<FolderTrackData>>
  _folderTrackRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.folderTrack,
    aliasName: 'tracks__track_id__folder_track__track_id',
  );

  $$FolderTrackTableProcessedTableManager get folderTrackRefs {
    final manager = $$FolderTrackTableTableManager($_db, $_db.folderTrack)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_folderTrackRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PlaylistTrackTable, List<PlaylistTrackData>>
  _playlistTrackRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.playlistTrack,
    aliasName: 'tracks__track_id__playlist_track__track_id',
  );

  $$PlaylistTrackTableProcessedTableManager get playlistTrackRefs {
    final manager = $$PlaylistTrackTableTableManager($_db, $_db.playlistTrack)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_playlistTrackRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TrackTagTable, List<TrackTagData>>
  _trackTagRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.trackTag,
    aliasName: 'tracks__track_id__track_tag__track_id',
  );

  $$TrackTagTableProcessedTableManager get trackTagRefs {
    final manager = $$TrackTagTableTableManager($_db, $_db.trackTag).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_trackTagRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SetTracksTable, List<DJSetTrack>>
  _setTracksRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.setTracks,
    aliasName: 'tracks__track_id__set_track__track_id',
  );

  $$SetTracksTableProcessedTableManager get setTracksRefs {
    final manager = $$SetTracksTableTableManager($_db, $_db.setTracks).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_setTracksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MarkersTable, List<Marker>> _markersRefsTable(
    _$LocalDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.markers,
    aliasName: 'tracks__track_id__markers__track_id',
  );

  $$MarkersTableProcessedTableManager get markersRefs {
    final manager = $$MarkersTableTableManager($_db, $_db.markers).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_markersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CoverCacheTable, List<CoverCacheData>>
  _coverCacheRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.coverCache,
    aliasName: 'tracks__track_id__cover_cache__track_id',
  );

  $$CoverCacheTableProcessedTableManager get coverCacheRefs {
    final manager = $$CoverCacheTableTableManager($_db, $_db.coverCache).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_coverCacheRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DownloadedFileTable, List<DownloadedFileData>>
  _downloadedFileRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.downloadedFile,
    aliasName: 'tracks__track_id__downloaded_file__track_id',
  );

  $$DownloadedFileTableProcessedTableManager get downloadedFileRefs {
    final manager = $$DownloadedFileTableTableManager($_db, $_db.downloadedFile)
        .filter(
          (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
        );

    final cache = $_typedResult.readTableOrNull(_downloadedFileRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SeedMapTable, List<SeedMapData>>
  _seedMapRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.seedMap,
    aliasName: 'tracks__track_id__seed_map__track_id',
  );

  $$SeedMapTableProcessedTableManager get seedMapRefs {
    final manager = $$SeedMapTableTableManager($_db, $_db.seedMap).filter(
      (f) => f.trackId.trackId.sqlEquals($_itemColumn<String>('track_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_seedMapRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TracksTableFilterComposer
    extends Composer<_$LocalDatabase, $TracksTable> {
  $$TracksTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleNorm => $composableBuilder(
    column: $table.titleNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get userEditedAt => $composableBuilder(
    column: $table.userEditedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ftsDirty => $composableBuilder(
    column: $table.ftsDirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completenessDirty => $composableBuilder(
    column: $table.completenessDirty,
    builder: (column) => ColumnFilters(column),
  );

  $$FoldersTableFilterComposer get folderId {
    final $$FoldersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableFilterComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> sourceRefRefs(
    Expression<bool> Function($$SourceRefTableFilterComposer f) f,
  ) {
    final $$SourceRefTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.sourceRef,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SourceRefTableFilterComposer(
            $db: $db,
            $table: $db.sourceRef,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> trackProvenanceRefs(
    Expression<bool> Function($$TrackProvenanceTableFilterComposer f) f,
  ) {
    final $$TrackProvenanceTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackProvenance,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackProvenanceTableFilterComposer(
            $db: $db,
            $table: $db.trackProvenance,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> mediaMetricsRefs(
    Expression<bool> Function($$MediaMetricsTableFilterComposer f) f,
  ) {
    final $$MediaMetricsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.mediaMetrics,
      getReferencedColumn: (t) => t.entityId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MediaMetricsTableFilterComposer(
            $db: $db,
            $table: $db.mediaMetrics,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> fieldAssertionRefs(
    Expression<bool> Function($$FieldAssertionTableFilterComposer f) f,
  ) {
    final $$FieldAssertionTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableFilterComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> fieldEffectiveRefs(
    Expression<bool> Function($$FieldEffectiveTableFilterComposer f) f,
  ) {
    final $$FieldEffectiveTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.fieldEffective,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldEffectiveTableFilterComposer(
            $db: $db,
            $table: $db.fieldEffective,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> conflictEventRefs(
    Expression<bool> Function($$ConflictEventTableFilterComposer f) f,
  ) {
    final $$ConflictEventTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.conflictEvent,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConflictEventTableFilterComposer(
            $db: $db,
            $table: $db.conflictEvent,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> folderTrackRefs(
    Expression<bool> Function($$FolderTrackTableFilterComposer f) f,
  ) {
    final $$FolderTrackTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.folderTrack,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FolderTrackTableFilterComposer(
            $db: $db,
            $table: $db.folderTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> playlistTrackRefs(
    Expression<bool> Function($$PlaylistTrackTableFilterComposer f) f,
  ) {
    final $$PlaylistTrackTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.playlistTrack,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistTrackTableFilterComposer(
            $db: $db,
            $table: $db.playlistTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> trackTagRefs(
    Expression<bool> Function($$TrackTagTableFilterComposer f) f,
  ) {
    final $$TrackTagTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableFilterComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> setTracksRefs(
    Expression<bool> Function($$SetTracksTableFilterComposer f) f,
  ) {
    final $$SetTracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.setTracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetTracksTableFilterComposer(
            $db: $db,
            $table: $db.setTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> markersRefs(
    Expression<bool> Function($$MarkersTableFilterComposer f) f,
  ) {
    final $$MarkersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.markers,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MarkersTableFilterComposer(
            $db: $db,
            $table: $db.markers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> coverCacheRefs(
    Expression<bool> Function($$CoverCacheTableFilterComposer f) f,
  ) {
    final $$CoverCacheTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.coverCache,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoverCacheTableFilterComposer(
            $db: $db,
            $table: $db.coverCache,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> downloadedFileRefs(
    Expression<bool> Function($$DownloadedFileTableFilterComposer f) f,
  ) {
    final $$DownloadedFileTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.downloadedFile,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadedFileTableFilterComposer(
            $db: $db,
            $table: $db.downloadedFile,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> seedMapRefs(
    Expression<bool> Function($$SeedMapTableFilterComposer f) f,
  ) {
    final $$SeedMapTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.seedMap,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SeedMapTableFilterComposer(
            $db: $db,
            $table: $db.seedMap,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableOrderingComposer
    extends Composer<_$LocalDatabase, $TracksTable> {
  $$TracksTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleNorm => $composableBuilder(
    column: $table.titleNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get userEditedAt => $composableBuilder(
    column: $table.userEditedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ftsDirty => $composableBuilder(
    column: $table.ftsDirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completenessDirty => $composableBuilder(
    column: $table.completenessDirty,
    builder: (column) => ColumnOrderings(column),
  );

  $$FoldersTableOrderingComposer get folderId {
    final $$FoldersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableOrderingComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TracksTableAnnotationComposer
    extends Composer<_$LocalDatabase, $TracksTable> {
  $$TracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get titleNorm =>
      $composableBuilder(column: $table.titleNorm, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get userEditedAt => $composableBuilder(
    column: $table.userEditedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get ftsDirty =>
      $composableBuilder(column: $table.ftsDirty, builder: (column) => column);

  GeneratedColumn<int> get completenessDirty => $composableBuilder(
    column: $table.completenessDirty,
    builder: (column) => column,
  );

  $$FoldersTableAnnotationComposer get folderId {
    final $$FoldersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableAnnotationComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> sourceRefRefs<T extends Object>(
    Expression<T> Function($$SourceRefTableAnnotationComposer a) f,
  ) {
    final $$SourceRefTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.sourceRef,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SourceRefTableAnnotationComposer(
            $db: $db,
            $table: $db.sourceRef,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> trackProvenanceRefs<T extends Object>(
    Expression<T> Function($$TrackProvenanceTableAnnotationComposer a) f,
  ) {
    final $$TrackProvenanceTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackProvenance,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackProvenanceTableAnnotationComposer(
            $db: $db,
            $table: $db.trackProvenance,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> mediaMetricsRefs<T extends Object>(
    Expression<T> Function($$MediaMetricsTableAnnotationComposer a) f,
  ) {
    final $$MediaMetricsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.mediaMetrics,
      getReferencedColumn: (t) => t.entityId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MediaMetricsTableAnnotationComposer(
            $db: $db,
            $table: $db.mediaMetrics,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> fieldAssertionRefs<T extends Object>(
    Expression<T> Function($$FieldAssertionTableAnnotationComposer a) f,
  ) {
    final $$FieldAssertionTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> fieldEffectiveRefs<T extends Object>(
    Expression<T> Function($$FieldEffectiveTableAnnotationComposer a) f,
  ) {
    final $$FieldEffectiveTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.fieldEffective,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldEffectiveTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldEffective,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> conflictEventRefs<T extends Object>(
    Expression<T> Function($$ConflictEventTableAnnotationComposer a) f,
  ) {
    final $$ConflictEventTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.conflictEvent,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConflictEventTableAnnotationComposer(
            $db: $db,
            $table: $db.conflictEvent,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> folderTrackRefs<T extends Object>(
    Expression<T> Function($$FolderTrackTableAnnotationComposer a) f,
  ) {
    final $$FolderTrackTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.folderTrack,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FolderTrackTableAnnotationComposer(
            $db: $db,
            $table: $db.folderTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> playlistTrackRefs<T extends Object>(
    Expression<T> Function($$PlaylistTrackTableAnnotationComposer a) f,
  ) {
    final $$PlaylistTrackTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.playlistTrack,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistTrackTableAnnotationComposer(
            $db: $db,
            $table: $db.playlistTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> trackTagRefs<T extends Object>(
    Expression<T> Function($$TrackTagTableAnnotationComposer a) f,
  ) {
    final $$TrackTagTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableAnnotationComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> setTracksRefs<T extends Object>(
    Expression<T> Function($$SetTracksTableAnnotationComposer a) f,
  ) {
    final $$SetTracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.setTracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetTracksTableAnnotationComposer(
            $db: $db,
            $table: $db.setTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> markersRefs<T extends Object>(
    Expression<T> Function($$MarkersTableAnnotationComposer a) f,
  ) {
    final $$MarkersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.markers,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MarkersTableAnnotationComposer(
            $db: $db,
            $table: $db.markers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> coverCacheRefs<T extends Object>(
    Expression<T> Function($$CoverCacheTableAnnotationComposer a) f,
  ) {
    final $$CoverCacheTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.coverCache,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoverCacheTableAnnotationComposer(
            $db: $db,
            $table: $db.coverCache,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> downloadedFileRefs<T extends Object>(
    Expression<T> Function($$DownloadedFileTableAnnotationComposer a) f,
  ) {
    final $$DownloadedFileTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.downloadedFile,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadedFileTableAnnotationComposer(
            $db: $db,
            $table: $db.downloadedFile,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> seedMapRefs<T extends Object>(
    Expression<T> Function($$SeedMapTableAnnotationComposer a) f,
  ) {
    final $$SeedMapTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.seedMap,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SeedMapTableAnnotationComposer(
            $db: $db,
            $table: $db.seedMap,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $TracksTable,
          Track,
          $$TracksTableFilterComposer,
          $$TracksTableOrderingComposer,
          $$TracksTableAnnotationComposer,
          $$TracksTableCreateCompanionBuilder,
          $$TracksTableUpdateCompanionBuilder,
          (Track, $$TracksTableReferences),
          Track,
          PrefetchHooks Function({
            bool folderId,
            bool sourceRefRefs,
            bool trackProvenanceRefs,
            bool mediaMetricsRefs,
            bool fieldAssertionRefs,
            bool fieldEffectiveRefs,
            bool conflictEventRefs,
            bool folderTrackRefs,
            bool playlistTrackRefs,
            bool trackTagRefs,
            bool setTracksRefs,
            bool markersRefs,
            bool coverCacheRefs,
            bool downloadedFileRefs,
            bool seedMapRefs,
          })
        > {
  $$TracksTableTableManager(_$LocalDatabase db, $TracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> titleNorm = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> publishedAt = const Value.absent(),
                Value<int?> folderId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> userEditedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> ftsDirty = const Value.absent(),
                Value<int> completenessDirty = const Value.absent(),
              }) => TracksCompanion(
                id: id,
                trackId: trackId,
                title: title,
                titleNorm: titleNorm,
                channel: channel,
                durationMs: durationMs,
                publishedAt: publishedAt,
                folderId: folderId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                userEditedAt: userEditedAt,
                deletedAt: deletedAt,
                ftsDirty: ftsDirty,
                completenessDirty: completenessDirty,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String trackId,
                required String title,
                Value<String> titleNorm = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> publishedAt = const Value.absent(),
                Value<int?> folderId = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> userEditedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> ftsDirty = const Value.absent(),
                Value<int> completenessDirty = const Value.absent(),
              }) => TracksCompanion.insert(
                id: id,
                trackId: trackId,
                title: title,
                titleNorm: titleNorm,
                channel: channel,
                durationMs: durationMs,
                publishedAt: publishedAt,
                folderId: folderId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                userEditedAt: userEditedAt,
                deletedAt: deletedAt,
                ftsDirty: ftsDirty,
                completenessDirty: completenessDirty,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TracksTable, Track>(table),
                  $$TracksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                folderId = false,
                sourceRefRefs = false,
                trackProvenanceRefs = false,
                mediaMetricsRefs = false,
                fieldAssertionRefs = false,
                fieldEffectiveRefs = false,
                conflictEventRefs = false,
                folderTrackRefs = false,
                playlistTrackRefs = false,
                trackTagRefs = false,
                setTracksRefs = false,
                markersRefs = false,
                coverCacheRefs = false,
                downloadedFileRefs = false,
                seedMapRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (sourceRefRefs) db.sourceRef,
                    if (trackProvenanceRefs) db.trackProvenance,
                    if (mediaMetricsRefs) db.mediaMetrics,
                    if (fieldAssertionRefs) db.fieldAssertion,
                    if (fieldEffectiveRefs) db.fieldEffective,
                    if (conflictEventRefs) db.conflictEvent,
                    if (folderTrackRefs) db.folderTrack,
                    if (playlistTrackRefs) db.playlistTrack,
                    if (trackTagRefs) db.trackTag,
                    if (setTracksRefs) db.setTracks,
                    if (markersRefs) db.markers,
                    if (coverCacheRefs) db.coverCache,
                    if (downloadedFileRefs) db.downloadedFile,
                    if (seedMapRefs) db.seedMap,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (folderId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.folderId,
                            referencedTable: $$TracksTableReferences
                                ._folderIdTable(db),
                            referencedColumn: $$TracksTableReferences
                                ._folderIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (sourceRefRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          SourceRefData,
                          $SourceRefTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._sourceRefRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).sourceRefRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (trackProvenanceRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          TrackProvenanceData,
                          $TrackProvenanceTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._trackProvenanceRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).trackProvenanceRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (mediaMetricsRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          MediaMetric,
                          $MediaMetricsTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._mediaMetricsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).mediaMetricsRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'entity_id',
                          typedResults: items,
                        ),
                      if (fieldAssertionRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          FieldAssertionData,
                          $FieldAssertionTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._fieldAssertionRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).fieldAssertionRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (fieldEffectiveRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          FieldEffectiveData,
                          $FieldEffectiveTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._fieldEffectiveRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).fieldEffectiveRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (conflictEventRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          ConflictEventData,
                          $ConflictEventTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._conflictEventRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).conflictEventRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (folderTrackRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          FolderTrackData,
                          $FolderTrackTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._folderTrackRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).folderTrackRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (playlistTrackRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          PlaylistTrackData,
                          $PlaylistTrackTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._playlistTrackRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).playlistTrackRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (trackTagRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          TrackTagData,
                          $TrackTagTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._trackTagRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).trackTagRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (setTracksRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          DJSetTrack,
                          $SetTracksTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._setTracksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).setTracksRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (markersRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          Marker,
                          $MarkersTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._markersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).markersRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (coverCacheRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          CoverCacheData,
                          $CoverCacheTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._coverCacheRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).coverCacheRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (downloadedFileRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          DownloadedFileData,
                          $DownloadedFileTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._downloadedFileRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).downloadedFileRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                      if (seedMapRefs)
                        await $_getPrefetchedDataByColumns<
                          Track,
                          $TracksTable,
                          SeedMapData,
                          $SeedMapTable
                        >(
                          currentTable: table,
                          referencedTable: $$TracksTableReferences
                              ._seedMapRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TracksTableReferences(
                                db,
                                table,
                                p0,
                              ).seedMapRefs,
                          currentColumn: 'track_id',
                          referencedColumn: 'track_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$TracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $TracksTable,
      Track,
      $$TracksTableFilterComposer,
      $$TracksTableOrderingComposer,
      $$TracksTableAnnotationComposer,
      $$TracksTableCreateCompanionBuilder,
      $$TracksTableUpdateCompanionBuilder,
      (Track, $$TracksTableReferences),
      Track,
      PrefetchHooks Function({
        bool folderId,
        bool sourceRefRefs,
        bool trackProvenanceRefs,
        bool mediaMetricsRefs,
        bool fieldAssertionRefs,
        bool fieldEffectiveRefs,
        bool conflictEventRefs,
        bool folderTrackRefs,
        bool playlistTrackRefs,
        bool trackTagRefs,
        bool setTracksRefs,
        bool markersRefs,
        bool coverCacheRefs,
        bool downloadedFileRefs,
        bool seedMapRefs,
      })
    >;
typedef $$SourceRefTableCreateCompanionBuilder = SourceRefCompanion Function({
  required String sourceId,
  required String trackId,
  required String kind,
  required String nativeId,
  Value<String?> url,
  Value<String?> pathRel,
  Value<String?> channel,
  Value<int?> durationMs,
  Value<String?> publishedAt,
  Value<String?> sha256,
  Value<String?> rawJson,
  required int observedAt,
  Value<int> priority,
  Value<int> isCanonical,
  Value<int> isCurrent,
  Value<int> rowid,
});
typedef $$SourceRefTableUpdateCompanionBuilder = SourceRefCompanion Function({
  Value<String> sourceId,
  Value<String> trackId,
  Value<String> kind,
  Value<String> nativeId,
  Value<String?> url,
  Value<String?> pathRel,
  Value<String?> channel,
  Value<int?> durationMs,
  Value<String?> publishedAt,
  Value<String?> sha256,
  Value<String?> rawJson,
  Value<int> observedAt,
  Value<int> priority,
  Value<int> isCanonical,
  Value<int> isCurrent,
  Value<int> rowid,
});

final class $$SourceRefTableReferences
    extends BaseReferences<_$LocalDatabase, $SourceRefTable, SourceRefData> {
  $$SourceRefTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('source_ref__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PlaylistsTable, List<Playlist>>
  _playlistsRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.playlists,
    aliasName: 'source_ref__source_id__playlists__source_ref_id',
  );

  $$PlaylistsTableProcessedTableManager get playlistsRefs {
    final manager = $$PlaylistsTableTableManager($_db, $_db.playlists).filter(
      (f) =>
          f.sourceRefId.sourceId.sqlEquals($_itemColumn<String>('source_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_playlistsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SourceRefTableFilterComposer
    extends Composer<_$LocalDatabase, $SourceRefTable> {
  $$SourceRefTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nativeId => $composableBuilder(
    column: $table.nativeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawJson => $composableBuilder(
    column: $table.rawJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isCanonical => $composableBuilder(
    column: $table.isCanonical,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isCurrent => $composableBuilder(
    column: $table.isCurrent,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> playlistsRefs(
    Expression<bool> Function($$PlaylistsTableFilterComposer f) f,
  ) {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.sourceRefId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SourceRefTableOrderingComposer
    extends Composer<_$LocalDatabase, $SourceRefTable> {
  $$SourceRefTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nativeId => $composableBuilder(
    column: $table.nativeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawJson => $composableBuilder(
    column: $table.rawJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isCanonical => $composableBuilder(
    column: $table.isCanonical,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isCurrent => $composableBuilder(
    column: $table.isCurrent,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SourceRefTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SourceRefTable> {
  $$SourceRefTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get nativeId =>
      $composableBuilder(column: $table.nativeId, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get pathRel =>
      $composableBuilder(column: $table.pathRel, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get rawJson =>
      $composableBuilder(column: $table.rawJson, builder: (column) => column);

  GeneratedColumn<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get isCanonical => $composableBuilder(
    column: $table.isCanonical,
    builder: (column) => column,
  );

  GeneratedColumn<int> get isCurrent =>
      $composableBuilder(column: $table.isCurrent, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> playlistsRefs<T extends Object>(
    Expression<T> Function($$PlaylistsTableAnnotationComposer a) f,
  ) {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.sourceRefId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SourceRefTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SourceRefTable,
          SourceRefData,
          $$SourceRefTableFilterComposer,
          $$SourceRefTableOrderingComposer,
          $$SourceRefTableAnnotationComposer,
          $$SourceRefTableCreateCompanionBuilder,
          $$SourceRefTableUpdateCompanionBuilder,
          (SourceRefData, $$SourceRefTableReferences),
          SourceRefData,
          PrefetchHooks Function({bool trackId, bool playlistsRefs})
        > {
  $$SourceRefTableTableManager(_$LocalDatabase db, $SourceRefTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SourceRefTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SourceRefTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SourceRefTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> nativeId = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> pathRel = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> publishedAt = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<String?> rawJson = const Value.absent(),
                Value<int> observedAt = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<int> isCanonical = const Value.absent(),
                Value<int> isCurrent = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SourceRefCompanion(
                sourceId: sourceId,
                trackId: trackId,
                kind: kind,
                nativeId: nativeId,
                url: url,
                pathRel: pathRel,
                channel: channel,
                durationMs: durationMs,
                publishedAt: publishedAt,
                sha256: sha256,
                rawJson: rawJson,
                observedAt: observedAt,
                priority: priority,
                isCanonical: isCanonical,
                isCurrent: isCurrent,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String trackId,
                required String kind,
                required String nativeId,
                Value<String?> url = const Value.absent(),
                Value<String?> pathRel = const Value.absent(),
                Value<String?> channel = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> publishedAt = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<String?> rawJson = const Value.absent(),
                required int observedAt,
                Value<int> priority = const Value.absent(),
                Value<int> isCanonical = const Value.absent(),
                Value<int> isCurrent = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SourceRefCompanion.insert(
                sourceId: sourceId,
                trackId: trackId,
                kind: kind,
                nativeId: nativeId,
                url: url,
                pathRel: pathRel,
                channel: channel,
                durationMs: durationMs,
                publishedAt: publishedAt,
                sha256: sha256,
                rawJson: rawJson,
                observedAt: observedAt,
                priority: priority,
                isCanonical: isCanonical,
                isCurrent: isCurrent,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SourceRefTable, SourceRefData>(table),
                  $$SourceRefTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false, playlistsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (playlistsRefs) db.playlists],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$SourceRefTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$SourceRefTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (playlistsRefs)
                    await $_getPrefetchedDataByColumns<
                      SourceRefData,
                      $SourceRefTable,
                      Playlist,
                      $PlaylistsTable
                    >(
                      currentTable: table,
                      referencedTable: $$SourceRefTableReferences
                          ._playlistsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SourceRefTableReferences(
                            db,
                            table,
                            p0,
                          ).playlistsRefs,
                      currentColumn: 'source_id',
                      referencedColumn: 'source_ref_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SourceRefTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SourceRefTable,
      SourceRefData,
      $$SourceRefTableFilterComposer,
      $$SourceRefTableOrderingComposer,
      $$SourceRefTableAnnotationComposer,
      $$SourceRefTableCreateCompanionBuilder,
      $$SourceRefTableUpdateCompanionBuilder,
      (SourceRefData, $$SourceRefTableReferences),
      SourceRefData,
      PrefetchHooks Function({bool trackId, bool playlistsRefs})
    >;
typedef $$TrackProvenanceTableCreateCompanionBuilder =
    TrackProvenanceCompanion Function({
      required String trackId,
      required String originKind,
      Value<String?> license,
      Value<String?> authorizationRef,
      Value<int?> acquiredAt,
      Value<int> rowid,
    });
typedef $$TrackProvenanceTableUpdateCompanionBuilder =
    TrackProvenanceCompanion Function({
      Value<String> trackId,
      Value<String> originKind,
      Value<String?> license,
      Value<String?> authorizationRef,
      Value<int?> acquiredAt,
      Value<int> rowid,
    });

final class $$TrackProvenanceTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $TrackProvenanceTable,
          TrackProvenanceData
        > {
  $$TrackProvenanceTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('track_provenance__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackProvenanceTableFilterComposer
    extends Composer<_$LocalDatabase, $TrackProvenanceTable> {
  $$TrackProvenanceTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get originKind => $composableBuilder(
    column: $table.originKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get license => $composableBuilder(
    column: $table.license,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authorizationRef => $composableBuilder(
    column: $table.authorizationRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackProvenanceTableOrderingComposer
    extends Composer<_$LocalDatabase, $TrackProvenanceTable> {
  $$TrackProvenanceTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get originKind => $composableBuilder(
    column: $table.originKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get license => $composableBuilder(
    column: $table.license,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authorizationRef => $composableBuilder(
    column: $table.authorizationRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackProvenanceTableAnnotationComposer
    extends Composer<_$LocalDatabase, $TrackProvenanceTable> {
  $$TrackProvenanceTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get originKind => $composableBuilder(
    column: $table.originKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get license =>
      $composableBuilder(column: $table.license, builder: (column) => column);

  GeneratedColumn<String> get authorizationRef => $composableBuilder(
    column: $table.authorizationRef,
    builder: (column) => column,
  );

  GeneratedColumn<int> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackProvenanceTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $TrackProvenanceTable,
          TrackProvenanceData,
          $$TrackProvenanceTableFilterComposer,
          $$TrackProvenanceTableOrderingComposer,
          $$TrackProvenanceTableAnnotationComposer,
          $$TrackProvenanceTableCreateCompanionBuilder,
          $$TrackProvenanceTableUpdateCompanionBuilder,
          (TrackProvenanceData, $$TrackProvenanceTableReferences),
          TrackProvenanceData,
          PrefetchHooks Function({bool trackId})
        > {
  $$TrackProvenanceTableTableManager(
    _$LocalDatabase db,
    $TrackProvenanceTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackProvenanceTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackProvenanceTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackProvenanceTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> originKind = const Value.absent(),
                Value<String?> license = const Value.absent(),
                Value<String?> authorizationRef = const Value.absent(),
                Value<int?> acquiredAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackProvenanceCompanion(
                trackId: trackId,
                originKind: originKind,
                license: license,
                authorizationRef: authorizationRef,
                acquiredAt: acquiredAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String originKind,
                Value<String?> license = const Value.absent(),
                Value<String?> authorizationRef = const Value.absent(),
                Value<int?> acquiredAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackProvenanceCompanion.insert(
                trackId: trackId,
                originKind: originKind,
                license: license,
                authorizationRef: authorizationRef,
                acquiredAt: acquiredAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrackProvenanceTable, TrackProvenanceData>(
                    table,
                  ),
                  $$TrackProvenanceTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$TrackProvenanceTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$TrackProvenanceTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$TrackProvenanceTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $TrackProvenanceTable,
      TrackProvenanceData,
      $$TrackProvenanceTableFilterComposer,
      $$TrackProvenanceTableOrderingComposer,
      $$TrackProvenanceTableAnnotationComposer,
      $$TrackProvenanceTableCreateCompanionBuilder,
      $$TrackProvenanceTableUpdateCompanionBuilder,
      (TrackProvenanceData, $$TrackProvenanceTableReferences),
      TrackProvenanceData,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$ChartSnapshotsTableCreateCompanionBuilder =
    ChartSnapshotsCompanion Function({
      required String id,
      required String chartType,
      required String regionCode,
      Value<String?> categoryId,
      required int fetchedAt,
      Value<String?> etag,
      Value<int> rowid,
    });
typedef $$ChartSnapshotsTableUpdateCompanionBuilder =
    ChartSnapshotsCompanion Function({
      Value<String> id,
      Value<String> chartType,
      Value<String> regionCode,
      Value<String?> categoryId,
      Value<int> fetchedAt,
      Value<String?> etag,
      Value<int> rowid,
    });

final class $$ChartSnapshotsTableReferences
    extends
        BaseReferences<_$LocalDatabase, $ChartSnapshotsTable, ChartSnapshot> {
  $$ChartSnapshotsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ChartEntriesTable, List<ChartEntry>>
  _chartEntriesRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.chartEntries,
    aliasName: 'chart_snapshots__id__chart_entries__snapshot_id',
  );

  $$ChartEntriesTableProcessedTableManager get chartEntriesRefs {
    final manager = $$ChartEntriesTableTableManager(
      $_db,
      $_db.chartEntries,
    ).filter((f) => f.snapshotId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chartEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChartSnapshotsTableFilterComposer
    extends Composer<_$LocalDatabase, $ChartSnapshotsTable> {
  $$ChartSnapshotsTableFilterComposer({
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

  ColumnFilters<String> get chartType => $composableBuilder(
    column: $table.chartType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get regionCode => $composableBuilder(
    column: $table.regionCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> chartEntriesRefs(
    Expression<bool> Function($$ChartEntriesTableFilterComposer f) f,
  ) {
    final $$ChartEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chartEntries,
      getReferencedColumn: (t) => t.snapshotId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChartEntriesTableFilterComposer(
            $db: $db,
            $table: $db.chartEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChartSnapshotsTableOrderingComposer
    extends Composer<_$LocalDatabase, $ChartSnapshotsTable> {
  $$ChartSnapshotsTableOrderingComposer({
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

  ColumnOrderings<String> get chartType => $composableBuilder(
    column: $table.chartType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get regionCode => $composableBuilder(
    column: $table.regionCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get etag => $composableBuilder(
    column: $table.etag,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChartSnapshotsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $ChartSnapshotsTable> {
  $$ChartSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get chartType =>
      $composableBuilder(column: $table.chartType, builder: (column) => column);

  GeneratedColumn<String> get regionCode => $composableBuilder(
    column: $table.regionCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumn<String> get etag =>
      $composableBuilder(column: $table.etag, builder: (column) => column);

  Expression<T> chartEntriesRefs<T extends Object>(
    Expression<T> Function($$ChartEntriesTableAnnotationComposer a) f,
  ) {
    final $$ChartEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chartEntries,
      getReferencedColumn: (t) => t.snapshotId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChartEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.chartEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChartSnapshotsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $ChartSnapshotsTable,
          ChartSnapshot,
          $$ChartSnapshotsTableFilterComposer,
          $$ChartSnapshotsTableOrderingComposer,
          $$ChartSnapshotsTableAnnotationComposer,
          $$ChartSnapshotsTableCreateCompanionBuilder,
          $$ChartSnapshotsTableUpdateCompanionBuilder,
          (ChartSnapshot, $$ChartSnapshotsTableReferences),
          ChartSnapshot,
          PrefetchHooks Function({bool chartEntriesRefs})
        > {
  $$ChartSnapshotsTableTableManager(
    _$LocalDatabase db,
    $ChartSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChartSnapshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChartSnapshotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChartSnapshotsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> chartType = const Value.absent(),
                Value<String> regionCode = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<int> fetchedAt = const Value.absent(),
                Value<String?> etag = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartSnapshotsCompanion(
                id: id,
                chartType: chartType,
                regionCode: regionCode,
                categoryId: categoryId,
                fetchedAt: fetchedAt,
                etag: etag,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String chartType,
                required String regionCode,
                Value<String?> categoryId = const Value.absent(),
                required int fetchedAt,
                Value<String?> etag = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartSnapshotsCompanion.insert(
                id: id,
                chartType: chartType,
                regionCode: regionCode,
                categoryId: categoryId,
                fetchedAt: fetchedAt,
                etag: etag,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChartSnapshotsTable, ChartSnapshot>(table),
                  $$ChartSnapshotsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({chartEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (chartEntriesRefs) db.chartEntries],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (chartEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                      ChartSnapshot,
                      $ChartSnapshotsTable,
                      ChartEntry,
                      $ChartEntriesTable
                    >(
                      currentTable: table,
                      referencedTable: $$ChartSnapshotsTableReferences
                          ._chartEntriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ChartSnapshotsTableReferences(
                            db,
                            table,
                            p0,
                          ).chartEntriesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'snapshot_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ChartSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $ChartSnapshotsTable,
      ChartSnapshot,
      $$ChartSnapshotsTableFilterComposer,
      $$ChartSnapshotsTableOrderingComposer,
      $$ChartSnapshotsTableAnnotationComposer,
      $$ChartSnapshotsTableCreateCompanionBuilder,
      $$ChartSnapshotsTableUpdateCompanionBuilder,
      (ChartSnapshot, $$ChartSnapshotsTableReferences),
      ChartSnapshot,
      PrefetchHooks Function({bool chartEntriesRefs})
    >;
typedef $$ChartEntriesTableCreateCompanionBuilder =
    ChartEntriesCompanion Function({
      required String snapshotId,
      required int rank,
      Value<int?> rankDelta,
      required String entityId,
      required String title,
      Value<String?> artistOrChannel,
      Value<String?> thumbnailUrl,
      Value<int> rowid,
    });
typedef $$ChartEntriesTableUpdateCompanionBuilder =
    ChartEntriesCompanion Function({
      Value<String> snapshotId,
      Value<int> rank,
      Value<int?> rankDelta,
      Value<String> entityId,
      Value<String> title,
      Value<String?> artistOrChannel,
      Value<String?> thumbnailUrl,
      Value<int> rowid,
    });

final class $$ChartEntriesTableReferences
    extends BaseReferences<_$LocalDatabase, $ChartEntriesTable, ChartEntry> {
  $$ChartEntriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChartSnapshotsTable _snapshotIdTable(_$LocalDatabase db) => db
      .chartSnapshots
      .createAlias('chart_entries__snapshot_id__chart_snapshots__id');

  $$ChartSnapshotsTableProcessedTableManager get snapshotId {
    final $_column = $_itemColumn<String>('snapshot_id')!;

    final manager = $$ChartSnapshotsTableTableManager(
      $_db,
      $_db.chartSnapshots,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_snapshotIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChartEntriesTableFilterComposer
    extends Composer<_$LocalDatabase, $ChartEntriesTable> {
  $$ChartEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rankDelta => $composableBuilder(
    column: $table.rankDelta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistOrChannel => $composableBuilder(
    column: $table.artistOrChannel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnFilters(column),
  );

  $$ChartSnapshotsTableFilterComposer get snapshotId {
    final $$ChartSnapshotsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.snapshotId,
      referencedTable: $db.chartSnapshots,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChartSnapshotsTableFilterComposer(
            $db: $db,
            $table: $db.chartSnapshots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChartEntriesTableOrderingComposer
    extends Composer<_$LocalDatabase, $ChartEntriesTable> {
  $$ChartEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rankDelta => $composableBuilder(
    column: $table.rankDelta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistOrChannel => $composableBuilder(
    column: $table.artistOrChannel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChartSnapshotsTableOrderingComposer get snapshotId {
    final $$ChartSnapshotsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.snapshotId,
      referencedTable: $db.chartSnapshots,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChartSnapshotsTableOrderingComposer(
            $db: $db,
            $table: $db.chartSnapshots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChartEntriesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $ChartEntriesTable> {
  $$ChartEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get rank =>
      $composableBuilder(column: $table.rank, builder: (column) => column);

  GeneratedColumn<int> get rankDelta =>
      $composableBuilder(column: $table.rankDelta, builder: (column) => column);

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artistOrChannel => $composableBuilder(
    column: $table.artistOrChannel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get thumbnailUrl => $composableBuilder(
    column: $table.thumbnailUrl,
    builder: (column) => column,
  );

  $$ChartSnapshotsTableAnnotationComposer get snapshotId {
    final $$ChartSnapshotsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.snapshotId,
      referencedTable: $db.chartSnapshots,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChartSnapshotsTableAnnotationComposer(
            $db: $db,
            $table: $db.chartSnapshots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChartEntriesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $ChartEntriesTable,
          ChartEntry,
          $$ChartEntriesTableFilterComposer,
          $$ChartEntriesTableOrderingComposer,
          $$ChartEntriesTableAnnotationComposer,
          $$ChartEntriesTableCreateCompanionBuilder,
          $$ChartEntriesTableUpdateCompanionBuilder,
          (ChartEntry, $$ChartEntriesTableReferences),
          ChartEntry,
          PrefetchHooks Function({bool snapshotId})
        > {
  $$ChartEntriesTableTableManager(_$LocalDatabase db, $ChartEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChartEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChartEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChartEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> snapshotId = const Value.absent(),
                Value<int> rank = const Value.absent(),
                Value<int?> rankDelta = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> artistOrChannel = const Value.absent(),
                Value<String?> thumbnailUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartEntriesCompanion(
                snapshotId: snapshotId,
                rank: rank,
                rankDelta: rankDelta,
                entityId: entityId,
                title: title,
                artistOrChannel: artistOrChannel,
                thumbnailUrl: thumbnailUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String snapshotId,
                required int rank,
                Value<int?> rankDelta = const Value.absent(),
                required String entityId,
                required String title,
                Value<String?> artistOrChannel = const Value.absent(),
                Value<String?> thumbnailUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChartEntriesCompanion.insert(
                snapshotId: snapshotId,
                rank: rank,
                rankDelta: rankDelta,
                entityId: entityId,
                title: title,
                artistOrChannel: artistOrChannel,
                thumbnailUrl: thumbnailUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChartEntriesTable, ChartEntry>(table),
                  $$ChartEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({snapshotId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (snapshotId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.snapshotId,
                        referencedTable: $$ChartEntriesTableReferences
                            ._snapshotIdTable(db),
                        referencedColumn: $$ChartEntriesTableReferences
                            ._snapshotIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChartEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $ChartEntriesTable,
      ChartEntry,
      $$ChartEntriesTableFilterComposer,
      $$ChartEntriesTableOrderingComposer,
      $$ChartEntriesTableAnnotationComposer,
      $$ChartEntriesTableCreateCompanionBuilder,
      $$ChartEntriesTableUpdateCompanionBuilder,
      (ChartEntry, $$ChartEntriesTableReferences),
      ChartEntry,
      PrefetchHooks Function({bool snapshotId})
    >;
typedef $$MediaMetricsTableCreateCompanionBuilder =
    MediaMetricsCompanion Function({
      required String entityId,
      Value<int?> viewCount,
      Value<int?> likeCount,
      Value<int?> commentCount,
      Value<int?> monthlyAudience,
      required int metricsUpdatedAt,
      Value<int> rowid,
    });
typedef $$MediaMetricsTableUpdateCompanionBuilder =
    MediaMetricsCompanion Function({
      Value<String> entityId,
      Value<int?> viewCount,
      Value<int?> likeCount,
      Value<int?> commentCount,
      Value<int?> monthlyAudience,
      Value<int> metricsUpdatedAt,
      Value<int> rowid,
    });

final class $$MediaMetricsTableReferences
    extends BaseReferences<_$LocalDatabase, $MediaMetricsTable, MediaMetric> {
  $$MediaMetricsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _entityIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('media_metrics__entity_id__tracks__track_id');

  $$TracksTableProcessedTableManager get entityId {
    final $_column = $_itemColumn<String>('entity_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_entityIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MediaMetricsTableFilterComposer
    extends Composer<_$LocalDatabase, $MediaMetricsTable> {
  $$MediaMetricsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get viewCount => $composableBuilder(
    column: $table.viewCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get likeCount => $composableBuilder(
    column: $table.likeCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get commentCount => $composableBuilder(
    column: $table.commentCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get monthlyAudience => $composableBuilder(
    column: $table.monthlyAudience,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get metricsUpdatedAt => $composableBuilder(
    column: $table.metricsUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get entityId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entityId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MediaMetricsTableOrderingComposer
    extends Composer<_$LocalDatabase, $MediaMetricsTable> {
  $$MediaMetricsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get viewCount => $composableBuilder(
    column: $table.viewCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get likeCount => $composableBuilder(
    column: $table.likeCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get commentCount => $composableBuilder(
    column: $table.commentCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get monthlyAudience => $composableBuilder(
    column: $table.monthlyAudience,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get metricsUpdatedAt => $composableBuilder(
    column: $table.metricsUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get entityId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entityId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MediaMetricsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $MediaMetricsTable> {
  $$MediaMetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get viewCount =>
      $composableBuilder(column: $table.viewCount, builder: (column) => column);

  GeneratedColumn<int> get likeCount =>
      $composableBuilder(column: $table.likeCount, builder: (column) => column);

  GeneratedColumn<int> get commentCount => $composableBuilder(
    column: $table.commentCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get monthlyAudience => $composableBuilder(
    column: $table.monthlyAudience,
    builder: (column) => column,
  );

  GeneratedColumn<int> get metricsUpdatedAt => $composableBuilder(
    column: $table.metricsUpdatedAt,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get entityId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.entityId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MediaMetricsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $MediaMetricsTable,
          MediaMetric,
          $$MediaMetricsTableFilterComposer,
          $$MediaMetricsTableOrderingComposer,
          $$MediaMetricsTableAnnotationComposer,
          $$MediaMetricsTableCreateCompanionBuilder,
          $$MediaMetricsTableUpdateCompanionBuilder,
          (MediaMetric, $$MediaMetricsTableReferences),
          MediaMetric,
          PrefetchHooks Function({bool entityId})
        > {
  $$MediaMetricsTableTableManager(_$LocalDatabase db, $MediaMetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaMetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaMetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaMetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityId = const Value.absent(),
                Value<int?> viewCount = const Value.absent(),
                Value<int?> likeCount = const Value.absent(),
                Value<int?> commentCount = const Value.absent(),
                Value<int?> monthlyAudience = const Value.absent(),
                Value<int> metricsUpdatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaMetricsCompanion(
                entityId: entityId,
                viewCount: viewCount,
                likeCount: likeCount,
                commentCount: commentCount,
                monthlyAudience: monthlyAudience,
                metricsUpdatedAt: metricsUpdatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityId,
                Value<int?> viewCount = const Value.absent(),
                Value<int?> likeCount = const Value.absent(),
                Value<int?> commentCount = const Value.absent(),
                Value<int?> monthlyAudience = const Value.absent(),
                required int metricsUpdatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MediaMetricsCompanion.insert(
                entityId: entityId,
                viewCount: viewCount,
                likeCount: likeCount,
                commentCount: commentCount,
                monthlyAudience: monthlyAudience,
                metricsUpdatedAt: metricsUpdatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MediaMetricsTable, MediaMetric>(table),
                  $$MediaMetricsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({entityId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (entityId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.entityId,
                        referencedTable: $$MediaMetricsTableReferences
                            ._entityIdTable(db),
                        referencedColumn: $$MediaMetricsTableReferences
                            ._entityIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MediaMetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $MediaMetricsTable,
      MediaMetric,
      $$MediaMetricsTableFilterComposer,
      $$MediaMetricsTableOrderingComposer,
      $$MediaMetricsTableAnnotationComposer,
      $$MediaMetricsTableCreateCompanionBuilder,
      $$MediaMetricsTableUpdateCompanionBuilder,
      (MediaMetric, $$MediaMetricsTableReferences),
      MediaMetric,
      PrefetchHooks Function({bool entityId})
    >;
typedef $$SyncStateTableCreateCompanionBuilder = SyncStateCompanion Function({
  required String syncKey,
  required int lastCursor,
  required int lastSyncedAt,
  required int ttlSeconds,
  Value<int> rowid,
});
typedef $$SyncStateTableUpdateCompanionBuilder = SyncStateCompanion Function({
  Value<String> syncKey,
  Value<int> lastCursor,
  Value<int> lastSyncedAt,
  Value<int> ttlSeconds,
  Value<int> rowid,
});

class $$SyncStateTableFilterComposer
    extends Composer<_$LocalDatabase, $SyncStateTable> {
  $$SyncStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get syncKey => $composableBuilder(
    column: $table.syncKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ttlSeconds => $composableBuilder(
    column: $table.ttlSeconds,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncStateTableOrderingComposer
    extends Composer<_$LocalDatabase, $SyncStateTable> {
  $$SyncStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get syncKey => $composableBuilder(
    column: $table.syncKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ttlSeconds => $composableBuilder(
    column: $table.ttlSeconds,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncStateTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SyncStateTable> {
  $$SyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get syncKey =>
      $composableBuilder(column: $table.syncKey, builder: (column) => column);

  GeneratedColumn<int> get lastCursor => $composableBuilder(
    column: $table.lastCursor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ttlSeconds => $composableBuilder(
    column: $table.ttlSeconds,
    builder: (column) => column,
  );
}

class $$SyncStateTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SyncStateTable,
          SyncStateData,
          $$SyncStateTableFilterComposer,
          $$SyncStateTableOrderingComposer,
          $$SyncStateTableAnnotationComposer,
          $$SyncStateTableCreateCompanionBuilder,
          $$SyncStateTableUpdateCompanionBuilder,
          (
            SyncStateData,
            BaseReferences<_$LocalDatabase, $SyncStateTable, SyncStateData>,
          ),
          SyncStateData,
          PrefetchHooks Function()
        > {
  $$SyncStateTableTableManager(_$LocalDatabase db, $SyncStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> syncKey = const Value.absent(),
                Value<int> lastCursor = const Value.absent(),
                Value<int> lastSyncedAt = const Value.absent(),
                Value<int> ttlSeconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncStateCompanion(
                syncKey: syncKey,
                lastCursor: lastCursor,
                lastSyncedAt: lastSyncedAt,
                ttlSeconds: ttlSeconds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String syncKey,
                required int lastCursor,
                required int lastSyncedAt,
                required int ttlSeconds,
                Value<int> rowid = const Value.absent(),
              }) => SyncStateCompanion.insert(
                syncKey: syncKey,
                lastCursor: lastCursor,
                lastSyncedAt: lastSyncedAt,
                ttlSeconds: ttlSeconds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncStateTable, SyncStateData>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $SyncStateTable,
                    SyncStateData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncStateTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SyncStateTable,
      SyncStateData,
      $$SyncStateTableFilterComposer,
      $$SyncStateTableOrderingComposer,
      $$SyncStateTableAnnotationComposer,
      $$SyncStateTableCreateCompanionBuilder,
      $$SyncStateTableUpdateCompanionBuilder,
      (
        SyncStateData,
        BaseReferences<_$LocalDatabase, $SyncStateTable, SyncStateData>,
      ),
      SyncStateData,
      PrefetchHooks Function()
    >;
typedef $$FieldAssertionTableCreateCompanionBuilder =
    FieldAssertionCompanion Function({
      required String assertionId,
      required String trackId,
      required String field,
      Value<String?> valueJson,
      required String origin,
      required double confidence,
      required int observedAt,
      Value<String?> deviceId,
      Value<int?> baseVersion,
      Value<int> superseded,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$FieldAssertionTableUpdateCompanionBuilder =
    FieldAssertionCompanion Function({
      Value<String> assertionId,
      Value<String> trackId,
      Value<String> field,
      Value<String?> valueJson,
      Value<String> origin,
      Value<double> confidence,
      Value<int> observedAt,
      Value<String?> deviceId,
      Value<int?> baseVersion,
      Value<int> superseded,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$FieldAssertionTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $FieldAssertionTable,
          FieldAssertionData
        > {
  $$FieldAssertionTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('field_assertion__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$FieldEffectiveTable, List<FieldEffectiveData>>
  _fieldEffectiveRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.fieldEffective,
    aliasName: 'field_assertion__assertion_id__field_effective__assertion_id',
  );

  $$FieldEffectiveTableProcessedTableManager get fieldEffectiveRefs {
    final manager = $$FieldEffectiveTableTableManager($_db, $_db.fieldEffective)
        .filter(
          (f) => f.assertionId.assertionId.sqlEquals(
            $_itemColumn<String>('assertion_id')!,
          ),
        );

    final cache = $_typedResult.readTableOrNull(_fieldEffectiveRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TrackTagTable, List<TrackTagData>>
  _trackTagRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.trackTag,
    aliasName: 'field_assertion__assertion_id__track_tag__assertion_id',
  );

  $$TrackTagTableProcessedTableManager get trackTagRefs {
    final manager = $$TrackTagTableTableManager($_db, $_db.trackTag).filter(
      (f) => f.assertionId.assertionId.sqlEquals(
        $_itemColumn<String>('assertion_id')!,
      ),
    );

    final cache = $_typedResult.readTableOrNull(_trackTagRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MarkersTable, List<Marker>> _markersRefsTable(
    _$LocalDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.markers,
    aliasName: 'field_assertion__assertion_id__markers__assertion_id',
  );

  $$MarkersTableProcessedTableManager get markersRefs {
    final manager = $$MarkersTableTableManager($_db, $_db.markers).filter(
      (f) => f.assertionId.assertionId.sqlEquals(
        $_itemColumn<String>('assertion_id')!,
      ),
    );

    final cache = $_typedResult.readTableOrNull(_markersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$FieldAssertionTableFilterComposer
    extends Composer<_$LocalDatabase, $FieldAssertionTable> {
  $$FieldAssertionTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assertionId => $composableBuilder(
    column: $table.assertionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get superseded => $composableBuilder(
    column: $table.superseded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> fieldEffectiveRefs(
    Expression<bool> Function($$FieldEffectiveTableFilterComposer f) f,
  ) {
    final $$FieldEffectiveTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldEffective,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldEffectiveTableFilterComposer(
            $db: $db,
            $table: $db.fieldEffective,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> trackTagRefs(
    Expression<bool> Function($$TrackTagTableFilterComposer f) f,
  ) {
    final $$TrackTagTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableFilterComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> markersRefs(
    Expression<bool> Function($$MarkersTableFilterComposer f) f,
  ) {
    final $$MarkersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.markers,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MarkersTableFilterComposer(
            $db: $db,
            $table: $db.markers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FieldAssertionTableOrderingComposer
    extends Composer<_$LocalDatabase, $FieldAssertionTable> {
  $$FieldAssertionTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assertionId => $composableBuilder(
    column: $table.assertionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get superseded => $composableBuilder(
    column: $table.superseded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FieldAssertionTableAnnotationComposer
    extends Composer<_$LocalDatabase, $FieldAssertionTable> {
  $$FieldAssertionTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assertionId => $composableBuilder(
    column: $table.assertionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get superseded => $composableBuilder(
    column: $table.superseded,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> fieldEffectiveRefs<T extends Object>(
    Expression<T> Function($$FieldEffectiveTableAnnotationComposer a) f,
  ) {
    final $$FieldEffectiveTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldEffective,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldEffectiveTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldEffective,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> trackTagRefs<T extends Object>(
    Expression<T> Function($$TrackTagTableAnnotationComposer a) f,
  ) {
    final $$TrackTagTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableAnnotationComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> markersRefs<T extends Object>(
    Expression<T> Function($$MarkersTableAnnotationComposer a) f,
  ) {
    final $$MarkersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.markers,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MarkersTableAnnotationComposer(
            $db: $db,
            $table: $db.markers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FieldAssertionTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $FieldAssertionTable,
          FieldAssertionData,
          $$FieldAssertionTableFilterComposer,
          $$FieldAssertionTableOrderingComposer,
          $$FieldAssertionTableAnnotationComposer,
          $$FieldAssertionTableCreateCompanionBuilder,
          $$FieldAssertionTableUpdateCompanionBuilder,
          (FieldAssertionData, $$FieldAssertionTableReferences),
          FieldAssertionData,
          PrefetchHooks Function({
            bool trackId,
            bool fieldEffectiveRefs,
            bool trackTagRefs,
            bool markersRefs,
          })
        > {
  $$FieldAssertionTableTableManager(
    _$LocalDatabase db,
    $FieldAssertionTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FieldAssertionTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FieldAssertionTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FieldAssertionTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> assertionId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String?> valueJson = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<int> observedAt = const Value.absent(),
                Value<String?> deviceId = const Value.absent(),
                Value<int?> baseVersion = const Value.absent(),
                Value<int> superseded = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FieldAssertionCompanion(
                assertionId: assertionId,
                trackId: trackId,
                field: field,
                valueJson: valueJson,
                origin: origin,
                confidence: confidence,
                observedAt: observedAt,
                deviceId: deviceId,
                baseVersion: baseVersion,
                superseded: superseded,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String assertionId,
                required String trackId,
                required String field,
                Value<String?> valueJson = const Value.absent(),
                required String origin,
                required double confidence,
                required int observedAt,
                Value<String?> deviceId = const Value.absent(),
                Value<int?> baseVersion = const Value.absent(),
                Value<int> superseded = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => FieldAssertionCompanion.insert(
                assertionId: assertionId,
                trackId: trackId,
                field: field,
                valueJson: valueJson,
                origin: origin,
                confidence: confidence,
                observedAt: observedAt,
                deviceId: deviceId,
                baseVersion: baseVersion,
                superseded: superseded,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FieldAssertionTable, FieldAssertionData>(table),
                  $$FieldAssertionTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                trackId = false,
                fieldEffectiveRefs = false,
                trackTagRefs = false,
                markersRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (fieldEffectiveRefs) db.fieldEffective,
                    if (trackTagRefs) db.trackTag,
                    if (markersRefs) db.markers,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (trackId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.trackId,
                            referencedTable: $$FieldAssertionTableReferences
                                ._trackIdTable(db),
                            referencedColumn: $$FieldAssertionTableReferences
                                ._trackIdTable(db)
                                .trackId,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (fieldEffectiveRefs)
                        await $_getPrefetchedDataByColumns<
                          FieldAssertionData,
                          $FieldAssertionTable,
                          FieldEffectiveData,
                          $FieldEffectiveTable
                        >(
                          currentTable: table,
                          referencedTable: $$FieldAssertionTableReferences
                              ._fieldEffectiveRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FieldAssertionTableReferences(
                                db,
                                table,
                                p0,
                              ).fieldEffectiveRefs,
                          currentColumn: 'assertion_id',
                          referencedColumn: 'assertion_id',
                          typedResults: items,
                        ),
                      if (trackTagRefs)
                        await $_getPrefetchedDataByColumns<
                          FieldAssertionData,
                          $FieldAssertionTable,
                          TrackTagData,
                          $TrackTagTable
                        >(
                          currentTable: table,
                          referencedTable: $$FieldAssertionTableReferences
                              ._trackTagRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FieldAssertionTableReferences(
                                db,
                                table,
                                p0,
                              ).trackTagRefs,
                          currentColumn: 'assertion_id',
                          referencedColumn: 'assertion_id',
                          typedResults: items,
                        ),
                      if (markersRefs)
                        await $_getPrefetchedDataByColumns<
                          FieldAssertionData,
                          $FieldAssertionTable,
                          Marker,
                          $MarkersTable
                        >(
                          currentTable: table,
                          referencedTable: $$FieldAssertionTableReferences
                              ._markersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FieldAssertionTableReferences(
                                db,
                                table,
                                p0,
                              ).markersRefs,
                          currentColumn: 'assertion_id',
                          referencedColumn: 'assertion_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$FieldAssertionTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $FieldAssertionTable,
      FieldAssertionData,
      $$FieldAssertionTableFilterComposer,
      $$FieldAssertionTableOrderingComposer,
      $$FieldAssertionTableAnnotationComposer,
      $$FieldAssertionTableCreateCompanionBuilder,
      $$FieldAssertionTableUpdateCompanionBuilder,
      (FieldAssertionData, $$FieldAssertionTableReferences),
      FieldAssertionData,
      PrefetchHooks Function({
        bool trackId,
        bool fieldEffectiveRefs,
        bool trackTagRefs,
        bool markersRefs,
      })
    >;
typedef $$FieldEffectiveTableCreateCompanionBuilder =
    FieldEffectiveCompanion Function({
      required String trackId,
      required String field,
      Value<String?> valueJson,
      required String origin,
      required double confidence,
      Value<String?> assertionId,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$FieldEffectiveTableUpdateCompanionBuilder =
    FieldEffectiveCompanion Function({
      Value<String> trackId,
      Value<String> field,
      Value<String?> valueJson,
      Value<String> origin,
      Value<double> confidence,
      Value<String?> assertionId,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$FieldEffectiveTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $FieldEffectiveTable,
          FieldEffectiveData
        > {
  $$FieldEffectiveTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('field_effective__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $FieldAssertionTable _assertionIdTable(_$LocalDatabase db) =>
      db.fieldAssertion.createAlias(
        'field_effective__assertion_id__field_assertion__assertion_id',
      );

  $$FieldAssertionTableProcessedTableManager? get assertionId {
    final $_column = $_itemColumn<String>('assertion_id');
    if ($_column == null) return null;
    final manager = $$FieldAssertionTableTableManager(
      $_db,
      $_db.fieldAssertion,
    ).filter((f) => f.assertionId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_assertionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$FieldEffectiveTableFilterComposer
    extends Composer<_$LocalDatabase, $FieldEffectiveTable> {
  $$FieldEffectiveTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableFilterComposer get assertionId {
    final $$FieldAssertionTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableFilterComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FieldEffectiveTableOrderingComposer
    extends Composer<_$LocalDatabase, $FieldEffectiveTable> {
  $$FieldEffectiveTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableOrderingComposer get assertionId {
    final $$FieldAssertionTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableOrderingComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FieldEffectiveTableAnnotationComposer
    extends Composer<_$LocalDatabase, $FieldEffectiveTable> {
  $$FieldEffectiveTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableAnnotationComposer get assertionId {
    final $$FieldAssertionTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FieldEffectiveTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $FieldEffectiveTable,
          FieldEffectiveData,
          $$FieldEffectiveTableFilterComposer,
          $$FieldEffectiveTableOrderingComposer,
          $$FieldEffectiveTableAnnotationComposer,
          $$FieldEffectiveTableCreateCompanionBuilder,
          $$FieldEffectiveTableUpdateCompanionBuilder,
          (FieldEffectiveData, $$FieldEffectiveTableReferences),
          FieldEffectiveData,
          PrefetchHooks Function({bool trackId, bool assertionId})
        > {
  $$FieldEffectiveTableTableManager(
    _$LocalDatabase db,
    $FieldEffectiveTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FieldEffectiveTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FieldEffectiveTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FieldEffectiveTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String?> valueJson = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String?> assertionId = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FieldEffectiveCompanion(
                trackId: trackId,
                field: field,
                valueJson: valueJson,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String field,
                Value<String?> valueJson = const Value.absent(),
                required String origin,
                required double confidence,
                Value<String?> assertionId = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FieldEffectiveCompanion.insert(
                trackId: trackId,
                field: field,
                valueJson: valueJson,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FieldEffectiveTable, FieldEffectiveData>(table),
                  $$FieldEffectiveTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false, assertionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$FieldEffectiveTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$FieldEffectiveTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }
                    if (assertionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.assertionId,
                        referencedTable: $$FieldEffectiveTableReferences
                            ._assertionIdTable(db),
                        referencedColumn: $$FieldEffectiveTableReferences
                            ._assertionIdTable(db)
                            .assertionId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$FieldEffectiveTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $FieldEffectiveTable,
      FieldEffectiveData,
      $$FieldEffectiveTableFilterComposer,
      $$FieldEffectiveTableOrderingComposer,
      $$FieldEffectiveTableAnnotationComposer,
      $$FieldEffectiveTableCreateCompanionBuilder,
      $$FieldEffectiveTableUpdateCompanionBuilder,
      (FieldEffectiveData, $$FieldEffectiveTableReferences),
      FieldEffectiveData,
      PrefetchHooks Function({bool trackId, bool assertionId})
    >;
typedef $$ConflictEventTableCreateCompanionBuilder =
    ConflictEventCompanion Function({
      required String conflictId,
      Value<String?> trackId,
      Value<String?> field,
      Value<String?> winnerAssertionId,
      Value<String?> loserAssertionIds,
      Value<String?> loserValues,
      required String reason,
      required int detectedAt,
      Value<int> resolved,
      Value<String?> resolution,
      Value<String?> resolvedBy,
      Value<int?> resolvedAt,
      Value<int> rowid,
    });
typedef $$ConflictEventTableUpdateCompanionBuilder =
    ConflictEventCompanion Function({
      Value<String> conflictId,
      Value<String?> trackId,
      Value<String?> field,
      Value<String?> winnerAssertionId,
      Value<String?> loserAssertionIds,
      Value<String?> loserValues,
      Value<String> reason,
      Value<int> detectedAt,
      Value<int> resolved,
      Value<String?> resolution,
      Value<String?> resolvedBy,
      Value<int?> resolvedAt,
      Value<int> rowid,
    });

final class $$ConflictEventTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $ConflictEventTable,
          ConflictEventData
        > {
  $$ConflictEventTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('conflict_event__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager? get trackId {
    final $_column = $_itemColumn<String>('track_id');
    if ($_column == null) return null;
    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ConflictEventTableFilterComposer
    extends Composer<_$LocalDatabase, $ConflictEventTable> {
  $$ConflictEventTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get conflictId => $composableBuilder(
    column: $table.conflictId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get winnerAssertionId => $composableBuilder(
    column: $table.winnerAssertionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loserAssertionIds => $composableBuilder(
    column: $table.loserAssertionIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loserValues => $composableBuilder(
    column: $table.loserValues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get detectedAt => $composableBuilder(
    column: $table.detectedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolvedBy => $composableBuilder(
    column: $table.resolvedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConflictEventTableOrderingComposer
    extends Composer<_$LocalDatabase, $ConflictEventTable> {
  $$ConflictEventTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get conflictId => $composableBuilder(
    column: $table.conflictId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get winnerAssertionId => $composableBuilder(
    column: $table.winnerAssertionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loserAssertionIds => $composableBuilder(
    column: $table.loserAssertionIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loserValues => $composableBuilder(
    column: $table.loserValues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get detectedAt => $composableBuilder(
    column: $table.detectedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolved => $composableBuilder(
    column: $table.resolved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolvedBy => $composableBuilder(
    column: $table.resolvedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConflictEventTableAnnotationComposer
    extends Composer<_$LocalDatabase, $ConflictEventTable> {
  $$ConflictEventTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get conflictId => $composableBuilder(
    column: $table.conflictId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get winnerAssertionId => $composableBuilder(
    column: $table.winnerAssertionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loserAssertionIds => $composableBuilder(
    column: $table.loserAssertionIds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loserValues => $composableBuilder(
    column: $table.loserValues,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<int> get detectedAt => $composableBuilder(
    column: $table.detectedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resolved =>
      $composableBuilder(column: $table.resolved, builder: (column) => column);

  GeneratedColumn<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => column,
  );

  GeneratedColumn<String> get resolvedBy => $composableBuilder(
    column: $table.resolvedBy,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resolvedAt => $composableBuilder(
    column: $table.resolvedAt,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConflictEventTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $ConflictEventTable,
          ConflictEventData,
          $$ConflictEventTableFilterComposer,
          $$ConflictEventTableOrderingComposer,
          $$ConflictEventTableAnnotationComposer,
          $$ConflictEventTableCreateCompanionBuilder,
          $$ConflictEventTableUpdateCompanionBuilder,
          (ConflictEventData, $$ConflictEventTableReferences),
          ConflictEventData,
          PrefetchHooks Function({bool trackId})
        > {
  $$ConflictEventTableTableManager(
    _$LocalDatabase db,
    $ConflictEventTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConflictEventTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConflictEventTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConflictEventTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> conflictId = const Value.absent(),
                Value<String?> trackId = const Value.absent(),
                Value<String?> field = const Value.absent(),
                Value<String?> winnerAssertionId = const Value.absent(),
                Value<String?> loserAssertionIds = const Value.absent(),
                Value<String?> loserValues = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> detectedAt = const Value.absent(),
                Value<int> resolved = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<String?> resolvedBy = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConflictEventCompanion(
                conflictId: conflictId,
                trackId: trackId,
                field: field,
                winnerAssertionId: winnerAssertionId,
                loserAssertionIds: loserAssertionIds,
                loserValues: loserValues,
                reason: reason,
                detectedAt: detectedAt,
                resolved: resolved,
                resolution: resolution,
                resolvedBy: resolvedBy,
                resolvedAt: resolvedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String conflictId,
                Value<String?> trackId = const Value.absent(),
                Value<String?> field = const Value.absent(),
                Value<String?> winnerAssertionId = const Value.absent(),
                Value<String?> loserAssertionIds = const Value.absent(),
                Value<String?> loserValues = const Value.absent(),
                required String reason,
                required int detectedAt,
                Value<int> resolved = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<String?> resolvedBy = const Value.absent(),
                Value<int?> resolvedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConflictEventCompanion.insert(
                conflictId: conflictId,
                trackId: trackId,
                field: field,
                winnerAssertionId: winnerAssertionId,
                loserAssertionIds: loserAssertionIds,
                loserValues: loserValues,
                reason: reason,
                detectedAt: detectedAt,
                resolved: resolved,
                resolution: resolution,
                resolvedBy: resolvedBy,
                resolvedAt: resolvedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConflictEventTable, ConflictEventData>(table),
                  $$ConflictEventTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$ConflictEventTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$ConflictEventTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ConflictEventTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $ConflictEventTable,
      ConflictEventData,
      $$ConflictEventTableFilterComposer,
      $$ConflictEventTableOrderingComposer,
      $$ConflictEventTableAnnotationComposer,
      $$ConflictEventTableCreateCompanionBuilder,
      $$ConflictEventTableUpdateCompanionBuilder,
      (ConflictEventData, $$ConflictEventTableReferences),
      ConflictEventData,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$DeviceSyncStateTableCreateCompanionBuilder =
    DeviceSyncStateCompanion Function({
      Value<int> id,
      Value<String> mode,
      Value<String?> stateJsonPath,
      Value<String?> stateJsonSha256,
      Value<String?> prefsKey,
      Value<String?> prefsSha256,
      Value<String?> engineDbPath,
      Value<int?> lastSeedAt,
      Value<int?> lastCompareAt,
      Value<String?> note,
    });
typedef $$DeviceSyncStateTableUpdateCompanionBuilder =
    DeviceSyncStateCompanion Function({
      Value<int> id,
      Value<String> mode,
      Value<String?> stateJsonPath,
      Value<String?> stateJsonSha256,
      Value<String?> prefsKey,
      Value<String?> prefsSha256,
      Value<String?> engineDbPath,
      Value<int?> lastSeedAt,
      Value<int?> lastCompareAt,
      Value<String?> note,
    });

class $$DeviceSyncStateTableFilterComposer
    extends Composer<_$LocalDatabase, $DeviceSyncStateTable> {
  $$DeviceSyncStateTableFilterComposer({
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

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stateJsonPath => $composableBuilder(
    column: $table.stateJsonPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stateJsonSha256 => $composableBuilder(
    column: $table.stateJsonSha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prefsKey => $composableBuilder(
    column: $table.prefsKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prefsSha256 => $composableBuilder(
    column: $table.prefsSha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get engineDbPath => $composableBuilder(
    column: $table.engineDbPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSeedAt => $composableBuilder(
    column: $table.lastSeedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCompareAt => $composableBuilder(
    column: $table.lastCompareAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DeviceSyncStateTableOrderingComposer
    extends Composer<_$LocalDatabase, $DeviceSyncStateTable> {
  $$DeviceSyncStateTableOrderingComposer({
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

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stateJsonPath => $composableBuilder(
    column: $table.stateJsonPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stateJsonSha256 => $composableBuilder(
    column: $table.stateJsonSha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prefsKey => $composableBuilder(
    column: $table.prefsKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prefsSha256 => $composableBuilder(
    column: $table.prefsSha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get engineDbPath => $composableBuilder(
    column: $table.engineDbPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSeedAt => $composableBuilder(
    column: $table.lastSeedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCompareAt => $composableBuilder(
    column: $table.lastCompareAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DeviceSyncStateTableAnnotationComposer
    extends Composer<_$LocalDatabase, $DeviceSyncStateTable> {
  $$DeviceSyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get stateJsonPath => $composableBuilder(
    column: $table.stateJsonPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stateJsonSha256 => $composableBuilder(
    column: $table.stateJsonSha256,
    builder: (column) => column,
  );

  GeneratedColumn<String> get prefsKey =>
      $composableBuilder(column: $table.prefsKey, builder: (column) => column);

  GeneratedColumn<String> get prefsSha256 => $composableBuilder(
    column: $table.prefsSha256,
    builder: (column) => column,
  );

  GeneratedColumn<String> get engineDbPath => $composableBuilder(
    column: $table.engineDbPath,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSeedAt => $composableBuilder(
    column: $table.lastSeedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastCompareAt => $composableBuilder(
    column: $table.lastCompareAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$DeviceSyncStateTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $DeviceSyncStateTable,
          DeviceSyncStateData,
          $$DeviceSyncStateTableFilterComposer,
          $$DeviceSyncStateTableOrderingComposer,
          $$DeviceSyncStateTableAnnotationComposer,
          $$DeviceSyncStateTableCreateCompanionBuilder,
          $$DeviceSyncStateTableUpdateCompanionBuilder,
          (
            DeviceSyncStateData,
            BaseReferences<
              _$LocalDatabase,
              $DeviceSyncStateTable,
              DeviceSyncStateData
            >,
          ),
          DeviceSyncStateData,
          PrefetchHooks Function()
        > {
  $$DeviceSyncStateTableTableManager(
    _$LocalDatabase db,
    $DeviceSyncStateTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeviceSyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeviceSyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeviceSyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String?> stateJsonPath = const Value.absent(),
                Value<String?> stateJsonSha256 = const Value.absent(),
                Value<String?> prefsKey = const Value.absent(),
                Value<String?> prefsSha256 = const Value.absent(),
                Value<String?> engineDbPath = const Value.absent(),
                Value<int?> lastSeedAt = const Value.absent(),
                Value<int?> lastCompareAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => DeviceSyncStateCompanion(
                id: id,
                mode: mode,
                stateJsonPath: stateJsonPath,
                stateJsonSha256: stateJsonSha256,
                prefsKey: prefsKey,
                prefsSha256: prefsSha256,
                engineDbPath: engineDbPath,
                lastSeedAt: lastSeedAt,
                lastCompareAt: lastCompareAt,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String?> stateJsonPath = const Value.absent(),
                Value<String?> stateJsonSha256 = const Value.absent(),
                Value<String?> prefsKey = const Value.absent(),
                Value<String?> prefsSha256 = const Value.absent(),
                Value<String?> engineDbPath = const Value.absent(),
                Value<int?> lastSeedAt = const Value.absent(),
                Value<int?> lastCompareAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => DeviceSyncStateCompanion.insert(
                id: id,
                mode: mode,
                stateJsonPath: stateJsonPath,
                stateJsonSha256: stateJsonSha256,
                prefsKey: prefsKey,
                prefsSha256: prefsSha256,
                engineDbPath: engineDbPath,
                lastSeedAt: lastSeedAt,
                lastCompareAt: lastCompareAt,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DeviceSyncStateTable, DeviceSyncStateData>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalDatabase,
                    $DeviceSyncStateTable,
                    DeviceSyncStateData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DeviceSyncStateTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $DeviceSyncStateTable,
      DeviceSyncStateData,
      $$DeviceSyncStateTableFilterComposer,
      $$DeviceSyncStateTableOrderingComposer,
      $$DeviceSyncStateTableAnnotationComposer,
      $$DeviceSyncStateTableCreateCompanionBuilder,
      $$DeviceSyncStateTableUpdateCompanionBuilder,
      (
        DeviceSyncStateData,
        BaseReferences<
          _$LocalDatabase,
          $DeviceSyncStateTable,
          DeviceSyncStateData
        >,
      ),
      DeviceSyncStateData,
      PrefetchHooks Function()
    >;
typedef $$FolderTrackTableCreateCompanionBuilder =
    FolderTrackCompanion Function({
      required int folderId,
      required String trackId,
      Value<int> position,
      Value<int> rowid,
    });
typedef $$FolderTrackTableUpdateCompanionBuilder =
    FolderTrackCompanion Function({
      Value<int> folderId,
      Value<String> trackId,
      Value<int> position,
      Value<int> rowid,
    });

final class $$FolderTrackTableReferences
    extends
        BaseReferences<_$LocalDatabase, $FolderTrackTable, FolderTrackData> {
  $$FolderTrackTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $FoldersTable _folderIdTable(_$LocalDatabase db) =>
      db.folders.createAlias('folder_track__folder_id__folders__id');

  $$FoldersTableProcessedTableManager get folderId {
    final $_column = $_itemColumn<int>('folder_id')!;

    final manager = $$FoldersTableTableManager(
      $_db,
      $_db.folders,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_folderIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('folder_track__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$FolderTrackTableFilterComposer
    extends Composer<_$LocalDatabase, $FolderTrackTable> {
  $$FolderTrackTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  $$FoldersTableFilterComposer get folderId {
    final $$FoldersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableFilterComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FolderTrackTableOrderingComposer
    extends Composer<_$LocalDatabase, $FolderTrackTable> {
  $$FolderTrackTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  $$FoldersTableOrderingComposer get folderId {
    final $$FoldersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableOrderingComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FolderTrackTableAnnotationComposer
    extends Composer<_$LocalDatabase, $FolderTrackTable> {
  $$FolderTrackTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  $$FoldersTableAnnotationComposer get folderId {
    final $$FoldersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.folders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FoldersTableAnnotationComposer(
            $db: $db,
            $table: $db.folders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FolderTrackTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $FolderTrackTable,
          FolderTrackData,
          $$FolderTrackTableFilterComposer,
          $$FolderTrackTableOrderingComposer,
          $$FolderTrackTableAnnotationComposer,
          $$FolderTrackTableCreateCompanionBuilder,
          $$FolderTrackTableUpdateCompanionBuilder,
          (FolderTrackData, $$FolderTrackTableReferences),
          FolderTrackData,
          PrefetchHooks Function({bool folderId, bool trackId})
        > {
  $$FolderTrackTableTableManager(_$LocalDatabase db, $FolderTrackTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FolderTrackTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FolderTrackTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FolderTrackTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> folderId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FolderTrackCompanion(
                folderId: folderId,
                trackId: trackId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int folderId,
                required String trackId,
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FolderTrackCompanion.insert(
                folderId: folderId,
                trackId: trackId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FolderTrackTable, FolderTrackData>(table),
                  $$FolderTrackTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({folderId = false, trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (folderId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.folderId,
                        referencedTable: $$FolderTrackTableReferences
                            ._folderIdTable(db),
                        referencedColumn: $$FolderTrackTableReferences
                            ._folderIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$FolderTrackTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$FolderTrackTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$FolderTrackTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $FolderTrackTable,
      FolderTrackData,
      $$FolderTrackTableFilterComposer,
      $$FolderTrackTableOrderingComposer,
      $$FolderTrackTableAnnotationComposer,
      $$FolderTrackTableCreateCompanionBuilder,
      $$FolderTrackTableUpdateCompanionBuilder,
      (FolderTrackData, $$FolderTrackTableReferences),
      FolderTrackData,
      PrefetchHooks Function({bool folderId, bool trackId})
    >;
typedef $$PlaylistsTableCreateCompanionBuilder = PlaylistsCompanion Function({
  required String playlistId,
  required String title,
  Value<String?> description,
  Value<String> kind,
  Value<String?> sourceUrl,
  Value<String?> sourceRefId,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$PlaylistsTableUpdateCompanionBuilder = PlaylistsCompanion Function({
  Value<String> playlistId,
  Value<String> title,
  Value<String?> description,
  Value<String> kind,
  Value<String?> sourceUrl,
  Value<String?> sourceRefId,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<int> rowid,
});

final class $$PlaylistsTableReferences
    extends BaseReferences<_$LocalDatabase, $PlaylistsTable, Playlist> {
  $$PlaylistsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SourceRefTable _sourceRefIdTable(_$LocalDatabase db) => db.sourceRef
      .createAlias('playlists__source_ref_id__source_ref__source_id');

  $$SourceRefTableProcessedTableManager? get sourceRefId {
    final $_column = $_itemColumn<String>('source_ref_id');
    if ($_column == null) return null;
    final manager = $$SourceRefTableTableManager(
      $_db,
      $_db.sourceRef,
    ).filter((f) => f.sourceId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceRefIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PlaylistTrackTable, List<PlaylistTrackData>>
  _playlistTrackRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.playlistTrack,
    aliasName: 'playlists__playlist_id__playlist_track__playlist_id',
  );

  $$PlaylistTrackTableProcessedTableManager get playlistTrackRefs {
    final manager = $$PlaylistTrackTableTableManager($_db, $_db.playlistTrack)
        .filter(
          (f) => f.playlistId.playlistId.sqlEquals(
            $_itemColumn<String>('playlist_id')!,
          ),
        );

    final cache = $_typedResult.readTableOrNull(_playlistTrackRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SmartRulesTable, List<SmartRule>>
  _smartRulesRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.smartRules,
    aliasName: 'playlists__playlist_id__smart_rules__playlist_id',
  );

  $$SmartRulesTableProcessedTableManager get smartRulesRefs {
    final manager = $$SmartRulesTableTableManager($_db, $_db.smartRules).filter(
      (f) => f.playlistId.playlistId.sqlEquals(
        $_itemColumn<String>('playlist_id')!,
      ),
    );

    final cache = $_typedResult.readTableOrNull(_smartRulesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PlaylistsTableFilterComposer
    extends Composer<_$LocalDatabase, $PlaylistsTable> {
  $$PlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SourceRefTableFilterComposer get sourceRefId {
    final $$SourceRefTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceRefId,
      referencedTable: $db.sourceRef,
      getReferencedColumn: (t) => t.sourceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SourceRefTableFilterComposer(
            $db: $db,
            $table: $db.sourceRef,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> playlistTrackRefs(
    Expression<bool> Function($$PlaylistTrackTableFilterComposer f) f,
  ) {
    final $$PlaylistTrackTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlistTrack,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistTrackTableFilterComposer(
            $db: $db,
            $table: $db.playlistTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> smartRulesRefs(
    Expression<bool> Function($$SmartRulesTableFilterComposer f) f,
  ) {
    final $$SmartRulesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.smartRules,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SmartRulesTableFilterComposer(
            $db: $db,
            $table: $db.smartRules,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PlaylistsTableOrderingComposer
    extends Composer<_$LocalDatabase, $PlaylistsTable> {
  $$PlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SourceRefTableOrderingComposer get sourceRefId {
    final $$SourceRefTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceRefId,
      referencedTable: $db.sourceRef,
      getReferencedColumn: (t) => t.sourceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SourceRefTableOrderingComposer(
            $db: $db,
            $table: $db.sourceRef,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $PlaylistsTable> {
  $$PlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  $$SourceRefTableAnnotationComposer get sourceRefId {
    final $$SourceRefTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceRefId,
      referencedTable: $db.sourceRef,
      getReferencedColumn: (t) => t.sourceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SourceRefTableAnnotationComposer(
            $db: $db,
            $table: $db.sourceRef,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> playlistTrackRefs<T extends Object>(
    Expression<T> Function($$PlaylistTrackTableAnnotationComposer a) f,
  ) {
    final $$PlaylistTrackTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlistTrack,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistTrackTableAnnotationComposer(
            $db: $db,
            $table: $db.playlistTrack,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> smartRulesRefs<T extends Object>(
    Expression<T> Function($$SmartRulesTableAnnotationComposer a) f,
  ) {
    final $$SmartRulesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.smartRules,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SmartRulesTableAnnotationComposer(
            $db: $db,
            $table: $db.smartRules,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PlaylistsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $PlaylistsTable,
          Playlist,
          $$PlaylistsTableFilterComposer,
          $$PlaylistsTableOrderingComposer,
          $$PlaylistsTableAnnotationComposer,
          $$PlaylistsTableCreateCompanionBuilder,
          $$PlaylistsTableUpdateCompanionBuilder,
          (Playlist, $$PlaylistsTableReferences),
          Playlist,
          PrefetchHooks Function({
            bool sourceRefId,
            bool playlistTrackRefs,
            bool smartRulesRefs,
          })
        > {
  $$PlaylistsTableTableManager(_$LocalDatabase db, $PlaylistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> playlistId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> sourceRefId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion(
                playlistId: playlistId,
                title: title,
                description: description,
                kind: kind,
                sourceUrl: sourceUrl,
                sourceRefId: sourceRefId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String playlistId,
                required String title,
                Value<String?> description = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> sourceRefId = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion.insert(
                playlistId: playlistId,
                title: title,
                description: description,
                kind: kind,
                sourceUrl: sourceUrl,
                sourceRefId: sourceRefId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistsTable, Playlist>(table),
                  $$PlaylistsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sourceRefId = false,
                playlistTrackRefs = false,
                smartRulesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (playlistTrackRefs) db.playlistTrack,
                    if (smartRulesRefs) db.smartRules,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sourceRefId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.sourceRefId,
                            referencedTable: $$PlaylistsTableReferences
                                ._sourceRefIdTable(db),
                            referencedColumn: $$PlaylistsTableReferences
                                ._sourceRefIdTable(db)
                                .sourceId,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (playlistTrackRefs)
                        await $_getPrefetchedDataByColumns<
                          Playlist,
                          $PlaylistsTable,
                          PlaylistTrackData,
                          $PlaylistTrackTable
                        >(
                          currentTable: table,
                          referencedTable: $$PlaylistsTableReferences
                              ._playlistTrackRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PlaylistsTableReferences(
                                db,
                                table,
                                p0,
                              ).playlistTrackRefs,
                          currentColumn: 'playlist_id',
                          referencedColumn: 'playlist_id',
                          typedResults: items,
                        ),
                      if (smartRulesRefs)
                        await $_getPrefetchedDataByColumns<
                          Playlist,
                          $PlaylistsTable,
                          SmartRule,
                          $SmartRulesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PlaylistsTableReferences
                              ._smartRulesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PlaylistsTableReferences(
                                db,
                                table,
                                p0,
                              ).smartRulesRefs,
                          currentColumn: 'playlist_id',
                          referencedColumn: 'playlist_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $PlaylistsTable,
      Playlist,
      $$PlaylistsTableFilterComposer,
      $$PlaylistsTableOrderingComposer,
      $$PlaylistsTableAnnotationComposer,
      $$PlaylistsTableCreateCompanionBuilder,
      $$PlaylistsTableUpdateCompanionBuilder,
      (Playlist, $$PlaylistsTableReferences),
      Playlist,
      PrefetchHooks Function({
        bool sourceRefId,
        bool playlistTrackRefs,
        bool smartRulesRefs,
      })
    >;
typedef $$PlaylistTrackTableCreateCompanionBuilder =
    PlaylistTrackCompanion Function({
      required String playlistId,
      required String trackId,
      required int position,
      required int originalPosition,
      Value<int?> addedAt,
      Value<String?> addedBy,
      Value<int> rowid,
    });
typedef $$PlaylistTrackTableUpdateCompanionBuilder =
    PlaylistTrackCompanion Function({
      Value<String> playlistId,
      Value<String> trackId,
      Value<int> position,
      Value<int> originalPosition,
      Value<int?> addedAt,
      Value<String?> addedBy,
      Value<int> rowid,
    });

final class $$PlaylistTrackTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $PlaylistTrackTable,
          PlaylistTrackData
        > {
  $$PlaylistTrackTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PlaylistsTable _playlistIdTable(_$LocalDatabase db) => db.playlists
      .createAlias('playlist_track__playlist_id__playlists__playlist_id');

  $$PlaylistsTableProcessedTableManager get playlistId {
    final $_column = $_itemColumn<String>('playlist_id')!;

    final manager = $$PlaylistsTableTableManager(
      $_db,
      $_db.playlists,
    ).filter((f) => f.playlistId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_playlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('playlist_track__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PlaylistTrackTableFilterComposer
    extends Composer<_$LocalDatabase, $PlaylistTrackTable> {
  $$PlaylistTrackTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originalPosition => $composableBuilder(
    column: $table.originalPosition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get addedBy => $composableBuilder(
    column: $table.addedBy,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistsTableFilterComposer get playlistId {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistTrackTableOrderingComposer
    extends Composer<_$LocalDatabase, $PlaylistTrackTable> {
  $$PlaylistTrackTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originalPosition => $composableBuilder(
    column: $table.originalPosition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get addedBy => $composableBuilder(
    column: $table.addedBy,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistsTableOrderingComposer get playlistId {
    final $$PlaylistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableOrderingComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistTrackTableAnnotationComposer
    extends Composer<_$LocalDatabase, $PlaylistTrackTable> {
  $$PlaylistTrackTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get originalPosition => $composableBuilder(
    column: $table.originalPosition,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get addedBy =>
      $composableBuilder(column: $table.addedBy, builder: (column) => column);

  $$PlaylistsTableAnnotationComposer get playlistId {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistTrackTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $PlaylistTrackTable,
          PlaylistTrackData,
          $$PlaylistTrackTableFilterComposer,
          $$PlaylistTrackTableOrderingComposer,
          $$PlaylistTrackTableAnnotationComposer,
          $$PlaylistTrackTableCreateCompanionBuilder,
          $$PlaylistTrackTableUpdateCompanionBuilder,
          (PlaylistTrackData, $$PlaylistTrackTableReferences),
          PlaylistTrackData,
          PrefetchHooks Function({bool playlistId, bool trackId})
        > {
  $$PlaylistTrackTableTableManager(
    _$LocalDatabase db,
    $PlaylistTrackTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistTrackTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistTrackTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistTrackTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> playlistId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> originalPosition = const Value.absent(),
                Value<int?> addedAt = const Value.absent(),
                Value<String?> addedBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistTrackCompanion(
                playlistId: playlistId,
                trackId: trackId,
                position: position,
                originalPosition: originalPosition,
                addedAt: addedAt,
                addedBy: addedBy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String playlistId,
                required String trackId,
                required int position,
                required int originalPosition,
                Value<int?> addedAt = const Value.absent(),
                Value<String?> addedBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistTrackCompanion.insert(
                playlistId: playlistId,
                trackId: trackId,
                position: position,
                originalPosition: originalPosition,
                addedAt: addedAt,
                addedBy: addedBy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistTrackTable, PlaylistTrackData>(table),
                  $$PlaylistTrackTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({playlistId = false, trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (playlistId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.playlistId,
                        referencedTable: $$PlaylistTrackTableReferences
                            ._playlistIdTable(db),
                        referencedColumn: $$PlaylistTrackTableReferences
                            ._playlistIdTable(db)
                            .playlistId,
                      ) as T;
                    }
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$PlaylistTrackTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$PlaylistTrackTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PlaylistTrackTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $PlaylistTrackTable,
      PlaylistTrackData,
      $$PlaylistTrackTableFilterComposer,
      $$PlaylistTrackTableOrderingComposer,
      $$PlaylistTrackTableAnnotationComposer,
      $$PlaylistTrackTableCreateCompanionBuilder,
      $$PlaylistTrackTableUpdateCompanionBuilder,
      (PlaylistTrackData, $$PlaylistTrackTableReferences),
      PlaylistTrackData,
      PrefetchHooks Function({bool playlistId, bool trackId})
    >;
typedef $$TagsTableCreateCompanionBuilder = TagsCompanion Function({
  required String tagId,
  required String namespace,
  required String label,
  Value<String?> color,
  Value<int> rowid,
});
typedef $$TagsTableUpdateCompanionBuilder = TagsCompanion Function({
  Value<String> tagId,
  Value<String> namespace,
  Value<String> label,
  Value<String?> color,
  Value<int> rowid,
});

final class $$TagsTableReferences
    extends BaseReferences<_$LocalDatabase, $TagsTable, Tag> {
  $$TagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TrackTagTable, List<TrackTagData>>
  _trackTagRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.trackTag,
    aliasName: 'tags__tag_id__track_tag__tag_id',
  );

  $$TrackTagTableProcessedTableManager get trackTagRefs {
    final manager = $$TrackTagTableTableManager(
      $_db,
      $_db.trackTag,
    ).filter((f) => f.tagId.tagId.sqlEquals($_itemColumn<String>('tag_id')!));

    final cache = $_typedResult.readTableOrNull(_trackTagRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TagsTableFilterComposer extends Composer<_$LocalDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get namespace => $composableBuilder(
    column: $table.namespace,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> trackTagRefs(
    Expression<bool> Function($$TrackTagTableFilterComposer f) f,
  ) {
    final $$TrackTagTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableFilterComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableOrderingComposer
    extends Composer<_$LocalDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tagId => $composableBuilder(
    column: $table.tagId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get namespace => $composableBuilder(
    column: $table.namespace,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tagId =>
      $composableBuilder(column: $table.tagId, builder: (column) => column);

  GeneratedColumn<String> get namespace =>
      $composableBuilder(column: $table.namespace, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  Expression<T> trackTagRefs<T extends Object>(
    Expression<T> Function($$TrackTagTableAnnotationComposer a) f,
  ) {
    final $$TrackTagTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.trackTag,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackTagTableAnnotationComposer(
            $db: $db,
            $table: $db.trackTag,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $TagsTable,
          Tag,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (Tag, $$TagsTableReferences),
          Tag,
          PrefetchHooks Function({bool trackTagRefs})
        > {
  $$TagsTableTableManager(_$LocalDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> tagId = const Value.absent(),
                Value<String> namespace = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion(
                tagId: tagId,
                namespace: namespace,
                label: label,
                color: color,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String tagId,
                required String namespace,
                required String label,
                Value<String?> color = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion.insert(
                tagId: tagId,
                namespace: namespace,
                label: label,
                color: color,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, Tag>(table),
                  $$TagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackTagRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (trackTagRefs) db.trackTag],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (trackTagRefs)
                    await $_getPrefetchedDataByColumns<
                      Tag,
                      $TagsTable,
                      TrackTagData,
                      $TrackTagTable
                    >(
                      currentTable: table,
                      referencedTable: $$TagsTableReferences._trackTagRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$TagsTableReferences(db, table, p0).trackTagRefs,
                      currentColumn: 'tag_id',
                      referencedColumn: 'tag_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $TagsTable,
      Tag,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (Tag, $$TagsTableReferences),
      Tag,
      PrefetchHooks Function({bool trackTagRefs})
    >;
typedef $$TrackTagTableCreateCompanionBuilder = TrackTagCompanion Function({
  required String trackId,
  required String tagId,
  Value<String?> origin,
  Value<double?> confidence,
  Value<String?> assertionId,
  required int createdAt,
  Value<int> rowid,
});
typedef $$TrackTagTableUpdateCompanionBuilder = TrackTagCompanion Function({
  Value<String> trackId,
  Value<String> tagId,
  Value<String?> origin,
  Value<double?> confidence,
  Value<String?> assertionId,
  Value<int> createdAt,
  Value<int> rowid,
});

final class $$TrackTagTableReferences
    extends BaseReferences<_$LocalDatabase, $TrackTagTable, TrackTagData> {
  $$TrackTagTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('track_tag__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TagsTable _tagIdTable(_$LocalDatabase db) =>
      db.tags.createAlias('track_tag__tag_id__tags__tag_id');

  $$TagsTableProcessedTableManager get tagId {
    final $_column = $_itemColumn<String>('tag_id')!;

    final manager = $$TagsTableTableManager(
      $_db,
      $_db.tags,
    ).filter((f) => f.tagId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_tagIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $FieldAssertionTable _assertionIdTable(_$LocalDatabase db) => db
      .fieldAssertion
      .createAlias('track_tag__assertion_id__field_assertion__assertion_id');

  $$FieldAssertionTableProcessedTableManager? get assertionId {
    final $_column = $_itemColumn<String>('assertion_id');
    if ($_column == null) return null;
    final manager = $$FieldAssertionTableTableManager(
      $_db,
      $_db.fieldAssertion,
    ).filter((f) => f.assertionId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_assertionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackTagTableFilterComposer
    extends Composer<_$LocalDatabase, $TrackTagTable> {
  $$TrackTagTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableFilterComposer get tagId {
    final $$TagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableFilterComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableFilterComposer get assertionId {
    final $$FieldAssertionTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableFilterComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackTagTableOrderingComposer
    extends Composer<_$LocalDatabase, $TrackTagTable> {
  $$TrackTagTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableOrderingComposer get tagId {
    final $$TagsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableOrderingComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableOrderingComposer get assertionId {
    final $$FieldAssertionTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableOrderingComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackTagTableAnnotationComposer
    extends Composer<_$LocalDatabase, $TrackTagTable> {
  $$TrackTagTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableAnnotationComposer get tagId {
    final $$TagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableAnnotationComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableAnnotationComposer get assertionId {
    final $$FieldAssertionTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackTagTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $TrackTagTable,
          TrackTagData,
          $$TrackTagTableFilterComposer,
          $$TrackTagTableOrderingComposer,
          $$TrackTagTableAnnotationComposer,
          $$TrackTagTableCreateCompanionBuilder,
          $$TrackTagTableUpdateCompanionBuilder,
          (TrackTagData, $$TrackTagTableReferences),
          TrackTagData,
          PrefetchHooks Function({bool trackId, bool tagId, bool assertionId})
        > {
  $$TrackTagTableTableManager(_$LocalDatabase db, $TrackTagTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackTagTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackTagTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackTagTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> tagId = const Value.absent(),
                Value<String?> origin = const Value.absent(),
                Value<double?> confidence = const Value.absent(),
                Value<String?> assertionId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackTagCompanion(
                trackId: trackId,
                tagId: tagId,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String tagId,
                Value<String?> origin = const Value.absent(),
                Value<double?> confidence = const Value.absent(),
                Value<String?> assertionId = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => TrackTagCompanion.insert(
                trackId: trackId,
                tagId: tagId,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrackTagTable, TrackTagData>(table),
                  $$TrackTagTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({trackId = false, tagId = false, assertionId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (trackId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.trackId,
                            referencedTable: $$TrackTagTableReferences
                                ._trackIdTable(db),
                            referencedColumn: $$TrackTagTableReferences
                                ._trackIdTable(db)
                                .trackId,
                          ) as T;
                        }
                        if (tagId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.tagId,
                            referencedTable: $$TrackTagTableReferences
                                ._tagIdTable(db),
                            referencedColumn: $$TrackTagTableReferences
                                ._tagIdTable(db)
                                .tagId,
                          ) as T;
                        }
                        if (assertionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.assertionId,
                            referencedTable: $$TrackTagTableReferences
                                ._assertionIdTable(db),
                            referencedColumn: $$TrackTagTableReferences
                                ._assertionIdTable(db)
                                .assertionId,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$TrackTagTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $TrackTagTable,
      TrackTagData,
      $$TrackTagTableFilterComposer,
      $$TrackTagTableOrderingComposer,
      $$TrackTagTableAnnotationComposer,
      $$TrackTagTableCreateCompanionBuilder,
      $$TrackTagTableUpdateCompanionBuilder,
      (TrackTagData, $$TrackTagTableReferences),
      TrackTagData,
      PrefetchHooks Function({bool trackId, bool tagId, bool assertionId})
    >;
typedef $$SmartRulesTableCreateCompanionBuilder = SmartRulesCompanion Function({
  required String ruleId,
  required String playlistId,
  required String field,
  required String op,
  required String valueJson,
  Value<String> joinOp,
  Value<int> negate,
  required int sortOrder,
  Value<int> enabled,
  Value<int> rowid,
});
typedef $$SmartRulesTableUpdateCompanionBuilder = SmartRulesCompanion Function({
  Value<String> ruleId,
  Value<String> playlistId,
  Value<String> field,
  Value<String> op,
  Value<String> valueJson,
  Value<String> joinOp,
  Value<int> negate,
  Value<int> sortOrder,
  Value<int> enabled,
  Value<int> rowid,
});

final class $$SmartRulesTableReferences
    extends BaseReferences<_$LocalDatabase, $SmartRulesTable, SmartRule> {
  $$SmartRulesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PlaylistsTable _playlistIdTable(_$LocalDatabase db) => db.playlists
      .createAlias('smart_rules__playlist_id__playlists__playlist_id');

  $$PlaylistsTableProcessedTableManager get playlistId {
    final $_column = $_itemColumn<String>('playlist_id')!;

    final manager = $$PlaylistsTableTableManager(
      $_db,
      $_db.playlists,
    ).filter((f) => f.playlistId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_playlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SmartRulesTableFilterComposer
    extends Composer<_$LocalDatabase, $SmartRulesTable> {
  $$SmartRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ruleId => $composableBuilder(
    column: $table.ruleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get joinOp => $composableBuilder(
    column: $table.joinOp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get negate => $composableBuilder(
    column: $table.negate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistsTableFilterComposer get playlistId {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SmartRulesTableOrderingComposer
    extends Composer<_$LocalDatabase, $SmartRulesTable> {
  $$SmartRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ruleId => $composableBuilder(
    column: $table.ruleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get joinOp => $composableBuilder(
    column: $table.joinOp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get negate => $composableBuilder(
    column: $table.negate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistsTableOrderingComposer get playlistId {
    final $$PlaylistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableOrderingComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SmartRulesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SmartRulesTable> {
  $$SmartRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ruleId =>
      $composableBuilder(column: $table.ruleId, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<String> get joinOp =>
      $composableBuilder(column: $table.joinOp, builder: (column) => column);

  GeneratedColumn<int> get negate =>
      $composableBuilder(column: $table.negate, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  $$PlaylistsTableAnnotationComposer get playlistId {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SmartRulesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SmartRulesTable,
          SmartRule,
          $$SmartRulesTableFilterComposer,
          $$SmartRulesTableOrderingComposer,
          $$SmartRulesTableAnnotationComposer,
          $$SmartRulesTableCreateCompanionBuilder,
          $$SmartRulesTableUpdateCompanionBuilder,
          (SmartRule, $$SmartRulesTableReferences),
          SmartRule,
          PrefetchHooks Function({bool playlistId})
        > {
  $$SmartRulesTableTableManager(_$LocalDatabase db, $SmartRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SmartRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SmartRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SmartRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ruleId = const Value.absent(),
                Value<String> playlistId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<String> valueJson = const Value.absent(),
                Value<String> joinOp = const Value.absent(),
                Value<int> negate = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SmartRulesCompanion(
                ruleId: ruleId,
                playlistId: playlistId,
                field: field,
                op: op,
                valueJson: valueJson,
                joinOp: joinOp,
                negate: negate,
                sortOrder: sortOrder,
                enabled: enabled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ruleId,
                required String playlistId,
                required String field,
                required String op,
                required String valueJson,
                Value<String> joinOp = const Value.absent(),
                Value<int> negate = const Value.absent(),
                required int sortOrder,
                Value<int> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SmartRulesCompanion.insert(
                ruleId: ruleId,
                playlistId: playlistId,
                field: field,
                op: op,
                valueJson: valueJson,
                joinOp: joinOp,
                negate: negate,
                sortOrder: sortOrder,
                enabled: enabled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SmartRulesTable, SmartRule>(table),
                  $$SmartRulesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({playlistId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (playlistId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.playlistId,
                        referencedTable: $$SmartRulesTableReferences
                            ._playlistIdTable(db),
                        referencedColumn: $$SmartRulesTableReferences
                            ._playlistIdTable(db)
                            .playlistId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SmartRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SmartRulesTable,
      SmartRule,
      $$SmartRulesTableFilterComposer,
      $$SmartRulesTableOrderingComposer,
      $$SmartRulesTableAnnotationComposer,
      $$SmartRulesTableCreateCompanionBuilder,
      $$SmartRulesTableUpdateCompanionBuilder,
      (SmartRule, $$SmartRulesTableReferences),
      SmartRule,
      PrefetchHooks Function({bool playlistId})
    >;
typedef $$SetsTableCreateCompanionBuilder = SetsCompanion Function({
  required String setId,
  required String name,
  Value<String?> notes,
  Value<int?> targetDurationMs,
  required int createdAt,
  required int updatedAt,
  Value<int?> deletedAt,
  Value<String?> exportPathRel,
  Value<int> rowid,
});
typedef $$SetsTableUpdateCompanionBuilder = SetsCompanion Function({
  Value<String> setId,
  Value<String> name,
  Value<String?> notes,
  Value<int?> targetDurationMs,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> deletedAt,
  Value<String?> exportPathRel,
  Value<int> rowid,
});

final class $$SetsTableReferences
    extends BaseReferences<_$LocalDatabase, $SetsTable, DJSet> {
  $$SetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SetTracksTable, List<DJSetTrack>>
  _setTracksRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.setTracks,
    aliasName: 'sets__set_id__set_track__set_id',
  );

  $$SetTracksTableProcessedTableManager get setTracksRefs {
    final manager = $$SetTracksTableTableManager(
      $_db,
      $_db.setTracks,
    ).filter((f) => f.setId.setId.sqlEquals($_itemColumn<String>('set_id')!));

    final cache = $_typedResult.readTableOrNull(_setTracksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SetsTableFilterComposer extends Composer<_$LocalDatabase, $SetsTable> {
  $$SetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get setId => $composableBuilder(
    column: $table.setId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetDurationMs => $composableBuilder(
    column: $table.targetDurationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exportPathRel => $composableBuilder(
    column: $table.exportPathRel,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> setTracksRefs(
    Expression<bool> Function($$SetTracksTableFilterComposer f) f,
  ) {
    final $$SetTracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setId,
      referencedTable: $db.setTracks,
      getReferencedColumn: (t) => t.setId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetTracksTableFilterComposer(
            $db: $db,
            $table: $db.setTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SetsTableOrderingComposer
    extends Composer<_$LocalDatabase, $SetsTable> {
  $$SetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get setId => $composableBuilder(
    column: $table.setId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetDurationMs => $composableBuilder(
    column: $table.targetDurationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exportPathRel => $composableBuilder(
    column: $table.exportPathRel,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SetsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SetsTable> {
  $$SetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get setId =>
      $composableBuilder(column: $table.setId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get targetDurationMs => $composableBuilder(
    column: $table.targetDurationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get exportPathRel => $composableBuilder(
    column: $table.exportPathRel,
    builder: (column) => column,
  );

  Expression<T> setTracksRefs<T extends Object>(
    Expression<T> Function($$SetTracksTableAnnotationComposer a) f,
  ) {
    final $$SetTracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setId,
      referencedTable: $db.setTracks,
      getReferencedColumn: (t) => t.setId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetTracksTableAnnotationComposer(
            $db: $db,
            $table: $db.setTracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SetsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SetsTable,
          DJSet,
          $$SetsTableFilterComposer,
          $$SetsTableOrderingComposer,
          $$SetsTableAnnotationComposer,
          $$SetsTableCreateCompanionBuilder,
          $$SetsTableUpdateCompanionBuilder,
          (DJSet, $$SetsTableReferences),
          DJSet,
          PrefetchHooks Function({bool setTracksRefs})
        > {
  $$SetsTableTableManager(_$LocalDatabase db, $SetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> setId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int?> targetDurationMs = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<String?> exportPathRel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetsCompanion(
                setId: setId,
                name: name,
                notes: notes,
                targetDurationMs: targetDurationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                exportPathRel: exportPathRel,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String setId,
                required String name,
                Value<String?> notes = const Value.absent(),
                Value<int?> targetDurationMs = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<String?> exportPathRel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetsCompanion.insert(
                setId: setId,
                name: name,
                notes: notes,
                targetDurationMs: targetDurationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                exportPathRel: exportPathRel,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetsTable, DJSet>(table),
                  $$SetsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({setTracksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (setTracksRefs) db.setTracks],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (setTracksRefs)
                    await $_getPrefetchedDataByColumns<
                      DJSet,
                      $SetsTable,
                      DJSetTrack,
                      $SetTracksTable
                    >(
                      currentTable: table,
                      referencedTable: $$SetsTableReferences
                          ._setTracksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SetsTableReferences(db, table, p0).setTracksRefs,
                      currentColumn: 'set_id',
                      referencedColumn: 'set_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SetsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SetsTable,
      DJSet,
      $$SetsTableFilterComposer,
      $$SetsTableOrderingComposer,
      $$SetsTableAnnotationComposer,
      $$SetsTableCreateCompanionBuilder,
      $$SetsTableUpdateCompanionBuilder,
      (DJSet, $$SetsTableReferences),
      DJSet,
      PrefetchHooks Function({bool setTracksRefs})
    >;
typedef $$SetTracksTableCreateCompanionBuilder = SetTracksCompanion Function({
  required String setId,
  required String trackId,
  required int position,
  Value<int> entryMs,
  Value<int?> exitMs,
  Value<double?> deltaBpm,
  Value<String?> camelotFrom,
  Value<String?> camelotTo,
  Value<double?> compatibility,
  Value<double?> energyFrom,
  Value<double?> energyTo,
  Value<String?> transitionNote,
  Value<int?> addedAt,
  Value<int> rowid,
});
typedef $$SetTracksTableUpdateCompanionBuilder = SetTracksCompanion Function({
  Value<String> setId,
  Value<String> trackId,
  Value<int> position,
  Value<int> entryMs,
  Value<int?> exitMs,
  Value<double?> deltaBpm,
  Value<String?> camelotFrom,
  Value<String?> camelotTo,
  Value<double?> compatibility,
  Value<double?> energyFrom,
  Value<double?> energyTo,
  Value<String?> transitionNote,
  Value<int?> addedAt,
  Value<int> rowid,
});

final class $$SetTracksTableReferences
    extends BaseReferences<_$LocalDatabase, $SetTracksTable, DJSetTrack> {
  $$SetTracksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SetsTable _setIdTable(_$LocalDatabase db) =>
      db.sets.createAlias('set_track__set_id__sets__set_id');

  $$SetsTableProcessedTableManager get setId {
    final $_column = $_itemColumn<String>('set_id')!;

    final manager = $$SetsTableTableManager(
      $_db,
      $_db.sets,
    ).filter((f) => f.setId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_setIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('set_track__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SetTracksTableFilterComposer
    extends Composer<_$LocalDatabase, $SetTracksTable> {
  $$SetTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get entryMs => $composableBuilder(
    column: $table.entryMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exitMs => $composableBuilder(
    column: $table.exitMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get deltaBpm => $composableBuilder(
    column: $table.deltaBpm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get camelotFrom => $composableBuilder(
    column: $table.camelotFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get camelotTo => $composableBuilder(
    column: $table.camelotTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get compatibility => $composableBuilder(
    column: $table.compatibility,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get energyFrom => $composableBuilder(
    column: $table.energyFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get energyTo => $composableBuilder(
    column: $table.energyTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transitionNote => $composableBuilder(
    column: $table.transitionNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SetsTableFilterComposer get setId {
    final $$SetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setId,
      referencedTable: $db.sets,
      getReferencedColumn: (t) => t.setId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetsTableFilterComposer(
            $db: $db,
            $table: $db.sets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetTracksTableOrderingComposer
    extends Composer<_$LocalDatabase, $SetTracksTable> {
  $$SetTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get entryMs => $composableBuilder(
    column: $table.entryMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exitMs => $composableBuilder(
    column: $table.exitMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get deltaBpm => $composableBuilder(
    column: $table.deltaBpm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get camelotFrom => $composableBuilder(
    column: $table.camelotFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get camelotTo => $composableBuilder(
    column: $table.camelotTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get compatibility => $composableBuilder(
    column: $table.compatibility,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get energyFrom => $composableBuilder(
    column: $table.energyFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get energyTo => $composableBuilder(
    column: $table.energyTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transitionNote => $composableBuilder(
    column: $table.transitionNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SetsTableOrderingComposer get setId {
    final $$SetsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setId,
      referencedTable: $db.sets,
      getReferencedColumn: (t) => t.setId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetsTableOrderingComposer(
            $db: $db,
            $table: $db.sets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetTracksTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SetTracksTable> {
  $$SetTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get entryMs =>
      $composableBuilder(column: $table.entryMs, builder: (column) => column);

  GeneratedColumn<int> get exitMs =>
      $composableBuilder(column: $table.exitMs, builder: (column) => column);

  GeneratedColumn<double> get deltaBpm =>
      $composableBuilder(column: $table.deltaBpm, builder: (column) => column);

  GeneratedColumn<String> get camelotFrom => $composableBuilder(
    column: $table.camelotFrom,
    builder: (column) => column,
  );

  GeneratedColumn<String> get camelotTo =>
      $composableBuilder(column: $table.camelotTo, builder: (column) => column);

  GeneratedColumn<double> get compatibility => $composableBuilder(
    column: $table.compatibility,
    builder: (column) => column,
  );

  GeneratedColumn<double> get energyFrom => $composableBuilder(
    column: $table.energyFrom,
    builder: (column) => column,
  );

  GeneratedColumn<double> get energyTo =>
      $composableBuilder(column: $table.energyTo, builder: (column) => column);

  GeneratedColumn<String> get transitionNote => $composableBuilder(
    column: $table.transitionNote,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  $$SetsTableAnnotationComposer get setId {
    final $$SetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setId,
      referencedTable: $db.sets,
      getReferencedColumn: (t) => t.setId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetsTableAnnotationComposer(
            $db: $db,
            $table: $db.sets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetTracksTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SetTracksTable,
          DJSetTrack,
          $$SetTracksTableFilterComposer,
          $$SetTracksTableOrderingComposer,
          $$SetTracksTableAnnotationComposer,
          $$SetTracksTableCreateCompanionBuilder,
          $$SetTracksTableUpdateCompanionBuilder,
          (DJSetTrack, $$SetTracksTableReferences),
          DJSetTrack,
          PrefetchHooks Function({bool setId, bool trackId})
        > {
  $$SetTracksTableTableManager(_$LocalDatabase db, $SetTracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> setId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> entryMs = const Value.absent(),
                Value<int?> exitMs = const Value.absent(),
                Value<double?> deltaBpm = const Value.absent(),
                Value<String?> camelotFrom = const Value.absent(),
                Value<String?> camelotTo = const Value.absent(),
                Value<double?> compatibility = const Value.absent(),
                Value<double?> energyFrom = const Value.absent(),
                Value<double?> energyTo = const Value.absent(),
                Value<String?> transitionNote = const Value.absent(),
                Value<int?> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetTracksCompanion(
                setId: setId,
                trackId: trackId,
                position: position,
                entryMs: entryMs,
                exitMs: exitMs,
                deltaBpm: deltaBpm,
                camelotFrom: camelotFrom,
                camelotTo: camelotTo,
                compatibility: compatibility,
                energyFrom: energyFrom,
                energyTo: energyTo,
                transitionNote: transitionNote,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String setId,
                required String trackId,
                required int position,
                Value<int> entryMs = const Value.absent(),
                Value<int?> exitMs = const Value.absent(),
                Value<double?> deltaBpm = const Value.absent(),
                Value<String?> camelotFrom = const Value.absent(),
                Value<String?> camelotTo = const Value.absent(),
                Value<double?> compatibility = const Value.absent(),
                Value<double?> energyFrom = const Value.absent(),
                Value<double?> energyTo = const Value.absent(),
                Value<String?> transitionNote = const Value.absent(),
                Value<int?> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetTracksCompanion.insert(
                setId: setId,
                trackId: trackId,
                position: position,
                entryMs: entryMs,
                exitMs: exitMs,
                deltaBpm: deltaBpm,
                camelotFrom: camelotFrom,
                camelotTo: camelotTo,
                compatibility: compatibility,
                energyFrom: energyFrom,
                energyTo: energyTo,
                transitionNote: transitionNote,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetTracksTable, DJSetTrack>(table),
                  $$SetTracksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({setId = false, trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (setId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.setId,
                        referencedTable: $$SetTracksTableReferences._setIdTable(
                          db,
                        ),
                        referencedColumn: $$SetTracksTableReferences
                            ._setIdTable(db)
                            .setId,
                      ) as T;
                    }
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$SetTracksTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$SetTracksTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SetTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SetTracksTable,
      DJSetTrack,
      $$SetTracksTableFilterComposer,
      $$SetTracksTableOrderingComposer,
      $$SetTracksTableAnnotationComposer,
      $$SetTracksTableCreateCompanionBuilder,
      $$SetTracksTableUpdateCompanionBuilder,
      (DJSetTrack, $$SetTracksTableReferences),
      DJSetTrack,
      PrefetchHooks Function({bool setId, bool trackId})
    >;
typedef $$MarkersTableCreateCompanionBuilder = MarkersCompanion Function({
  required String markerId,
  required String trackId,
  Value<int?> slot,
  required int positionMs,
  Value<String?> label,
  Value<int> hotCue,
  Value<String?> color,
  Value<String?> origin,
  Value<double?> confidence,
  Value<String?> assertionId,
  Value<String?> peaksRef,
  required int createdAt,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$MarkersTableUpdateCompanionBuilder = MarkersCompanion Function({
  Value<String> markerId,
  Value<String> trackId,
  Value<int?> slot,
  Value<int> positionMs,
  Value<String?> label,
  Value<int> hotCue,
  Value<String?> color,
  Value<String?> origin,
  Value<double?> confidence,
  Value<String?> assertionId,
  Value<String?> peaksRef,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

final class $$MarkersTableReferences
    extends BaseReferences<_$LocalDatabase, $MarkersTable, Marker> {
  $$MarkersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('markers__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $FieldAssertionTable _assertionIdTable(_$LocalDatabase db) => db
      .fieldAssertion
      .createAlias('markers__assertion_id__field_assertion__assertion_id');

  $$FieldAssertionTableProcessedTableManager? get assertionId {
    final $_column = $_itemColumn<String>('assertion_id');
    if ($_column == null) return null;
    final manager = $$FieldAssertionTableTableManager(
      $_db,
      $_db.fieldAssertion,
    ).filter((f) => f.assertionId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_assertionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MarkersTableFilterComposer
    extends Composer<_$LocalDatabase, $MarkersTable> {
  $$MarkersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get markerId => $composableBuilder(
    column: $table.markerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get slot => $composableBuilder(
    column: $table.slot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hotCue => $composableBuilder(
    column: $table.hotCue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peaksRef => $composableBuilder(
    column: $table.peaksRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableFilterComposer get assertionId {
    final $$FieldAssertionTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableFilterComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MarkersTableOrderingComposer
    extends Composer<_$LocalDatabase, $MarkersTable> {
  $$MarkersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get markerId => $composableBuilder(
    column: $table.markerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get slot => $composableBuilder(
    column: $table.slot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hotCue => $composableBuilder(
    column: $table.hotCue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peaksRef => $composableBuilder(
    column: $table.peaksRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableOrderingComposer get assertionId {
    final $$FieldAssertionTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableOrderingComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MarkersTableAnnotationComposer
    extends Composer<_$LocalDatabase, $MarkersTable> {
  $$MarkersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get markerId =>
      $composableBuilder(column: $table.markerId, builder: (column) => column);

  GeneratedColumn<int> get slot =>
      $composableBuilder(column: $table.slot, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get hotCue =>
      $composableBuilder(column: $table.hotCue, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get peaksRef =>
      $composableBuilder(column: $table.peaksRef, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FieldAssertionTableAnnotationComposer get assertionId {
    final $$FieldAssertionTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.assertionId,
      referencedTable: $db.fieldAssertion,
      getReferencedColumn: (t) => t.assertionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FieldAssertionTableAnnotationComposer(
            $db: $db,
            $table: $db.fieldAssertion,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MarkersTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $MarkersTable,
          Marker,
          $$MarkersTableFilterComposer,
          $$MarkersTableOrderingComposer,
          $$MarkersTableAnnotationComposer,
          $$MarkersTableCreateCompanionBuilder,
          $$MarkersTableUpdateCompanionBuilder,
          (Marker, $$MarkersTableReferences),
          Marker,
          PrefetchHooks Function({bool trackId, bool assertionId})
        > {
  $$MarkersTableTableManager(_$LocalDatabase db, $MarkersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MarkersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MarkersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MarkersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> markerId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int?> slot = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<String?> label = const Value.absent(),
                Value<int> hotCue = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<String?> origin = const Value.absent(),
                Value<double?> confidence = const Value.absent(),
                Value<String?> assertionId = const Value.absent(),
                Value<String?> peaksRef = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MarkersCompanion(
                markerId: markerId,
                trackId: trackId,
                slot: slot,
                positionMs: positionMs,
                label: label,
                hotCue: hotCue,
                color: color,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                peaksRef: peaksRef,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String markerId,
                required String trackId,
                Value<int?> slot = const Value.absent(),
                required int positionMs,
                Value<String?> label = const Value.absent(),
                Value<int> hotCue = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<String?> origin = const Value.absent(),
                Value<double?> confidence = const Value.absent(),
                Value<String?> assertionId = const Value.absent(),
                Value<String?> peaksRef = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MarkersCompanion.insert(
                markerId: markerId,
                trackId: trackId,
                slot: slot,
                positionMs: positionMs,
                label: label,
                hotCue: hotCue,
                color: color,
                origin: origin,
                confidence: confidence,
                assertionId: assertionId,
                peaksRef: peaksRef,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MarkersTable, Marker>(table),
                  $$MarkersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false, assertionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$MarkersTableReferences._trackIdTable(
                          db,
                        ),
                        referencedColumn: $$MarkersTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }
                    if (assertionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.assertionId,
                        referencedTable: $$MarkersTableReferences
                            ._assertionIdTable(db),
                        referencedColumn: $$MarkersTableReferences
                            ._assertionIdTable(db)
                            .assertionId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MarkersTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $MarkersTable,
      Marker,
      $$MarkersTableFilterComposer,
      $$MarkersTableOrderingComposer,
      $$MarkersTableAnnotationComposer,
      $$MarkersTableCreateCompanionBuilder,
      $$MarkersTableUpdateCompanionBuilder,
      (Marker, $$MarkersTableReferences),
      Marker,
      PrefetchHooks Function({bool trackId, bool assertionId})
    >;
typedef $$JobsTableCreateCompanionBuilder = JobsCompanion Function({
  required String jobId,
  required String kind,
  required String status,
  Value<String?> payloadJson,
  Value<double> progress,
  Value<int> attempt,
  Value<int> maxAttempts,
  Value<String?> idempotencyKey,
  Value<String?> error,
  required int createdAt,
  required int updatedAt,
  Value<int?> finishedAt,
  Value<int> rowid,
});
typedef $$JobsTableUpdateCompanionBuilder = JobsCompanion Function({
  Value<String> jobId,
  Value<String> kind,
  Value<String> status,
  Value<String?> payloadJson,
  Value<double> progress,
  Value<int> attempt,
  Value<int> maxAttempts,
  Value<String?> idempotencyKey,
  Value<String?> error,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int?> finishedAt,
  Value<int> rowid,
});

final class $$JobsTableReferences
    extends BaseReferences<_$LocalDatabase, $JobsTable, Job> {
  $$JobsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$JobEventTable, List<JobEventData>>
  _jobEventRefsTable(_$LocalDatabase db) => MultiTypedResultKey.fromTable(
    db.jobEvent,
    aliasName: 'jobs__job_id__job_event__job_id',
  );

  $$JobEventTableProcessedTableManager get jobEventRefs {
    final manager = $$JobEventTableTableManager(
      $_db,
      $_db.jobEvent,
    ).filter((f) => f.jobId.jobId.sqlEquals($_itemColumn<String>('job_id')!));

    final cache = $_typedResult.readTableOrNull(_jobEventRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$JobsTableFilterComposer extends Composer<_$LocalDatabase, $JobsTable> {
  $$JobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempt => $composableBuilder(
    column: $table.attempt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxAttempts => $composableBuilder(
    column: $table.maxAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> jobEventRefs(
    Expression<bool> Function($$JobEventTableFilterComposer f) f,
  ) {
    final $$JobEventTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobEvent,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobEventTableFilterComposer(
            $db: $db,
            $table: $db.jobEvent,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JobsTableOrderingComposer
    extends Composer<_$LocalDatabase, $JobsTable> {
  $$JobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempt => $composableBuilder(
    column: $table.attempt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxAttempts => $composableBuilder(
    column: $table.maxAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JobsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $JobsTable> {
  $$JobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<double> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get attempt =>
      $composableBuilder(column: $table.attempt, builder: (column) => column);

  GeneratedColumn<int> get maxAttempts => $composableBuilder(
    column: $table.maxAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  Expression<T> jobEventRefs<T extends Object>(
    Expression<T> Function($$JobEventTableAnnotationComposer a) f,
  ) {
    final $$JobEventTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobEvent,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobEventTableAnnotationComposer(
            $db: $db,
            $table: $db.jobEvent,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$JobsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $JobsTable,
          Job,
          $$JobsTableFilterComposer,
          $$JobsTableOrderingComposer,
          $$JobsTableAnnotationComposer,
          $$JobsTableCreateCompanionBuilder,
          $$JobsTableUpdateCompanionBuilder,
          (Job, $$JobsTableReferences),
          Job,
          PrefetchHooks Function({bool jobEventRefs})
        > {
  $$JobsTableTableManager(_$LocalDatabase db, $JobsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> jobId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<int> attempt = const Value.absent(),
                Value<int> maxAttempts = const Value.absent(),
                Value<String?> idempotencyKey = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> finishedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JobsCompanion(
                jobId: jobId,
                kind: kind,
                status: status,
                payloadJson: payloadJson,
                progress: progress,
                attempt: attempt,
                maxAttempts: maxAttempts,
                idempotencyKey: idempotencyKey,
                error: error,
                createdAt: createdAt,
                updatedAt: updatedAt,
                finishedAt: finishedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String jobId,
                required String kind,
                required String status,
                Value<String?> payloadJson = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<int> attempt = const Value.absent(),
                Value<int> maxAttempts = const Value.absent(),
                Value<String?> idempotencyKey = const Value.absent(),
                Value<String?> error = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> finishedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JobsCompanion.insert(
                jobId: jobId,
                kind: kind,
                status: status,
                payloadJson: payloadJson,
                progress: progress,
                attempt: attempt,
                maxAttempts: maxAttempts,
                idempotencyKey: idempotencyKey,
                error: error,
                createdAt: createdAt,
                updatedAt: updatedAt,
                finishedAt: finishedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JobsTable, Job>(table),
                  $$JobsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jobEventRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (jobEventRefs) db.jobEvent],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (jobEventRefs)
                    await $_getPrefetchedDataByColumns<
                      Job,
                      $JobsTable,
                      JobEventData,
                      $JobEventTable
                    >(
                      currentTable: table,
                      referencedTable: $$JobsTableReferences._jobEventRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$JobsTableReferences(db, table, p0).jobEventRefs,
                      currentColumn: 'job_id',
                      referencedColumn: 'job_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$JobsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $JobsTable,
      Job,
      $$JobsTableFilterComposer,
      $$JobsTableOrderingComposer,
      $$JobsTableAnnotationComposer,
      $$JobsTableCreateCompanionBuilder,
      $$JobsTableUpdateCompanionBuilder,
      (Job, $$JobsTableReferences),
      Job,
      PrefetchHooks Function({bool jobEventRefs})
    >;
typedef $$JobEventTableCreateCompanionBuilder = JobEventCompanion Function({
  required String eventId,
  required String jobId,
  required String level,
  required String message,
  required int createdAt,
  Value<int> rowid,
});
typedef $$JobEventTableUpdateCompanionBuilder = JobEventCompanion Function({
  Value<String> eventId,
  Value<String> jobId,
  Value<String> level,
  Value<String> message,
  Value<int> createdAt,
  Value<int> rowid,
});

final class $$JobEventTableReferences
    extends BaseReferences<_$LocalDatabase, $JobEventTable, JobEventData> {
  $$JobEventTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $JobsTable _jobIdTable(_$LocalDatabase db) =>
      db.jobs.createAlias('job_event__job_id__jobs__job_id');

  $$JobsTableProcessedTableManager get jobId {
    final $_column = $_itemColumn<String>('job_id')!;

    final manager = $$JobsTableTableManager(
      $_db,
      $_db.jobs,
    ).filter((f) => f.jobId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_jobIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$JobEventTableFilterComposer
    extends Composer<_$LocalDatabase, $JobEventTable> {
  $$JobEventTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$JobsTableFilterComposer get jobId {
    final $$JobsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableFilterComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobEventTableOrderingComposer
    extends Composer<_$LocalDatabase, $JobEventTable> {
  $$JobEventTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$JobsTableOrderingComposer get jobId {
    final $$JobsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableOrderingComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobEventTableAnnotationComposer
    extends Composer<_$LocalDatabase, $JobEventTable> {
  $$JobEventTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$JobsTableAnnotationComposer get jobId {
    final $$JobsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.jobs,
      getReferencedColumn: (t) => t.jobId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$JobsTableAnnotationComposer(
            $db: $db,
            $table: $db.jobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$JobEventTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $JobEventTable,
          JobEventData,
          $$JobEventTableFilterComposer,
          $$JobEventTableOrderingComposer,
          $$JobEventTableAnnotationComposer,
          $$JobEventTableCreateCompanionBuilder,
          $$JobEventTableUpdateCompanionBuilder,
          (JobEventData, $$JobEventTableReferences),
          JobEventData,
          PrefetchHooks Function({bool jobId})
        > {
  $$JobEventTableTableManager(_$LocalDatabase db, $JobEventTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JobEventTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JobEventTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JobEventTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<String> jobId = const Value.absent(),
                Value<String> level = const Value.absent(),
                Value<String> message = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => JobEventCompanion(
                eventId: eventId,
                jobId: jobId,
                level: level,
                message: message,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required String jobId,
                required String level,
                required String message,
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => JobEventCompanion.insert(
                eventId: eventId,
                jobId: jobId,
                level: level,
                message: message,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$JobEventTable, JobEventData>(table),
                  $$JobEventTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jobId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (jobId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.jobId,
                        referencedTable: $$JobEventTableReferences._jobIdTable(
                          db,
                        ),
                        referencedColumn: $$JobEventTableReferences
                            ._jobIdTable(db)
                            .jobId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$JobEventTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $JobEventTable,
      JobEventData,
      $$JobEventTableFilterComposer,
      $$JobEventTableOrderingComposer,
      $$JobEventTableAnnotationComposer,
      $$JobEventTableCreateCompanionBuilder,
      $$JobEventTableUpdateCompanionBuilder,
      (JobEventData, $$JobEventTableReferences),
      JobEventData,
      PrefetchHooks Function({bool jobId})
    >;
typedef $$CoverCacheTableCreateCompanionBuilder = CoverCacheCompanion Function({
  required String trackId,
  required String pathRel,
  required String sha256,
  required String source,
  Value<String?> mime,
  Value<int?> width,
  Value<int?> height,
  Value<int?> dominantColor,
  Value<Uint8List?> bytes,
  required int observedAt,
  Value<int> rowid,
});
typedef $$CoverCacheTableUpdateCompanionBuilder = CoverCacheCompanion Function({
  Value<String> trackId,
  Value<String> pathRel,
  Value<String> sha256,
  Value<String> source,
  Value<String?> mime,
  Value<int?> width,
  Value<int?> height,
  Value<int?> dominantColor,
  Value<Uint8List?> bytes,
  Value<int> observedAt,
  Value<int> rowid,
});

final class $$CoverCacheTableReferences
    extends BaseReferences<_$LocalDatabase, $CoverCacheTable, CoverCacheData> {
  $$CoverCacheTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('cover_cache__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CoverCacheTableFilterComposer
    extends Composer<_$LocalDatabase, $CoverCacheTable> {
  $$CoverCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mime => $composableBuilder(
    column: $table.mime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CoverCacheTableOrderingComposer
    extends Composer<_$LocalDatabase, $CoverCacheTable> {
  $$CoverCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mime => $composableBuilder(
    column: $table.mime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CoverCacheTableAnnotationComposer
    extends Composer<_$LocalDatabase, $CoverCacheTable> {
  $$CoverCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pathRel =>
      $composableBuilder(column: $table.pathRel, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get mime =>
      $composableBuilder(column: $table.mime, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<int> get observedAt => $composableBuilder(
    column: $table.observedAt,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CoverCacheTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $CoverCacheTable,
          CoverCacheData,
          $$CoverCacheTableFilterComposer,
          $$CoverCacheTableOrderingComposer,
          $$CoverCacheTableAnnotationComposer,
          $$CoverCacheTableCreateCompanionBuilder,
          $$CoverCacheTableUpdateCompanionBuilder,
          (CoverCacheData, $$CoverCacheTableReferences),
          CoverCacheData,
          PrefetchHooks Function({bool trackId})
        > {
  $$CoverCacheTableTableManager(_$LocalDatabase db, $CoverCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CoverCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CoverCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CoverCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> pathRel = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> mime = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<int?> dominantColor = const Value.absent(),
                Value<Uint8List?> bytes = const Value.absent(),
                Value<int> observedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CoverCacheCompanion(
                trackId: trackId,
                pathRel: pathRel,
                sha256: sha256,
                source: source,
                mime: mime,
                width: width,
                height: height,
                dominantColor: dominantColor,
                bytes: bytes,
                observedAt: observedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String pathRel,
                required String sha256,
                required String source,
                Value<String?> mime = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<int?> dominantColor = const Value.absent(),
                Value<Uint8List?> bytes = const Value.absent(),
                required int observedAt,
                Value<int> rowid = const Value.absent(),
              }) => CoverCacheCompanion.insert(
                trackId: trackId,
                pathRel: pathRel,
                sha256: sha256,
                source: source,
                mime: mime,
                width: width,
                height: height,
                dominantColor: dominantColor,
                bytes: bytes,
                observedAt: observedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CoverCacheTable, CoverCacheData>(table),
                  $$CoverCacheTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$CoverCacheTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$CoverCacheTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CoverCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $CoverCacheTable,
      CoverCacheData,
      $$CoverCacheTableFilterComposer,
      $$CoverCacheTableOrderingComposer,
      $$CoverCacheTableAnnotationComposer,
      $$CoverCacheTableCreateCompanionBuilder,
      $$CoverCacheTableUpdateCompanionBuilder,
      (CoverCacheData, $$CoverCacheTableReferences),
      CoverCacheData,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$CompletenessConfigTableCreateCompanionBuilder =
    CompletenessConfigCompanion Function({
      required String field,
      required int weight,
      Value<int> required,
      Value<int> rowid,
    });
typedef $$CompletenessConfigTableUpdateCompanionBuilder =
    CompletenessConfigCompanion Function({
      Value<String> field,
      Value<int> weight,
      Value<int> required,
      Value<int> rowid,
    });

class $$CompletenessConfigTableFilterComposer
    extends Composer<_$LocalDatabase, $CompletenessConfigTable> {
  $$CompletenessConfigTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get required => $composableBuilder(
    column: $table.required,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CompletenessConfigTableOrderingComposer
    extends Composer<_$LocalDatabase, $CompletenessConfigTable> {
  $$CompletenessConfigTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get required => $composableBuilder(
    column: $table.required,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CompletenessConfigTableAnnotationComposer
    extends Composer<_$LocalDatabase, $CompletenessConfigTable> {
  $$CompletenessConfigTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<int> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<int> get required =>
      $composableBuilder(column: $table.required, builder: (column) => column);
}

class $$CompletenessConfigTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $CompletenessConfigTable,
          CompletenessConfigData,
          $$CompletenessConfigTableFilterComposer,
          $$CompletenessConfigTableOrderingComposer,
          $$CompletenessConfigTableAnnotationComposer,
          $$CompletenessConfigTableCreateCompanionBuilder,
          $$CompletenessConfigTableUpdateCompanionBuilder,
          (
            CompletenessConfigData,
            BaseReferences<
              _$LocalDatabase,
              $CompletenessConfigTable,
              CompletenessConfigData
            >,
          ),
          CompletenessConfigData,
          PrefetchHooks Function()
        > {
  $$CompletenessConfigTableTableManager(
    _$LocalDatabase db,
    $CompletenessConfigTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CompletenessConfigTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CompletenessConfigTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CompletenessConfigTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> field = const Value.absent(),
                Value<int> weight = const Value.absent(),
                Value<int> required = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CompletenessConfigCompanion(
                field: field,
                weight: weight,
                required: required,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String field,
                required int weight,
                Value<int> required = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CompletenessConfigCompanion.insert(
                field: field,
                weight: weight,
                required: required,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CompletenessConfigTable, CompletenessConfigData>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalDatabase,
                    $CompletenessConfigTable,
                    CompletenessConfigData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CompletenessConfigTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $CompletenessConfigTable,
      CompletenessConfigData,
      $$CompletenessConfigTableFilterComposer,
      $$CompletenessConfigTableOrderingComposer,
      $$CompletenessConfigTableAnnotationComposer,
      $$CompletenessConfigTableCreateCompanionBuilder,
      $$CompletenessConfigTableUpdateCompanionBuilder,
      (
        CompletenessConfigData,
        BaseReferences<
          _$LocalDatabase,
          $CompletenessConfigTable,
          CompletenessConfigData
        >,
      ),
      CompletenessConfigData,
      PrefetchHooks Function()
    >;
typedef $$DownloadedFileTableCreateCompanionBuilder =
    DownloadedFileCompanion Function({
      required String trackId,
      required String pathRel,
      Value<String?> sha256,
      required int size,
      Value<String> kind,
      Value<String> status,
      Value<int?> validatedAt,
      Value<int> rowid,
    });
typedef $$DownloadedFileTableUpdateCompanionBuilder =
    DownloadedFileCompanion Function({
      Value<String> trackId,
      Value<String> pathRel,
      Value<String?> sha256,
      Value<int> size,
      Value<String> kind,
      Value<String> status,
      Value<int?> validatedAt,
      Value<int> rowid,
    });

final class $$DownloadedFileTableReferences
    extends
        BaseReferences<
          _$LocalDatabase,
          $DownloadedFileTable,
          DownloadedFileData
        > {
  $$DownloadedFileTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('downloaded_file__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DownloadedFileTableFilterComposer
    extends Composer<_$LocalDatabase, $DownloadedFileTable> {
  $$DownloadedFileTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get validatedAt => $composableBuilder(
    column: $table.validatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadedFileTableOrderingComposer
    extends Composer<_$LocalDatabase, $DownloadedFileTable> {
  $$DownloadedFileTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pathRel => $composableBuilder(
    column: $table.pathRel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get validatedAt => $composableBuilder(
    column: $table.validatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadedFileTableAnnotationComposer
    extends Composer<_$LocalDatabase, $DownloadedFileTable> {
  $$DownloadedFileTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pathRel =>
      $composableBuilder(column: $table.pathRel, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get validatedAt => $composableBuilder(
    column: $table.validatedAt,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadedFileTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $DownloadedFileTable,
          DownloadedFileData,
          $$DownloadedFileTableFilterComposer,
          $$DownloadedFileTableOrderingComposer,
          $$DownloadedFileTableAnnotationComposer,
          $$DownloadedFileTableCreateCompanionBuilder,
          $$DownloadedFileTableUpdateCompanionBuilder,
          (DownloadedFileData, $$DownloadedFileTableReferences),
          DownloadedFileData,
          PrefetchHooks Function({bool trackId})
        > {
  $$DownloadedFileTableTableManager(
    _$LocalDatabase db,
    $DownloadedFileTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadedFileTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadedFileTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadedFileTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> pathRel = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> validatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadedFileCompanion(
                trackId: trackId,
                pathRel: pathRel,
                sha256: sha256,
                size: size,
                kind: kind,
                status: status,
                validatedAt: validatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String pathRel,
                Value<String?> sha256 = const Value.absent(),
                required int size,
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> validatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadedFileCompanion.insert(
                trackId: trackId,
                pathRel: pathRel,
                sha256: sha256,
                size: size,
                kind: kind,
                status: status,
                validatedAt: validatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadedFileTable, DownloadedFileData>(table),
                  $$DownloadedFileTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$DownloadedFileTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$DownloadedFileTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DownloadedFileTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $DownloadedFileTable,
      DownloadedFileData,
      $$DownloadedFileTableFilterComposer,
      $$DownloadedFileTableOrderingComposer,
      $$DownloadedFileTableAnnotationComposer,
      $$DownloadedFileTableCreateCompanionBuilder,
      $$DownloadedFileTableUpdateCompanionBuilder,
      (DownloadedFileData, $$DownloadedFileTableReferences),
      DownloadedFileData,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$UndoLogTableCreateCompanionBuilder = UndoLogCompanion Function({
  Value<int> id,
  required String batchId,
  required int seq,
  required String trackId,
  required String field,
  Value<String?> previousAssertionId,
  Value<String?> previousValueJson,
  Value<String?> previousOrigin,
  Value<double?> previousConfidence,
  required String newAssertionId,
  required int createdAt,
});
typedef $$UndoLogTableUpdateCompanionBuilder = UndoLogCompanion Function({
  Value<int> id,
  Value<String> batchId,
  Value<int> seq,
  Value<String> trackId,
  Value<String> field,
  Value<String?> previousAssertionId,
  Value<String?> previousValueJson,
  Value<String?> previousOrigin,
  Value<double?> previousConfidence,
  Value<String> newAssertionId,
  Value<int> createdAt,
});

class $$UndoLogTableFilterComposer
    extends Composer<_$LocalDatabase, $UndoLogTable> {
  $$UndoLogTableFilterComposer({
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

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousAssertionId => $composableBuilder(
    column: $table.previousAssertionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousValueJson => $composableBuilder(
    column: $table.previousValueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousOrigin => $composableBuilder(
    column: $table.previousOrigin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get previousConfidence => $composableBuilder(
    column: $table.previousConfidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get newAssertionId => $composableBuilder(
    column: $table.newAssertionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UndoLogTableOrderingComposer
    extends Composer<_$LocalDatabase, $UndoLogTable> {
  $$UndoLogTableOrderingComposer({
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

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get field => $composableBuilder(
    column: $table.field,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousAssertionId => $composableBuilder(
    column: $table.previousAssertionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousValueJson => $composableBuilder(
    column: $table.previousValueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousOrigin => $composableBuilder(
    column: $table.previousOrigin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get previousConfidence => $composableBuilder(
    column: $table.previousConfidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get newAssertionId => $composableBuilder(
    column: $table.newAssertionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UndoLogTableAnnotationComposer
    extends Composer<_$LocalDatabase, $UndoLogTable> {
  $$UndoLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get field =>
      $composableBuilder(column: $table.field, builder: (column) => column);

  GeneratedColumn<String> get previousAssertionId => $composableBuilder(
    column: $table.previousAssertionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get previousValueJson => $composableBuilder(
    column: $table.previousValueJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get previousOrigin => $composableBuilder(
    column: $table.previousOrigin,
    builder: (column) => column,
  );

  GeneratedColumn<double> get previousConfidence => $composableBuilder(
    column: $table.previousConfidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get newAssertionId => $composableBuilder(
    column: $table.newAssertionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$UndoLogTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $UndoLogTable,
          UndoLogData,
          $$UndoLogTableFilterComposer,
          $$UndoLogTableOrderingComposer,
          $$UndoLogTableAnnotationComposer,
          $$UndoLogTableCreateCompanionBuilder,
          $$UndoLogTableUpdateCompanionBuilder,
          (
            UndoLogData,
            BaseReferences<_$LocalDatabase, $UndoLogTable, UndoLogData>,
          ),
          UndoLogData,
          PrefetchHooks Function()
        > {
  $$UndoLogTableTableManager(_$LocalDatabase db, $UndoLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UndoLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UndoLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UndoLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> batchId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> field = const Value.absent(),
                Value<String?> previousAssertionId = const Value.absent(),
                Value<String?> previousValueJson = const Value.absent(),
                Value<String?> previousOrigin = const Value.absent(),
                Value<double?> previousConfidence = const Value.absent(),
                Value<String> newAssertionId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => UndoLogCompanion(
                id: id,
                batchId: batchId,
                seq: seq,
                trackId: trackId,
                field: field,
                previousAssertionId: previousAssertionId,
                previousValueJson: previousValueJson,
                previousOrigin: previousOrigin,
                previousConfidence: previousConfidence,
                newAssertionId: newAssertionId,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String batchId,
                required int seq,
                required String trackId,
                required String field,
                Value<String?> previousAssertionId = const Value.absent(),
                Value<String?> previousValueJson = const Value.absent(),
                Value<String?> previousOrigin = const Value.absent(),
                Value<double?> previousConfidence = const Value.absent(),
                required String newAssertionId,
                required int createdAt,
              }) => UndoLogCompanion.insert(
                id: id,
                batchId: batchId,
                seq: seq,
                trackId: trackId,
                field: field,
                previousAssertionId: previousAssertionId,
                previousValueJson: previousValueJson,
                previousOrigin: previousOrigin,
                previousConfidence: previousConfidence,
                newAssertionId: newAssertionId,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UndoLogTable, UndoLogData>(table),
                  BaseReferences<_$LocalDatabase, $UndoLogTable, UndoLogData>(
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

typedef $$UndoLogTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $UndoLogTable,
      UndoLogData,
      $$UndoLogTableFilterComposer,
      $$UndoLogTableOrderingComposer,
      $$UndoLogTableAnnotationComposer,
      $$UndoLogTableCreateCompanionBuilder,
      $$UndoLogTableUpdateCompanionBuilder,
      (
        UndoLogData,
        BaseReferences<_$LocalDatabase, $UndoLogTable, UndoLogData>,
      ),
      UndoLogData,
      PrefetchHooks Function()
    >;
typedef $$UndoEventTableCreateCompanionBuilder = UndoEventCompanion Function({
  required String eventId,
  required String batchId,
  required String kind,
  Value<String?> detail,
  required int createdAt,
  Value<int> rowid,
});
typedef $$UndoEventTableUpdateCompanionBuilder = UndoEventCompanion Function({
  Value<String> eventId,
  Value<String> batchId,
  Value<String> kind,
  Value<String?> detail,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$UndoEventTableFilterComposer
    extends Composer<_$LocalDatabase, $UndoEventTable> {
  $$UndoEventTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UndoEventTableOrderingComposer
    extends Composer<_$LocalDatabase, $UndoEventTable> {
  $$UndoEventTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UndoEventTableAnnotationComposer
    extends Composer<_$LocalDatabase, $UndoEventTable> {
  $$UndoEventTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$UndoEventTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $UndoEventTable,
          UndoEventData,
          $$UndoEventTableFilterComposer,
          $$UndoEventTableOrderingComposer,
          $$UndoEventTableAnnotationComposer,
          $$UndoEventTableCreateCompanionBuilder,
          $$UndoEventTableUpdateCompanionBuilder,
          (
            UndoEventData,
            BaseReferences<_$LocalDatabase, $UndoEventTable, UndoEventData>,
          ),
          UndoEventData,
          PrefetchHooks Function()
        > {
  $$UndoEventTableTableManager(_$LocalDatabase db, $UndoEventTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UndoEventTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UndoEventTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UndoEventTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<String> batchId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UndoEventCompanion(
                eventId: eventId,
                batchId: batchId,
                kind: kind,
                detail: detail,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required String batchId,
                required String kind,
                Value<String?> detail = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => UndoEventCompanion.insert(
                eventId: eventId,
                batchId: batchId,
                kind: kind,
                detail: detail,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UndoEventTable, UndoEventData>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $UndoEventTable,
                    UndoEventData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UndoEventTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $UndoEventTable,
      UndoEventData,
      $$UndoEventTableFilterComposer,
      $$UndoEventTableOrderingComposer,
      $$UndoEventTableAnnotationComposer,
      $$UndoEventTableCreateCompanionBuilder,
      $$UndoEventTableUpdateCompanionBuilder,
      (
        UndoEventData,
        BaseReferences<_$LocalDatabase, $UndoEventTable, UndoEventData>,
      ),
      UndoEventData,
      PrefetchHooks Function()
    >;
typedef $$SeedMapTableCreateCompanionBuilder = SeedMapCompanion Function({
  required String source,
  required String sourceKey,
  required String trackId,
  Value<int> rowid,
});
typedef $$SeedMapTableUpdateCompanionBuilder = SeedMapCompanion Function({
  Value<String> source,
  Value<String> sourceKey,
  Value<String> trackId,
  Value<int> rowid,
});

final class $$SeedMapTableReferences
    extends BaseReferences<_$LocalDatabase, $SeedMapTable, SeedMapData> {
  $$SeedMapTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$LocalDatabase db) =>
      db.tracks.createAlias('seed_map__track_id__tracks__track_id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.trackId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SeedMapTableFilterComposer
    extends Composer<_$LocalDatabase, $SeedMapTable> {
  $$SeedMapTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceKey => $composableBuilder(
    column: $table.sourceKey,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeedMapTableOrderingComposer
    extends Composer<_$LocalDatabase, $SeedMapTable> {
  $$SeedMapTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceKey => $composableBuilder(
    column: $table.sourceKey,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeedMapTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SeedMapTable> {
  $$SeedMapTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get sourceKey =>
      $composableBuilder(column: $table.sourceKey, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeedMapTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SeedMapTable,
          SeedMapData,
          $$SeedMapTableFilterComposer,
          $$SeedMapTableOrderingComposer,
          $$SeedMapTableAnnotationComposer,
          $$SeedMapTableCreateCompanionBuilder,
          $$SeedMapTableUpdateCompanionBuilder,
          (SeedMapData, $$SeedMapTableReferences),
          SeedMapData,
          PrefetchHooks Function({bool trackId})
        > {
  $$SeedMapTableTableManager(_$LocalDatabase db, $SeedMapTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeedMapTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeedMapTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeedMapTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> source = const Value.absent(),
                Value<String> sourceKey = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeedMapCompanion(
                source: source,
                sourceKey: sourceKey,
                trackId: trackId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String source,
                required String sourceKey,
                required String trackId,
                Value<int> rowid = const Value.absent(),
              }) => SeedMapCompanion.insert(
                source: source,
                sourceKey: sourceKey,
                trackId: trackId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeedMapTable, SeedMapData>(table),
                  $$SeedMapTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$SeedMapTableReferences._trackIdTable(
                          db,
                        ),
                        referencedColumn: $$SeedMapTableReferences
                            ._trackIdTable(db)
                            .trackId,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SeedMapTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SeedMapTable,
      SeedMapData,
      $$SeedMapTableFilterComposer,
      $$SeedMapTableOrderingComposer,
      $$SeedMapTableAnnotationComposer,
      $$SeedMapTableCreateCompanionBuilder,
      $$SeedMapTableUpdateCompanionBuilder,
      (SeedMapData, $$SeedMapTableReferences),
      SeedMapData,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$BatchLogTableCreateCompanionBuilder = BatchLogCompanion Function({
  required String batchId,
  required String kind,
  required String origin,
  required int undoable,
  Value<String> status,
  required int createdAt,
  Value<int> rowid,
});
typedef $$BatchLogTableUpdateCompanionBuilder = BatchLogCompanion Function({
  Value<String> batchId,
  Value<String> kind,
  Value<String> origin,
  Value<int> undoable,
  Value<String> status,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$BatchLogTableFilterComposer
    extends Composer<_$LocalDatabase, $BatchLogTable> {
  $$BatchLogTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get undoable => $composableBuilder(
    column: $table.undoable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BatchLogTableOrderingComposer
    extends Composer<_$LocalDatabase, $BatchLogTable> {
  $$BatchLogTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get undoable => $composableBuilder(
    column: $table.undoable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BatchLogTableAnnotationComposer
    extends Composer<_$LocalDatabase, $BatchLogTable> {
  $$BatchLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<int> get undoable =>
      $composableBuilder(column: $table.undoable, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$BatchLogTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $BatchLogTable,
          BatchLogData,
          $$BatchLogTableFilterComposer,
          $$BatchLogTableOrderingComposer,
          $$BatchLogTableAnnotationComposer,
          $$BatchLogTableCreateCompanionBuilder,
          $$BatchLogTableUpdateCompanionBuilder,
          (
            BatchLogData,
            BaseReferences<_$LocalDatabase, $BatchLogTable, BatchLogData>,
          ),
          BatchLogData,
          PrefetchHooks Function()
        > {
  $$BatchLogTableTableManager(_$LocalDatabase db, $BatchLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BatchLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BatchLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BatchLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> batchId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<int> undoable = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BatchLogCompanion(
                batchId: batchId,
                kind: kind,
                origin: origin,
                undoable: undoable,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String batchId,
                required String kind,
                required String origin,
                required int undoable,
                Value<String> status = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => BatchLogCompanion.insert(
                batchId: batchId,
                kind: kind,
                origin: origin,
                undoable: undoable,
                status: status,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BatchLogTable, BatchLogData>(table),
                  BaseReferences<_$LocalDatabase, $BatchLogTable, BatchLogData>(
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

typedef $$BatchLogTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $BatchLogTable,
      BatchLogData,
      $$BatchLogTableFilterComposer,
      $$BatchLogTableOrderingComposer,
      $$BatchLogTableAnnotationComposer,
      $$BatchLogTableCreateCompanionBuilder,
      $$BatchLogTableUpdateCompanionBuilder,
      (
        BatchLogData,
        BaseReferences<_$LocalDatabase, $BatchLogTable, BatchLogData>,
      ),
      BatchLogData,
      PrefetchHooks Function()
    >;

class $LocalDatabaseManager {
  final _$LocalDatabase _db;
  $LocalDatabaseManager(this._db);
  $$FoldersTableTableManager get folders =>
      $$FoldersTableTableManager(_db, _db.folders);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db, _db.tracks);
  $$SourceRefTableTableManager get sourceRef =>
      $$SourceRefTableTableManager(_db, _db.sourceRef);
  $$TrackProvenanceTableTableManager get trackProvenance =>
      $$TrackProvenanceTableTableManager(_db, _db.trackProvenance);
  $$ChartSnapshotsTableTableManager get chartSnapshots =>
      $$ChartSnapshotsTableTableManager(_db, _db.chartSnapshots);
  $$ChartEntriesTableTableManager get chartEntries =>
      $$ChartEntriesTableTableManager(_db, _db.chartEntries);
  $$MediaMetricsTableTableManager get mediaMetrics =>
      $$MediaMetricsTableTableManager(_db, _db.mediaMetrics);
  $$SyncStateTableTableManager get syncState =>
      $$SyncStateTableTableManager(_db, _db.syncState);
  $$FieldAssertionTableTableManager get fieldAssertion =>
      $$FieldAssertionTableTableManager(_db, _db.fieldAssertion);
  $$FieldEffectiveTableTableManager get fieldEffective =>
      $$FieldEffectiveTableTableManager(_db, _db.fieldEffective);
  $$ConflictEventTableTableManager get conflictEvent =>
      $$ConflictEventTableTableManager(_db, _db.conflictEvent);
  $$DeviceSyncStateTableTableManager get deviceSyncState =>
      $$DeviceSyncStateTableTableManager(_db, _db.deviceSyncState);
  $$FolderTrackTableTableManager get folderTrack =>
      $$FolderTrackTableTableManager(_db, _db.folderTrack);
  $$PlaylistsTableTableManager get playlists =>
      $$PlaylistsTableTableManager(_db, _db.playlists);
  $$PlaylistTrackTableTableManager get playlistTrack =>
      $$PlaylistTrackTableTableManager(_db, _db.playlistTrack);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$TrackTagTableTableManager get trackTag =>
      $$TrackTagTableTableManager(_db, _db.trackTag);
  $$SmartRulesTableTableManager get smartRules =>
      $$SmartRulesTableTableManager(_db, _db.smartRules);
  $$SetsTableTableManager get sets => $$SetsTableTableManager(_db, _db.sets);
  $$SetTracksTableTableManager get setTracks =>
      $$SetTracksTableTableManager(_db, _db.setTracks);
  $$MarkersTableTableManager get markers =>
      $$MarkersTableTableManager(_db, _db.markers);
  $$JobsTableTableManager get jobs => $$JobsTableTableManager(_db, _db.jobs);
  $$JobEventTableTableManager get jobEvent =>
      $$JobEventTableTableManager(_db, _db.jobEvent);
  $$CoverCacheTableTableManager get coverCache =>
      $$CoverCacheTableTableManager(_db, _db.coverCache);
  $$CompletenessConfigTableTableManager get completenessConfig =>
      $$CompletenessConfigTableTableManager(_db, _db.completenessConfig);
  $$DownloadedFileTableTableManager get downloadedFile =>
      $$DownloadedFileTableTableManager(_db, _db.downloadedFile);
  $$UndoLogTableTableManager get undoLog =>
      $$UndoLogTableTableManager(_db, _db.undoLog);
  $$UndoEventTableTableManager get undoEvent =>
      $$UndoEventTableTableManager(_db, _db.undoEvent);
  $$SeedMapTableTableManager get seedMap =>
      $$SeedMapTableTableManager(_db, _db.seedMap);
  $$BatchLogTableTableManager get batchLog =>
      $$BatchLogTableTableManager(_db, _db.batchLog);
}
