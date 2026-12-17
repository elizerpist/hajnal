// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hajnal_database.dart';

// ignore_for_file: type=lint
class $RecoveryPeriodsTable extends RecoveryPeriods
    with TableInfo<$RecoveryPeriodsTable, RecoveryPeriod> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecoveryPeriodsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _startLocalDateMeta = const VerificationMeta(
    'startLocalDate',
  );
  @override
  late final GeneratedColumn<String> startLocalDate = GeneratedColumn<String>(
    'start_local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAtUtc =
      GeneratedColumn<DateTime>(
        'created_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RecoveryPeriodsTable.$convertercreatedAtUtc);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime> closedAtUtc =
      GeneratedColumn<DateTime>(
        'closed_at_utc',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($RecoveryPeriodsTable.$converterclosedAtUtcn);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startLocalDate,
    createdAtUtc,
    closedAtUtc,
    name,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recovery_periods';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecoveryPeriod> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('start_local_date')) {
      context.handle(
        _startLocalDateMeta,
        startLocalDate.isAcceptableOrUnknown(
          data['start_local_date']!,
          _startLocalDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startLocalDateMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecoveryPeriod map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecoveryPeriod(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      startLocalDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_local_date'],
      )!,
      createdAtUtc: $RecoveryPeriodsTable.$convertercreatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at_utc'],
        )!,
      ),
      closedAtUtc: $RecoveryPeriodsTable.$converterclosedAtUtcn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}closed_at_utc'],
        ),
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
    );
  }

  @override
  $RecoveryPeriodsTable createAlias(String alias) {
    return $RecoveryPeriodsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime, DateTime> $converterclosedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime?, DateTime?> $converterclosedAtUtcn =
      NullAwareTypeConverter.wrap($converterclosedAtUtc);
}

class RecoveryPeriod extends DataClass implements Insertable<RecoveryPeriod> {
  final int id;
  final String startLocalDate;
  final DateTime createdAtUtc;
  final DateTime? closedAtUtc;
  final String? name;
  const RecoveryPeriod({
    required this.id,
    required this.startLocalDate,
    required this.createdAtUtc,
    this.closedAtUtc,
    this.name,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['start_local_date'] = Variable<String>(startLocalDate);
    {
      map['created_at_utc'] = Variable<DateTime>(
        $RecoveryPeriodsTable.$convertercreatedAtUtc.toSql(createdAtUtc),
      );
    }
    if (!nullToAbsent || closedAtUtc != null) {
      map['closed_at_utc'] = Variable<DateTime>(
        $RecoveryPeriodsTable.$converterclosedAtUtcn.toSql(closedAtUtc),
      );
    }
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    return map;
  }

  RecoveryPeriodsCompanion toCompanion(bool nullToAbsent) {
    return RecoveryPeriodsCompanion(
      id: Value(id),
      startLocalDate: Value(startLocalDate),
      createdAtUtc: Value(createdAtUtc),
      closedAtUtc: closedAtUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(closedAtUtc),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
    );
  }

  factory RecoveryPeriod.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecoveryPeriod(
      id: serializer.fromJson<int>(json['id']),
      startLocalDate: serializer.fromJson<String>(json['startLocalDate']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      closedAtUtc: serializer.fromJson<DateTime?>(json['closedAtUtc']),
      name: serializer.fromJson<String?>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'startLocalDate': serializer.toJson<String>(startLocalDate),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'closedAtUtc': serializer.toJson<DateTime?>(closedAtUtc),
      'name': serializer.toJson<String?>(name),
    };
  }

  RecoveryPeriod copyWith({
    int? id,
    String? startLocalDate,
    DateTime? createdAtUtc,
    Value<DateTime?> closedAtUtc = const Value.absent(),
    Value<String?> name = const Value.absent(),
  }) => RecoveryPeriod(
    id: id ?? this.id,
    startLocalDate: startLocalDate ?? this.startLocalDate,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    closedAtUtc: closedAtUtc.present ? closedAtUtc.value : this.closedAtUtc,
    name: name.present ? name.value : this.name,
  );
  RecoveryPeriod copyWithCompanion(RecoveryPeriodsCompanion data) {
    return RecoveryPeriod(
      id: data.id.present ? data.id.value : this.id,
      startLocalDate: data.startLocalDate.present
          ? data.startLocalDate.value
          : this.startLocalDate,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      closedAtUtc: data.closedAtUtc.present
          ? data.closedAtUtc.value
          : this.closedAtUtc,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryPeriod(')
          ..write('id: $id, ')
          ..write('startLocalDate: $startLocalDate, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('closedAtUtc: $closedAtUtc, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, startLocalDate, createdAtUtc, closedAtUtc, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecoveryPeriod &&
          other.id == this.id &&
          other.startLocalDate == this.startLocalDate &&
          other.createdAtUtc == this.createdAtUtc &&
          other.closedAtUtc == this.closedAtUtc &&
          other.name == this.name);
}

class RecoveryPeriodsCompanion extends UpdateCompanion<RecoveryPeriod> {
  final Value<int> id;
  final Value<String> startLocalDate;
  final Value<DateTime> createdAtUtc;
  final Value<DateTime?> closedAtUtc;
  final Value<String?> name;
  const RecoveryPeriodsCompanion({
    this.id = const Value.absent(),
    this.startLocalDate = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.closedAtUtc = const Value.absent(),
    this.name = const Value.absent(),
  });
  RecoveryPeriodsCompanion.insert({
    this.id = const Value.absent(),
    required String startLocalDate,
    required DateTime createdAtUtc,
    this.closedAtUtc = const Value.absent(),
    this.name = const Value.absent(),
  }) : startLocalDate = Value(startLocalDate),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<RecoveryPeriod> custom({
    Expression<int>? id,
    Expression<String>? startLocalDate,
    Expression<DateTime>? createdAtUtc,
    Expression<DateTime>? closedAtUtc,
    Expression<String>? name,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startLocalDate != null) 'start_local_date': startLocalDate,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (closedAtUtc != null) 'closed_at_utc': closedAtUtc,
      if (name != null) 'name': name,
    });
  }

  RecoveryPeriodsCompanion copyWith({
    Value<int>? id,
    Value<String>? startLocalDate,
    Value<DateTime>? createdAtUtc,
    Value<DateTime?>? closedAtUtc,
    Value<String?>? name,
  }) {
    return RecoveryPeriodsCompanion(
      id: id ?? this.id,
      startLocalDate: startLocalDate ?? this.startLocalDate,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      closedAtUtc: closedAtUtc ?? this.closedAtUtc,
      name: name ?? this.name,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (startLocalDate.present) {
      map['start_local_date'] = Variable<String>(startLocalDate.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(
        $RecoveryPeriodsTable.$convertercreatedAtUtc.toSql(createdAtUtc.value),
      );
    }
    if (closedAtUtc.present) {
      map['closed_at_utc'] = Variable<DateTime>(
        $RecoveryPeriodsTable.$converterclosedAtUtcn.toSql(closedAtUtc.value),
      );
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryPeriodsCompanion(')
          ..write('id: $id, ')
          ..write('startLocalDate: $startLocalDate, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('closedAtUtc: $closedAtUtc, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }
}

class $ArtworkOverridesTable extends ArtworkOverrides
    with TableInfo<$ArtworkOverridesTable, ArtworkOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ArtworkOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filenameMeta = const VerificationMeta(
    'filename',
  );
  @override
  late final GeneratedColumn<String> filename = GeneratedColumn<String>(
    'filename',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<String> revision = GeneratedColumn<String>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [role, filename, revision];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'artwork_overrides';
  @override
  VerificationContext validateIntegrity(
    Insertable<ArtworkOverride> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('filename')) {
      context.handle(
        _filenameMeta,
        filename.isAcceptableOrUnknown(data['filename']!, _filenameMeta),
      );
    } else if (isInserting) {
      context.missing(_filenameMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {role};
  @override
  ArtworkOverride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ArtworkOverride(
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      filename: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $ArtworkOverridesTable createAlias(String alias) {
    return $ArtworkOverridesTable(attachedDatabase, alias);
  }
}

class ArtworkOverride extends DataClass implements Insertable<ArtworkOverride> {
  final String role;
  final String filename;
  final String revision;
  const ArtworkOverride({
    required this.role,
    required this.filename,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['role'] = Variable<String>(role);
    map['filename'] = Variable<String>(filename);
    map['revision'] = Variable<String>(revision);
    return map;
  }

  ArtworkOverridesCompanion toCompanion(bool nullToAbsent) {
    return ArtworkOverridesCompanion(
      role: Value(role),
      filename: Value(filename),
      revision: Value(revision),
    );
  }

  factory ArtworkOverride.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ArtworkOverride(
      role: serializer.fromJson<String>(json['role']),
      filename: serializer.fromJson<String>(json['filename']),
      revision: serializer.fromJson<String>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'role': serializer.toJson<String>(role),
      'filename': serializer.toJson<String>(filename),
      'revision': serializer.toJson<String>(revision),
    };
  }

  ArtworkOverride copyWith({
    String? role,
    String? filename,
    String? revision,
  }) => ArtworkOverride(
    role: role ?? this.role,
    filename: filename ?? this.filename,
    revision: revision ?? this.revision,
  );
  ArtworkOverride copyWithCompanion(ArtworkOverridesCompanion data) {
    return ArtworkOverride(
      role: data.role.present ? data.role.value : this.role,
      filename: data.filename.present ? data.filename.value : this.filename,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ArtworkOverride(')
          ..write('role: $role, ')
          ..write('filename: $filename, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(role, filename, revision);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ArtworkOverride &&
          other.role == this.role &&
          other.filename == this.filename &&
          other.revision == this.revision);
}

class ArtworkOverridesCompanion extends UpdateCompanion<ArtworkOverride> {
  final Value<String> role;
  final Value<String> filename;
  final Value<String> revision;
  final Value<int> rowid;
  const ArtworkOverridesCompanion({
    this.role = const Value.absent(),
    this.filename = const Value.absent(),
    this.revision = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ArtworkOverridesCompanion.insert({
    required String role,
    required String filename,
    required String revision,
    this.rowid = const Value.absent(),
  }) : role = Value(role),
       filename = Value(filename),
       revision = Value(revision);
  static Insertable<ArtworkOverride> custom({
    Expression<String>? role,
    Expression<String>? filename,
    Expression<String>? revision,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (role != null) 'role': role,
      if (filename != null) 'filename': filename,
      if (revision != null) 'revision': revision,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ArtworkOverridesCompanion copyWith({
    Value<String>? role,
    Value<String>? filename,
    Value<String>? revision,
    Value<int>? rowid,
  }) {
    return ArtworkOverridesCompanion(
      role: role ?? this.role,
      filename: filename ?? this.filename,
      revision: revision ?? this.revision,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (filename.present) {
      map['filename'] = Variable<String>(filename.value);
    }
    if (revision.present) {
      map['revision'] = Variable<String>(revision.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ArtworkOverridesCompanion(')
          ..write('role: $role, ')
          ..write('filename: $filename, ')
          ..write('revision: $revision, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LockSettingsTable extends LockSettings
    with TableInfo<$LockSettingsTable, LockSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LockSettingsTable(this.attachedDatabase, [this._alias]);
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
  late final GeneratedColumn<int> mode = GeneratedColumn<int>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _credentialSlotMeta = const VerificationMeta(
    'credentialSlot',
  );
  @override
  late final GeneratedColumn<String> credentialSlot = GeneratedColumn<String>(
    'credential_slot',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failedAttemptsMeta = const VerificationMeta(
    'failedAttempts',
  );
  @override
  late final GeneratedColumn<int> failedAttempts = GeneratedColumn<int>(
    'failed_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _retryDeadlineMeta = const VerificationMeta(
    'retryDeadline',
  );
  @override
  late final GeneratedColumn<int> retryDeadline = GeneratedColumn<int>(
    'retry_deadline',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _retryBootMeta = const VerificationMeta(
    'retryBoot',
  );
  @override
  late final GeneratedColumn<String> retryBoot = GeneratedColumn<String>(
    'retry_boot',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    mode,
    credentialSlot,
    failedAttempts,
    retryDeadline,
    retryBoot,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lock_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<LockSetting> instance, {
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
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('credential_slot')) {
      context.handle(
        _credentialSlotMeta,
        credentialSlot.isAcceptableOrUnknown(
          data['credential_slot']!,
          _credentialSlotMeta,
        ),
      );
    }
    if (data.containsKey('failed_attempts')) {
      context.handle(
        _failedAttemptsMeta,
        failedAttempts.isAcceptableOrUnknown(
          data['failed_attempts']!,
          _failedAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('retry_deadline')) {
      context.handle(
        _retryDeadlineMeta,
        retryDeadline.isAcceptableOrUnknown(
          data['retry_deadline']!,
          _retryDeadlineMeta,
        ),
      );
    }
    if (data.containsKey('retry_boot')) {
      context.handle(
        _retryBootMeta,
        retryBoot.isAcceptableOrUnknown(data['retry_boot']!, _retryBootMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LockSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LockSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mode'],
      )!,
      credentialSlot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credential_slot'],
      ),
      failedAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}failed_attempts'],
      )!,
      retryDeadline: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_deadline'],
      )!,
      retryBoot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}retry_boot'],
      )!,
    );
  }

  @override
  $LockSettingsTable createAlias(String alias) {
    return $LockSettingsTable(attachedDatabase, alias);
  }
}

class LockSetting extends DataClass implements Insertable<LockSetting> {
  final int id;
  final int mode;
  final String? credentialSlot;
  final int failedAttempts;
  final int retryDeadline;
  final String retryBoot;
  const LockSetting({
    required this.id,
    required this.mode,
    this.credentialSlot,
    required this.failedAttempts,
    required this.retryDeadline,
    required this.retryBoot,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['mode'] = Variable<int>(mode);
    if (!nullToAbsent || credentialSlot != null) {
      map['credential_slot'] = Variable<String>(credentialSlot);
    }
    map['failed_attempts'] = Variable<int>(failedAttempts);
    map['retry_deadline'] = Variable<int>(retryDeadline);
    map['retry_boot'] = Variable<String>(retryBoot);
    return map;
  }

  LockSettingsCompanion toCompanion(bool nullToAbsent) {
    return LockSettingsCompanion(
      id: Value(id),
      mode: Value(mode),
      credentialSlot: credentialSlot == null && nullToAbsent
          ? const Value.absent()
          : Value(credentialSlot),
      failedAttempts: Value(failedAttempts),
      retryDeadline: Value(retryDeadline),
      retryBoot: Value(retryBoot),
    );
  }

  factory LockSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LockSetting(
      id: serializer.fromJson<int>(json['id']),
      mode: serializer.fromJson<int>(json['mode']),
      credentialSlot: serializer.fromJson<String?>(json['credentialSlot']),
      failedAttempts: serializer.fromJson<int>(json['failedAttempts']),
      retryDeadline: serializer.fromJson<int>(json['retryDeadline']),
      retryBoot: serializer.fromJson<String>(json['retryBoot']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'mode': serializer.toJson<int>(mode),
      'credentialSlot': serializer.toJson<String?>(credentialSlot),
      'failedAttempts': serializer.toJson<int>(failedAttempts),
      'retryDeadline': serializer.toJson<int>(retryDeadline),
      'retryBoot': serializer.toJson<String>(retryBoot),
    };
  }

  LockSetting copyWith({
    int? id,
    int? mode,
    Value<String?> credentialSlot = const Value.absent(),
    int? failedAttempts,
    int? retryDeadline,
    String? retryBoot,
  }) => LockSetting(
    id: id ?? this.id,
    mode: mode ?? this.mode,
    credentialSlot: credentialSlot.present
        ? credentialSlot.value
        : this.credentialSlot,
    failedAttempts: failedAttempts ?? this.failedAttempts,
    retryDeadline: retryDeadline ?? this.retryDeadline,
    retryBoot: retryBoot ?? this.retryBoot,
  );
  LockSetting copyWithCompanion(LockSettingsCompanion data) {
    return LockSetting(
      id: data.id.present ? data.id.value : this.id,
      mode: data.mode.present ? data.mode.value : this.mode,
      credentialSlot: data.credentialSlot.present
          ? data.credentialSlot.value
          : this.credentialSlot,
      failedAttempts: data.failedAttempts.present
          ? data.failedAttempts.value
          : this.failedAttempts,
      retryDeadline: data.retryDeadline.present
          ? data.retryDeadline.value
          : this.retryDeadline,
      retryBoot: data.retryBoot.present ? data.retryBoot.value : this.retryBoot,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LockSetting(')
          ..write('id: $id, ')
          ..write('mode: $mode, ')
          ..write('credentialSlot: $credentialSlot, ')
          ..write('failedAttempts: $failedAttempts, ')
          ..write('retryDeadline: $retryDeadline, ')
          ..write('retryBoot: $retryBoot')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    mode,
    credentialSlot,
    failedAttempts,
    retryDeadline,
    retryBoot,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LockSetting &&
          other.id == this.id &&
          other.mode == this.mode &&
          other.credentialSlot == this.credentialSlot &&
          other.failedAttempts == this.failedAttempts &&
          other.retryDeadline == this.retryDeadline &&
          other.retryBoot == this.retryBoot);
}

class LockSettingsCompanion extends UpdateCompanion<LockSetting> {
  final Value<int> id;
  final Value<int> mode;
  final Value<String?> credentialSlot;
  final Value<int> failedAttempts;
  final Value<int> retryDeadline;
  final Value<String> retryBoot;
  const LockSettingsCompanion({
    this.id = const Value.absent(),
    this.mode = const Value.absent(),
    this.credentialSlot = const Value.absent(),
    this.failedAttempts = const Value.absent(),
    this.retryDeadline = const Value.absent(),
    this.retryBoot = const Value.absent(),
  });
  LockSettingsCompanion.insert({
    this.id = const Value.absent(),
    required int mode,
    this.credentialSlot = const Value.absent(),
    this.failedAttempts = const Value.absent(),
    this.retryDeadline = const Value.absent(),
    this.retryBoot = const Value.absent(),
  }) : mode = Value(mode);
  static Insertable<LockSetting> custom({
    Expression<int>? id,
    Expression<int>? mode,
    Expression<String>? credentialSlot,
    Expression<int>? failedAttempts,
    Expression<int>? retryDeadline,
    Expression<String>? retryBoot,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (mode != null) 'mode': mode,
      if (credentialSlot != null) 'credential_slot': credentialSlot,
      if (failedAttempts != null) 'failed_attempts': failedAttempts,
      if (retryDeadline != null) 'retry_deadline': retryDeadline,
      if (retryBoot != null) 'retry_boot': retryBoot,
    });
  }

  LockSettingsCompanion copyWith({
    Value<int>? id,
    Value<int>? mode,
    Value<String?>? credentialSlot,
    Value<int>? failedAttempts,
    Value<int>? retryDeadline,
    Value<String>? retryBoot,
  }) {
    return LockSettingsCompanion(
      id: id ?? this.id,
      mode: mode ?? this.mode,
      credentialSlot: credentialSlot ?? this.credentialSlot,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      retryDeadline: retryDeadline ?? this.retryDeadline,
      retryBoot: retryBoot ?? this.retryBoot,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (mode.present) {
      map['mode'] = Variable<int>(mode.value);
    }
    if (credentialSlot.present) {
      map['credential_slot'] = Variable<String>(credentialSlot.value);
    }
    if (failedAttempts.present) {
      map['failed_attempts'] = Variable<int>(failedAttempts.value);
    }
    if (retryDeadline.present) {
      map['retry_deadline'] = Variable<int>(retryDeadline.value);
    }
    if (retryBoot.present) {
      map['retry_boot'] = Variable<String>(retryBoot.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LockSettingsCompanion(')
          ..write('id: $id, ')
          ..write('mode: $mode, ')
          ..write('credentialSlot: $credentialSlot, ')
          ..write('failedAttempts: $failedAttempts, ')
          ..write('retryDeadline: $retryDeadline, ')
          ..write('retryBoot: $retryBoot')
          ..write(')'))
        .toString();
  }
}

class $OnboardingProfilesTable extends OnboardingProfiles
    with TableInfo<$OnboardingProfilesTable, OnboardingProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OnboardingProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _motivationMeta = const VerificationMeta(
    'motivation',
  );
  @override
  late final GeneratedColumn<String> motivation = GeneratedColumn<String>(
    'motivation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _modulesMeta = const VerificationMeta(
    'modules',
  );
  @override
  late final GeneratedColumn<int> modules = GeneratedColumn<int>(
    'modules',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, motivation, modules, completed];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'onboarding_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<OnboardingProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('motivation')) {
      context.handle(
        _motivationMeta,
        motivation.isAcceptableOrUnknown(data['motivation']!, _motivationMeta),
      );
    }
    if (data.containsKey('modules')) {
      context.handle(
        _modulesMeta,
        modules.isAcceptableOrUnknown(data['modules']!, _modulesMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OnboardingProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OnboardingProfile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      motivation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}motivation'],
      )!,
      modules: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}modules'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
    );
  }

  @override
  $OnboardingProfilesTable createAlias(String alias) {
    return $OnboardingProfilesTable(attachedDatabase, alias);
  }
}

class OnboardingProfile extends DataClass
    implements Insertable<OnboardingProfile> {
  final int id;
  final String motivation;
  final int modules;
  final bool completed;
  const OnboardingProfile({
    required this.id,
    required this.motivation,
    required this.modules,
    required this.completed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['motivation'] = Variable<String>(motivation);
    map['modules'] = Variable<int>(modules);
    map['completed'] = Variable<bool>(completed);
    return map;
  }

  OnboardingProfilesCompanion toCompanion(bool nullToAbsent) {
    return OnboardingProfilesCompanion(
      id: Value(id),
      motivation: Value(motivation),
      modules: Value(modules),
      completed: Value(completed),
    );
  }

  factory OnboardingProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OnboardingProfile(
      id: serializer.fromJson<int>(json['id']),
      motivation: serializer.fromJson<String>(json['motivation']),
      modules: serializer.fromJson<int>(json['modules']),
      completed: serializer.fromJson<bool>(json['completed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'motivation': serializer.toJson<String>(motivation),
      'modules': serializer.toJson<int>(modules),
      'completed': serializer.toJson<bool>(completed),
    };
  }

  OnboardingProfile copyWith({
    int? id,
    String? motivation,
    int? modules,
    bool? completed,
  }) => OnboardingProfile(
    id: id ?? this.id,
    motivation: motivation ?? this.motivation,
    modules: modules ?? this.modules,
    completed: completed ?? this.completed,
  );
  OnboardingProfile copyWithCompanion(OnboardingProfilesCompanion data) {
    return OnboardingProfile(
      id: data.id.present ? data.id.value : this.id,
      motivation: data.motivation.present
          ? data.motivation.value
          : this.motivation,
      modules: data.modules.present ? data.modules.value : this.modules,
      completed: data.completed.present ? data.completed.value : this.completed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OnboardingProfile(')
          ..write('id: $id, ')
          ..write('motivation: $motivation, ')
          ..write('modules: $modules, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, motivation, modules, completed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OnboardingProfile &&
          other.id == this.id &&
          other.motivation == this.motivation &&
          other.modules == this.modules &&
          other.completed == this.completed);
}

class OnboardingProfilesCompanion extends UpdateCompanion<OnboardingProfile> {
  final Value<int> id;
  final Value<String> motivation;
  final Value<int> modules;
  final Value<bool> completed;
  const OnboardingProfilesCompanion({
    this.id = const Value.absent(),
    this.motivation = const Value.absent(),
    this.modules = const Value.absent(),
    this.completed = const Value.absent(),
  });
  OnboardingProfilesCompanion.insert({
    this.id = const Value.absent(),
    this.motivation = const Value.absent(),
    this.modules = const Value.absent(),
    this.completed = const Value.absent(),
  });
  static Insertable<OnboardingProfile> custom({
    Expression<int>? id,
    Expression<String>? motivation,
    Expression<int>? modules,
    Expression<bool>? completed,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (motivation != null) 'motivation': motivation,
      if (modules != null) 'modules': modules,
      if (completed != null) 'completed': completed,
    });
  }

  OnboardingProfilesCompanion copyWith({
    Value<int>? id,
    Value<String>? motivation,
    Value<int>? modules,
    Value<bool>? completed,
  }) {
    return OnboardingProfilesCompanion(
      id: id ?? this.id,
      motivation: motivation ?? this.motivation,
      modules: modules ?? this.modules,
      completed: completed ?? this.completed,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (motivation.present) {
      map['motivation'] = Variable<String>(motivation.value);
    }
    if (modules.present) {
      map['modules'] = Variable<int>(modules.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OnboardingProfilesCompanion(')
          ..write('id: $id, ')
          ..write('motivation: $motivation, ')
          ..write('modules: $modules, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }
}

class $SponsorContactsTable extends SponsorContacts
    with TableInfo<$SponsorContactsTable, SponsorContact> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SponsorContactsTable(this.attachedDatabase, [this._alias]);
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
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sinceLocalDateMeta = const VerificationMeta(
    'sinceLocalDate',
  );
  @override
  late final GeneratedColumn<String> sinceLocalDate = GeneratedColumn<String>(
    'since_local_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _anytimeMeta = const VerificationMeta(
    'anytime',
  );
  @override
  late final GeneratedColumn<bool> anytime = GeneratedColumn<bool>(
    'anytime',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("anytime" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    phone,
    sinceLocalDate,
    anytime,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sponsor_contacts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SponsorContact> instance, {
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
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('since_local_date')) {
      context.handle(
        _sinceLocalDateMeta,
        sinceLocalDate.isAcceptableOrUnknown(
          data['since_local_date']!,
          _sinceLocalDateMeta,
        ),
      );
    }
    if (data.containsKey('anytime')) {
      context.handle(
        _anytimeMeta,
        anytime.isAcceptableOrUnknown(data['anytime']!, _anytimeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SponsorContact map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SponsorContact(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      )!,
      sinceLocalDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}since_local_date'],
      ),
      anytime: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}anytime'],
      )!,
    );
  }

  @override
  $SponsorContactsTable createAlias(String alias) {
    return $SponsorContactsTable(attachedDatabase, alias);
  }
}

class SponsorContact extends DataClass implements Insertable<SponsorContact> {
  final int id;
  final String name;
  final String phone;
  final String? sinceLocalDate;
  final bool anytime;
  const SponsorContact({
    required this.id,
    required this.name,
    required this.phone,
    this.sinceLocalDate,
    required this.anytime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['phone'] = Variable<String>(phone);
    if (!nullToAbsent || sinceLocalDate != null) {
      map['since_local_date'] = Variable<String>(sinceLocalDate);
    }
    map['anytime'] = Variable<bool>(anytime);
    return map;
  }

  SponsorContactsCompanion toCompanion(bool nullToAbsent) {
    return SponsorContactsCompanion(
      id: Value(id),
      name: Value(name),
      phone: Value(phone),
      sinceLocalDate: sinceLocalDate == null && nullToAbsent
          ? const Value.absent()
          : Value(sinceLocalDate),
      anytime: Value(anytime),
    );
  }

  factory SponsorContact.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SponsorContact(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String>(json['phone']),
      sinceLocalDate: serializer.fromJson<String?>(json['sinceLocalDate']),
      anytime: serializer.fromJson<bool>(json['anytime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String>(phone),
      'sinceLocalDate': serializer.toJson<String?>(sinceLocalDate),
      'anytime': serializer.toJson<bool>(anytime),
    };
  }

  SponsorContact copyWith({
    int? id,
    String? name,
    String? phone,
    Value<String?> sinceLocalDate = const Value.absent(),
    bool? anytime,
  }) => SponsorContact(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    sinceLocalDate: sinceLocalDate.present
        ? sinceLocalDate.value
        : this.sinceLocalDate,
    anytime: anytime ?? this.anytime,
  );
  SponsorContact copyWithCompanion(SponsorContactsCompanion data) {
    return SponsorContact(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      sinceLocalDate: data.sinceLocalDate.present
          ? data.sinceLocalDate.value
          : this.sinceLocalDate,
      anytime: data.anytime.present ? data.anytime.value : this.anytime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SponsorContact(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('sinceLocalDate: $sinceLocalDate, ')
          ..write('anytime: $anytime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, phone, sinceLocalDate, anytime);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SponsorContact &&
          other.id == this.id &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.sinceLocalDate == this.sinceLocalDate &&
          other.anytime == this.anytime);
}

class SponsorContactsCompanion extends UpdateCompanion<SponsorContact> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> phone;
  final Value<String?> sinceLocalDate;
  final Value<bool> anytime;
  const SponsorContactsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.sinceLocalDate = const Value.absent(),
    this.anytime = const Value.absent(),
  });
  SponsorContactsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.phone = const Value.absent(),
    this.sinceLocalDate = const Value.absent(),
    this.anytime = const Value.absent(),
  }) : name = Value(name);
  static Insertable<SponsorContact> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? sinceLocalDate,
    Expression<bool>? anytime,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (sinceLocalDate != null) 'since_local_date': sinceLocalDate,
      if (anytime != null) 'anytime': anytime,
    });
  }

  SponsorContactsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? phone,
    Value<String?>? sinceLocalDate,
    Value<bool>? anytime,
  }) {
    return SponsorContactsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      sinceLocalDate: sinceLocalDate ?? this.sinceLocalDate,
      anytime: anytime ?? this.anytime,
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
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (sinceLocalDate.present) {
      map['since_local_date'] = Variable<String>(sinceLocalDate.value);
    }
    if (anytime.present) {
      map['anytime'] = Variable<bool>(anytime.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SponsorContactsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('sinceLocalDate: $sinceLocalDate, ')
          ..write('anytime: $anytime')
          ..write(')'))
        .toString();
  }
}

class $SponsorAvailabilityTable extends SponsorAvailability
    with TableInfo<$SponsorAvailabilityTable, SponsorAvailabilityData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SponsorAvailabilityTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _weekdayMeta = const VerificationMeta(
    'weekday',
  );
  @override
  late final GeneratedColumn<int> weekday = GeneratedColumn<int>(
    'weekday',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMinuteMeta = const VerificationMeta(
    'startMinute',
  );
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
    'start_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMinuteMeta = const VerificationMeta(
    'endMinute',
  );
  @override
  late final GeneratedColumn<int> endMinute = GeneratedColumn<int>(
    'end_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    weekday,
    startMinute,
    endMinute,
    enabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sponsor_availability';
  @override
  VerificationContext validateIntegrity(
    Insertable<SponsorAvailabilityData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('weekday')) {
      context.handle(
        _weekdayMeta,
        weekday.isAcceptableOrUnknown(data['weekday']!, _weekdayMeta),
      );
    }
    if (data.containsKey('start_minute')) {
      context.handle(
        _startMinuteMeta,
        startMinute.isAcceptableOrUnknown(
          data['start_minute']!,
          _startMinuteMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startMinuteMeta);
    }
    if (data.containsKey('end_minute')) {
      context.handle(
        _endMinuteMeta,
        endMinute.isAcceptableOrUnknown(data['end_minute']!, _endMinuteMeta),
      );
    } else if (isInserting) {
      context.missing(_endMinuteMeta);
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
  Set<GeneratedColumn> get $primaryKey => {weekday};
  @override
  SponsorAvailabilityData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SponsorAvailabilityData(
      weekday: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekday'],
      )!,
      startMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minute'],
      )!,
      endMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_minute'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $SponsorAvailabilityTable createAlias(String alias) {
    return $SponsorAvailabilityTable(attachedDatabase, alias);
  }
}

class SponsorAvailabilityData extends DataClass
    implements Insertable<SponsorAvailabilityData> {
  final int weekday;
  final int startMinute;
  final int endMinute;
  final bool enabled;
  const SponsorAvailabilityData({
    required this.weekday,
    required this.startMinute,
    required this.endMinute,
    required this.enabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['weekday'] = Variable<int>(weekday);
    map['start_minute'] = Variable<int>(startMinute);
    map['end_minute'] = Variable<int>(endMinute);
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  SponsorAvailabilityCompanion toCompanion(bool nullToAbsent) {
    return SponsorAvailabilityCompanion(
      weekday: Value(weekday),
      startMinute: Value(startMinute),
      endMinute: Value(endMinute),
      enabled: Value(enabled),
    );
  }

  factory SponsorAvailabilityData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SponsorAvailabilityData(
      weekday: serializer.fromJson<int>(json['weekday']),
      startMinute: serializer.fromJson<int>(json['startMinute']),
      endMinute: serializer.fromJson<int>(json['endMinute']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'weekday': serializer.toJson<int>(weekday),
      'startMinute': serializer.toJson<int>(startMinute),
      'endMinute': serializer.toJson<int>(endMinute),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  SponsorAvailabilityData copyWith({
    int? weekday,
    int? startMinute,
    int? endMinute,
    bool? enabled,
  }) => SponsorAvailabilityData(
    weekday: weekday ?? this.weekday,
    startMinute: startMinute ?? this.startMinute,
    endMinute: endMinute ?? this.endMinute,
    enabled: enabled ?? this.enabled,
  );
  SponsorAvailabilityData copyWithCompanion(SponsorAvailabilityCompanion data) {
    return SponsorAvailabilityData(
      weekday: data.weekday.present ? data.weekday.value : this.weekday,
      startMinute: data.startMinute.present
          ? data.startMinute.value
          : this.startMinute,
      endMinute: data.endMinute.present ? data.endMinute.value : this.endMinute,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SponsorAvailabilityData(')
          ..write('weekday: $weekday, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(weekday, startMinute, endMinute, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SponsorAvailabilityData &&
          other.weekday == this.weekday &&
          other.startMinute == this.startMinute &&
          other.endMinute == this.endMinute &&
          other.enabled == this.enabled);
}

class SponsorAvailabilityCompanion
    extends UpdateCompanion<SponsorAvailabilityData> {
  final Value<int> weekday;
  final Value<int> startMinute;
  final Value<int> endMinute;
  final Value<bool> enabled;
  const SponsorAvailabilityCompanion({
    this.weekday = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
    this.enabled = const Value.absent(),
  });
  SponsorAvailabilityCompanion.insert({
    this.weekday = const Value.absent(),
    required int startMinute,
    required int endMinute,
    this.enabled = const Value.absent(),
  }) : startMinute = Value(startMinute),
       endMinute = Value(endMinute);
  static Insertable<SponsorAvailabilityData> custom({
    Expression<int>? weekday,
    Expression<int>? startMinute,
    Expression<int>? endMinute,
    Expression<bool>? enabled,
  }) {
    return RawValuesInsertable({
      if (weekday != null) 'weekday': weekday,
      if (startMinute != null) 'start_minute': startMinute,
      if (endMinute != null) 'end_minute': endMinute,
      if (enabled != null) 'enabled': enabled,
    });
  }

  SponsorAvailabilityCompanion copyWith({
    Value<int>? weekday,
    Value<int>? startMinute,
    Value<int>? endMinute,
    Value<bool>? enabled,
  }) {
    return SponsorAvailabilityCompanion(
      weekday: weekday ?? this.weekday,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (weekday.present) {
      map['weekday'] = Variable<int>(weekday.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (endMinute.present) {
      map['end_minute'] = Variable<int>(endMinute.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SponsorAvailabilityCompanion(')
          ..write('weekday: $weekday, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }
}

class $SponsorBackupContactsTable extends SponsorBackupContacts
    with TableInfo<$SponsorBackupContactsTable, SponsorBackupContact> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SponsorBackupContactsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, phone];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sponsor_backup_contacts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SponsorBackupContact> instance, {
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
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SponsorBackupContact map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SponsorBackupContact(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      )!,
    );
  }

  @override
  $SponsorBackupContactsTable createAlias(String alias) {
    return $SponsorBackupContactsTable(attachedDatabase, alias);
  }
}

class SponsorBackupContact extends DataClass
    implements Insertable<SponsorBackupContact> {
  final int id;
  final String name;
  final String phone;
  const SponsorBackupContact({
    required this.id,
    required this.name,
    required this.phone,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['phone'] = Variable<String>(phone);
    return map;
  }

  SponsorBackupContactsCompanion toCompanion(bool nullToAbsent) {
    return SponsorBackupContactsCompanion(
      id: Value(id),
      name: Value(name),
      phone: Value(phone),
    );
  }

  factory SponsorBackupContact.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SponsorBackupContact(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String>(json['phone']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String>(phone),
    };
  }

  SponsorBackupContact copyWith({int? id, String? name, String? phone}) =>
      SponsorBackupContact(
        id: id ?? this.id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
      );
  SponsorBackupContact copyWithCompanion(SponsorBackupContactsCompanion data) {
    return SponsorBackupContact(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SponsorBackupContact(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, phone);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SponsorBackupContact &&
          other.id == this.id &&
          other.name == this.name &&
          other.phone == this.phone);
}

class SponsorBackupContactsCompanion
    extends UpdateCompanion<SponsorBackupContact> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> phone;
  const SponsorBackupContactsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
  });
  SponsorBackupContactsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.phone = const Value.absent(),
  }) : name = Value(name);
  static Insertable<SponsorBackupContact> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? phone,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
    });
  }

  SponsorBackupContactsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? phone,
  }) {
    return SponsorBackupContactsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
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
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SponsorBackupContactsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone')
          ..write(')'))
        .toString();
  }
}

class $SponsorAppointmentsTable extends SponsorAppointments
    with TableInfo<$SponsorAppointmentsTable, SponsorAppointment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SponsorAppointmentsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<int> minute = GeneratedColumn<int>(
    'minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, localDate, minute];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sponsor_appointments';
  @override
  VerificationContext validateIntegrity(
    Insertable<SponsorAppointment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('minute')) {
      context.handle(
        _minuteMeta,
        minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta),
      );
    } else if (isInserting) {
      context.missing(_minuteMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SponsorAppointment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SponsorAppointment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      )!,
      minute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minute'],
      )!,
    );
  }

  @override
  $SponsorAppointmentsTable createAlias(String alias) {
    return $SponsorAppointmentsTable(attachedDatabase, alias);
  }
}

class SponsorAppointment extends DataClass
    implements Insertable<SponsorAppointment> {
  final int id;
  final String localDate;
  final int minute;
  const SponsorAppointment({
    required this.id,
    required this.localDate,
    required this.minute,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['local_date'] = Variable<String>(localDate);
    map['minute'] = Variable<int>(minute);
    return map;
  }

  SponsorAppointmentsCompanion toCompanion(bool nullToAbsent) {
    return SponsorAppointmentsCompanion(
      id: Value(id),
      localDate: Value(localDate),
      minute: Value(minute),
    );
  }

  factory SponsorAppointment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SponsorAppointment(
      id: serializer.fromJson<int>(json['id']),
      localDate: serializer.fromJson<String>(json['localDate']),
      minute: serializer.fromJson<int>(json['minute']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'localDate': serializer.toJson<String>(localDate),
      'minute': serializer.toJson<int>(minute),
    };
  }

  SponsorAppointment copyWith({int? id, String? localDate, int? minute}) =>
      SponsorAppointment(
        id: id ?? this.id,
        localDate: localDate ?? this.localDate,
        minute: minute ?? this.minute,
      );
  SponsorAppointment copyWithCompanion(SponsorAppointmentsCompanion data) {
    return SponsorAppointment(
      id: data.id.present ? data.id.value : this.id,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      minute: data.minute.present ? data.minute.value : this.minute,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SponsorAppointment(')
          ..write('id: $id, ')
          ..write('localDate: $localDate, ')
          ..write('minute: $minute')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, localDate, minute);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SponsorAppointment &&
          other.id == this.id &&
          other.localDate == this.localDate &&
          other.minute == this.minute);
}

class SponsorAppointmentsCompanion extends UpdateCompanion<SponsorAppointment> {
  final Value<int> id;
  final Value<String> localDate;
  final Value<int> minute;
  const SponsorAppointmentsCompanion({
    this.id = const Value.absent(),
    this.localDate = const Value.absent(),
    this.minute = const Value.absent(),
  });
  SponsorAppointmentsCompanion.insert({
    this.id = const Value.absent(),
    required String localDate,
    required int minute,
  }) : localDate = Value(localDate),
       minute = Value(minute);
  static Insertable<SponsorAppointment> custom({
    Expression<int>? id,
    Expression<String>? localDate,
    Expression<int>? minute,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (localDate != null) 'local_date': localDate,
      if (minute != null) 'minute': minute,
    });
  }

  SponsorAppointmentsCompanion copyWith({
    Value<int>? id,
    Value<String>? localDate,
    Value<int>? minute,
  }) {
    return SponsorAppointmentsCompanion(
      id: id ?? this.id,
      localDate: localDate ?? this.localDate,
      minute: minute ?? this.minute,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (minute.present) {
      map['minute'] = Variable<int>(minute.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SponsorAppointmentsCompanion(')
          ..write('id: $id, ')
          ..write('localDate: $localDate, ')
          ..write('minute: $minute')
          ..write(')'))
        .toString();
  }
}

class $SponsorTopicsTable extends SponsorTopics
    with TableInfo<$SponsorTopicsTable, SponsorTopic> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SponsorTopicsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _takeawayMeta = const VerificationMeta(
    'takeaway',
  );
  @override
  late final GeneratedColumn<String> takeaway = GeneratedColumn<String>(
    'takeaway',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _takeawayDocumentMeta = const VerificationMeta(
    'takeawayDocument',
  );
  @override
  late final GeneratedColumn<String> takeawayDocument = GeneratedColumn<String>(
    'takeaway_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAtUtc =
      GeneratedColumn<DateTime>(
        'created_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SponsorTopicsTable.$convertercreatedAtUtc);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAtUtc =
      GeneratedColumn<DateTime>(
        'updated_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SponsorTopicsTable.$converterupdatedAtUtc);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime>
  discussedAtUtc = GeneratedColumn<DateTime>(
    'discussed_at_utc',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  ).withConverter<DateTime?>($SponsorTopicsTable.$converterdiscussedAtUtcn);
  static const VerificationMeta _discussedPeriodIdMeta = const VerificationMeta(
    'discussedPeriodId',
  );
  @override
  late final GeneratedColumn<int> discussedPeriodId = GeneratedColumn<int>(
    'discussed_period_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    takeaway,
    takeawayDocument,
    createdAtUtc,
    updatedAtUtc,
    discussedAtUtc,
    discussedPeriodId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sponsor_topics';
  @override
  VerificationContext validateIntegrity(
    Insertable<SponsorTopic> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('takeaway')) {
      context.handle(
        _takeawayMeta,
        takeaway.isAcceptableOrUnknown(data['takeaway']!, _takeawayMeta),
      );
    }
    if (data.containsKey('takeaway_document')) {
      context.handle(
        _takeawayDocumentMeta,
        takeawayDocument.isAcceptableOrUnknown(
          data['takeaway_document']!,
          _takeawayDocumentMeta,
        ),
      );
    }
    if (data.containsKey('discussed_period_id')) {
      context.handle(
        _discussedPeriodIdMeta,
        discussedPeriodId.isAcceptableOrUnknown(
          data['discussed_period_id']!,
          _discussedPeriodIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SponsorTopic map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SponsorTopic(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      takeaway: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}takeaway'],
      )!,
      takeawayDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}takeaway_document'],
      ),
      createdAtUtc: $SponsorTopicsTable.$convertercreatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at_utc'],
        )!,
      ),
      updatedAtUtc: $SponsorTopicsTable.$converterupdatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at_utc'],
        )!,
      ),
      discussedAtUtc: $SponsorTopicsTable.$converterdiscussedAtUtcn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}discussed_at_utc'],
        ),
      ),
      discussedPeriodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}discussed_period_id'],
      ),
    );
  }

  @override
  $SponsorTopicsTable createAlias(String alias) {
    return $SponsorTopicsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime, DateTime> $converterupdatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime, DateTime> $converterdiscussedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime?, DateTime?> $converterdiscussedAtUtcn =
      NullAwareTypeConverter.wrap($converterdiscussedAtUtc);
}

class SponsorTopic extends DataClass implements Insertable<SponsorTopic> {
  final int id;
  final String title;
  final String takeaway;
  final String? takeawayDocument;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final DateTime? discussedAtUtc;
  final int? discussedPeriodId;
  const SponsorTopic({
    required this.id,
    required this.title,
    required this.takeaway,
    this.takeawayDocument,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.discussedAtUtc,
    this.discussedPeriodId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['takeaway'] = Variable<String>(takeaway);
    if (!nullToAbsent || takeawayDocument != null) {
      map['takeaway_document'] = Variable<String>(takeawayDocument);
    }
    {
      map['created_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$convertercreatedAtUtc.toSql(createdAtUtc),
      );
    }
    {
      map['updated_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$converterupdatedAtUtc.toSql(updatedAtUtc),
      );
    }
    if (!nullToAbsent || discussedAtUtc != null) {
      map['discussed_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$converterdiscussedAtUtcn.toSql(discussedAtUtc),
      );
    }
    if (!nullToAbsent || discussedPeriodId != null) {
      map['discussed_period_id'] = Variable<int>(discussedPeriodId);
    }
    return map;
  }

  SponsorTopicsCompanion toCompanion(bool nullToAbsent) {
    return SponsorTopicsCompanion(
      id: Value(id),
      title: Value(title),
      takeaway: Value(takeaway),
      takeawayDocument: takeawayDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(takeawayDocument),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
      discussedAtUtc: discussedAtUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(discussedAtUtc),
      discussedPeriodId: discussedPeriodId == null && nullToAbsent
          ? const Value.absent()
          : Value(discussedPeriodId),
    );
  }

  factory SponsorTopic.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SponsorTopic(
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      takeaway: serializer.fromJson<String>(json['takeaway']),
      takeawayDocument: serializer.fromJson<String?>(json['takeawayDocument']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
      discussedAtUtc: serializer.fromJson<DateTime?>(json['discussedAtUtc']),
      discussedPeriodId: serializer.fromJson<int?>(json['discussedPeriodId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'takeaway': serializer.toJson<String>(takeaway),
      'takeawayDocument': serializer.toJson<String?>(takeawayDocument),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
      'discussedAtUtc': serializer.toJson<DateTime?>(discussedAtUtc),
      'discussedPeriodId': serializer.toJson<int?>(discussedPeriodId),
    };
  }

  SponsorTopic copyWith({
    int? id,
    String? title,
    String? takeaway,
    Value<String?> takeawayDocument = const Value.absent(),
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
    Value<DateTime?> discussedAtUtc = const Value.absent(),
    Value<int?> discussedPeriodId = const Value.absent(),
  }) => SponsorTopic(
    id: id ?? this.id,
    title: title ?? this.title,
    takeaway: takeaway ?? this.takeaway,
    takeawayDocument: takeawayDocument.present
        ? takeawayDocument.value
        : this.takeawayDocument,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    discussedAtUtc: discussedAtUtc.present
        ? discussedAtUtc.value
        : this.discussedAtUtc,
    discussedPeriodId: discussedPeriodId.present
        ? discussedPeriodId.value
        : this.discussedPeriodId,
  );
  SponsorTopic copyWithCompanion(SponsorTopicsCompanion data) {
    return SponsorTopic(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      takeaway: data.takeaway.present ? data.takeaway.value : this.takeaway,
      takeawayDocument: data.takeawayDocument.present
          ? data.takeawayDocument.value
          : this.takeawayDocument,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
      discussedAtUtc: data.discussedAtUtc.present
          ? data.discussedAtUtc.value
          : this.discussedAtUtc,
      discussedPeriodId: data.discussedPeriodId.present
          ? data.discussedPeriodId.value
          : this.discussedPeriodId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SponsorTopic(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('takeaway: $takeaway, ')
          ..write('takeawayDocument: $takeawayDocument, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('discussedAtUtc: $discussedAtUtc, ')
          ..write('discussedPeriodId: $discussedPeriodId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    takeaway,
    takeawayDocument,
    createdAtUtc,
    updatedAtUtc,
    discussedAtUtc,
    discussedPeriodId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SponsorTopic &&
          other.id == this.id &&
          other.title == this.title &&
          other.takeaway == this.takeaway &&
          other.takeawayDocument == this.takeawayDocument &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc &&
          other.discussedAtUtc == this.discussedAtUtc &&
          other.discussedPeriodId == this.discussedPeriodId);
}

class SponsorTopicsCompanion extends UpdateCompanion<SponsorTopic> {
  final Value<int> id;
  final Value<String> title;
  final Value<String> takeaway;
  final Value<String?> takeawayDocument;
  final Value<DateTime> createdAtUtc;
  final Value<DateTime> updatedAtUtc;
  final Value<DateTime?> discussedAtUtc;
  final Value<int?> discussedPeriodId;
  const SponsorTopicsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.takeaway = const Value.absent(),
    this.takeawayDocument = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.discussedAtUtc = const Value.absent(),
    this.discussedPeriodId = const Value.absent(),
  });
  SponsorTopicsCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    this.takeaway = const Value.absent(),
    this.takeawayDocument = const Value.absent(),
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
    this.discussedAtUtc = const Value.absent(),
    this.discussedPeriodId = const Value.absent(),
  }) : title = Value(title),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<SponsorTopic> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<String>? takeaway,
    Expression<String>? takeawayDocument,
    Expression<DateTime>? createdAtUtc,
    Expression<DateTime>? updatedAtUtc,
    Expression<DateTime>? discussedAtUtc,
    Expression<int>? discussedPeriodId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (takeaway != null) 'takeaway': takeaway,
      if (takeawayDocument != null) 'takeaway_document': takeawayDocument,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (discussedAtUtc != null) 'discussed_at_utc': discussedAtUtc,
      if (discussedPeriodId != null) 'discussed_period_id': discussedPeriodId,
    });
  }

  SponsorTopicsCompanion copyWith({
    Value<int>? id,
    Value<String>? title,
    Value<String>? takeaway,
    Value<String?>? takeawayDocument,
    Value<DateTime>? createdAtUtc,
    Value<DateTime>? updatedAtUtc,
    Value<DateTime?>? discussedAtUtc,
    Value<int?>? discussedPeriodId,
  }) {
    return SponsorTopicsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      takeaway: takeaway ?? this.takeaway,
      takeawayDocument: takeawayDocument ?? this.takeawayDocument,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      discussedAtUtc: discussedAtUtc ?? this.discussedAtUtc,
      discussedPeriodId: discussedPeriodId ?? this.discussedPeriodId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (takeaway.present) {
      map['takeaway'] = Variable<String>(takeaway.value);
    }
    if (takeawayDocument.present) {
      map['takeaway_document'] = Variable<String>(takeawayDocument.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$convertercreatedAtUtc.toSql(createdAtUtc.value),
      );
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$converterupdatedAtUtc.toSql(updatedAtUtc.value),
      );
    }
    if (discussedAtUtc.present) {
      map['discussed_at_utc'] = Variable<DateTime>(
        $SponsorTopicsTable.$converterdiscussedAtUtcn.toSql(
          discussedAtUtc.value,
        ),
      );
    }
    if (discussedPeriodId.present) {
      map['discussed_period_id'] = Variable<int>(discussedPeriodId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SponsorTopicsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('takeaway: $takeaway, ')
          ..write('takeawayDocument: $takeawayDocument, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('discussedAtUtc: $discussedAtUtc, ')
          ..write('discussedPeriodId: $discussedPeriodId')
          ..write(')'))
        .toString();
  }
}

class $OnboardingDraftsTable extends OnboardingDrafts
    with TableInfo<$OnboardingDraftsTable, OnboardingDraft> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OnboardingDraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'onboarding_drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<OnboardingDraft> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OnboardingDraft map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OnboardingDraft(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $OnboardingDraftsTable createAlias(String alias) {
    return $OnboardingDraftsTable(attachedDatabase, alias);
  }
}

class OnboardingDraft extends DataClass implements Insertable<OnboardingDraft> {
  final int id;
  final String payload;
  const OnboardingDraft({required this.id, required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  OnboardingDraftsCompanion toCompanion(bool nullToAbsent) {
    return OnboardingDraftsCompanion(id: Value(id), payload: Value(payload));
  }

  factory OnboardingDraft.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OnboardingDraft(
      id: serializer.fromJson<int>(json['id']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'payload': serializer.toJson<String>(payload),
    };
  }

  OnboardingDraft copyWith({int? id, String? payload}) =>
      OnboardingDraft(id: id ?? this.id, payload: payload ?? this.payload);
  OnboardingDraft copyWithCompanion(OnboardingDraftsCompanion data) {
    return OnboardingDraft(
      id: data.id.present ? data.id.value : this.id,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OnboardingDraft(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OnboardingDraft &&
          other.id == this.id &&
          other.payload == this.payload);
}

class OnboardingDraftsCompanion extends UpdateCompanion<OnboardingDraft> {
  final Value<int> id;
  final Value<String> payload;
  const OnboardingDraftsCompanion({
    this.id = const Value.absent(),
    this.payload = const Value.absent(),
  });
  OnboardingDraftsCompanion.insert({
    this.id = const Value.absent(),
    required String payload,
  }) : payload = Value(payload);
  static Insertable<OnboardingDraft> custom({
    Expression<int>? id,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (payload != null) 'payload': payload,
    });
  }

  OnboardingDraftsCompanion copyWith({Value<int>? id, Value<String>? payload}) {
    return OnboardingDraftsCompanion(
      id: id ?? this.id,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OnboardingDraftsCompanion(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $StyleSettingsTable extends StyleSettings
    with TableInfo<$StyleSettingsTable, StyleSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StyleSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, revision, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'style_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<StyleSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    } else if (isInserting) {
      context.missing(_revisionMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StyleSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StyleSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $StyleSettingsTable createAlias(String alias) {
    return $StyleSettingsTable(attachedDatabase, alias);
  }
}

class StyleSetting extends DataClass implements Insertable<StyleSetting> {
  final int id;
  final int revision;
  final String payload;
  const StyleSetting({
    required this.id,
    required this.revision,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['revision'] = Variable<int>(revision);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  StyleSettingsCompanion toCompanion(bool nullToAbsent) {
    return StyleSettingsCompanion(
      id: Value(id),
      revision: Value(revision),
      payload: Value(payload),
    );
  }

  factory StyleSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StyleSetting(
      id: serializer.fromJson<int>(json['id']),
      revision: serializer.fromJson<int>(json['revision']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'revision': serializer.toJson<int>(revision),
      'payload': serializer.toJson<String>(payload),
    };
  }

  StyleSetting copyWith({int? id, int? revision, String? payload}) =>
      StyleSetting(
        id: id ?? this.id,
        revision: revision ?? this.revision,
        payload: payload ?? this.payload,
      );
  StyleSetting copyWithCompanion(StyleSettingsCompanion data) {
    return StyleSetting(
      id: data.id.present ? data.id.value : this.id,
      revision: data.revision.present ? data.revision.value : this.revision,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StyleSetting(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, revision, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StyleSetting &&
          other.id == this.id &&
          other.revision == this.revision &&
          other.payload == this.payload);
}

class StyleSettingsCompanion extends UpdateCompanion<StyleSetting> {
  final Value<int> id;
  final Value<int> revision;
  final Value<String> payload;
  const StyleSettingsCompanion({
    this.id = const Value.absent(),
    this.revision = const Value.absent(),
    this.payload = const Value.absent(),
  });
  StyleSettingsCompanion.insert({
    this.id = const Value.absent(),
    required int revision,
    required String payload,
  }) : revision = Value(revision),
       payload = Value(payload);
  static Insertable<StyleSetting> custom({
    Expression<int>? id,
    Expression<int>? revision,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (revision != null) 'revision': revision,
      if (payload != null) 'payload': payload,
    });
  }

  StyleSettingsCompanion copyWith({
    Value<int>? id,
    Value<int>? revision,
    Value<String>? payload,
  }) {
    return StyleSettingsCompanion(
      id: id ?? this.id,
      revision: revision ?? this.revision,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StyleSettingsCompanion(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $SurvivalSessionsTable extends SurvivalSessions
    with TableInfo<$SurvivalSessionsTable, SurvivalSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SurvivalSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'survival_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SurvivalSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SurvivalSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SurvivalSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $SurvivalSessionsTable createAlias(String alias) {
    return $SurvivalSessionsTable(attachedDatabase, alias);
  }
}

class SurvivalSession extends DataClass implements Insertable<SurvivalSession> {
  final int id;
  final String payload;
  const SurvivalSession({required this.id, required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  SurvivalSessionsCompanion toCompanion(bool nullToAbsent) {
    return SurvivalSessionsCompanion(id: Value(id), payload: Value(payload));
  }

  factory SurvivalSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SurvivalSession(
      id: serializer.fromJson<int>(json['id']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'payload': serializer.toJson<String>(payload),
    };
  }

  SurvivalSession copyWith({int? id, String? payload}) =>
      SurvivalSession(id: id ?? this.id, payload: payload ?? this.payload);
  SurvivalSession copyWithCompanion(SurvivalSessionsCompanion data) {
    return SurvivalSession(
      id: data.id.present ? data.id.value : this.id,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SurvivalSession(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SurvivalSession &&
          other.id == this.id &&
          other.payload == this.payload);
}

class SurvivalSessionsCompanion extends UpdateCompanion<SurvivalSession> {
  final Value<int> id;
  final Value<String> payload;
  const SurvivalSessionsCompanion({
    this.id = const Value.absent(),
    this.payload = const Value.absent(),
  });
  SurvivalSessionsCompanion.insert({
    this.id = const Value.absent(),
    required String payload,
  }) : payload = Value(payload);
  static Insertable<SurvivalSession> custom({
    Expression<int>? id,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (payload != null) 'payload': payload,
    });
  }

  SurvivalSessionsCompanion copyWith({Value<int>? id, Value<String>? payload}) {
    return SurvivalSessionsCompanion(
      id: id ?? this.id,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SurvivalSessionsCompanion(')
          ..write('id: $id, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $SurvivalNotesTable extends SurvivalNotes
    with TableInfo<$SurvivalNotesTable, SurvivalNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SurvivalNotesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyDocumentMeta = const VerificationMeta(
    'bodyDocument',
  );
  @override
  late final GeneratedColumn<String> bodyDocument = GeneratedColumn<String>(
    'body_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAtUtc =
      GeneratedColumn<DateTime>(
        'created_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SurvivalNotesTable.$convertercreatedAtUtc);
  static const VerificationMeta _periodIdMeta = const VerificationMeta(
    'periodId',
  );
  @override
  late final GeneratedColumn<int> periodId = GeneratedColumn<int>(
    'period_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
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
  static const VerificationMeta _publishedMeta = const VerificationMeta(
    'published',
  );
  @override
  late final GeneratedColumn<bool> published = GeneratedColumn<bool>(
    'published',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("published" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    body,
    bodyDocument,
    createdAtUtc,
    periodId,
    title,
    published,
    localDate,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'survival_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<SurvivalNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('body_document')) {
      context.handle(
        _bodyDocumentMeta,
        bodyDocument.isAcceptableOrUnknown(
          data['body_document']!,
          _bodyDocumentMeta,
        ),
      );
    }
    if (data.containsKey('period_id')) {
      context.handle(
        _periodIdMeta,
        periodId.isAcceptableOrUnknown(data['period_id']!, _periodIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('published')) {
      context.handle(
        _publishedMeta,
        published.isAcceptableOrUnknown(data['published']!, _publishedMeta),
      );
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SurvivalNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SurvivalNote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      bodyDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_document'],
      ),
      createdAtUtc: $SurvivalNotesTable.$convertercreatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at_utc'],
        )!,
      ),
      periodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}period_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      published: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}published'],
      )!,
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      ),
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $SurvivalNotesTable createAlias(String alias) {
    return $SurvivalNotesTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAtUtc =
      const UtcInstant();
}

class SurvivalNote extends DataClass implements Insertable<SurvivalNote> {
  final int id;
  final String body;
  final String? bodyDocument;
  final DateTime createdAtUtc;
  final int? periodId;
  final String? title;
  final bool published;
  final String? localDate;
  final int revision;
  const SurvivalNote({
    required this.id,
    required this.body,
    this.bodyDocument,
    required this.createdAtUtc,
    this.periodId,
    this.title,
    required this.published,
    this.localDate,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || bodyDocument != null) {
      map['body_document'] = Variable<String>(bodyDocument);
    }
    {
      map['created_at_utc'] = Variable<DateTime>(
        $SurvivalNotesTable.$convertercreatedAtUtc.toSql(createdAtUtc),
      );
    }
    if (!nullToAbsent || periodId != null) {
      map['period_id'] = Variable<int>(periodId);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['published'] = Variable<bool>(published);
    if (!nullToAbsent || localDate != null) {
      map['local_date'] = Variable<String>(localDate);
    }
    map['revision'] = Variable<int>(revision);
    return map;
  }

  SurvivalNotesCompanion toCompanion(bool nullToAbsent) {
    return SurvivalNotesCompanion(
      id: Value(id),
      body: Value(body),
      bodyDocument: bodyDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyDocument),
      createdAtUtc: Value(createdAtUtc),
      periodId: periodId == null && nullToAbsent
          ? const Value.absent()
          : Value(periodId),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      published: Value(published),
      localDate: localDate == null && nullToAbsent
          ? const Value.absent()
          : Value(localDate),
      revision: Value(revision),
    );
  }

  factory SurvivalNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SurvivalNote(
      id: serializer.fromJson<int>(json['id']),
      body: serializer.fromJson<String>(json['body']),
      bodyDocument: serializer.fromJson<String?>(json['bodyDocument']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      periodId: serializer.fromJson<int?>(json['periodId']),
      title: serializer.fromJson<String?>(json['title']),
      published: serializer.fromJson<bool>(json['published']),
      localDate: serializer.fromJson<String?>(json['localDate']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'body': serializer.toJson<String>(body),
      'bodyDocument': serializer.toJson<String?>(bodyDocument),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'periodId': serializer.toJson<int?>(periodId),
      'title': serializer.toJson<String?>(title),
      'published': serializer.toJson<bool>(published),
      'localDate': serializer.toJson<String?>(localDate),
      'revision': serializer.toJson<int>(revision),
    };
  }

  SurvivalNote copyWith({
    int? id,
    String? body,
    Value<String?> bodyDocument = const Value.absent(),
    DateTime? createdAtUtc,
    Value<int?> periodId = const Value.absent(),
    Value<String?> title = const Value.absent(),
    bool? published,
    Value<String?> localDate = const Value.absent(),
    int? revision,
  }) => SurvivalNote(
    id: id ?? this.id,
    body: body ?? this.body,
    bodyDocument: bodyDocument.present ? bodyDocument.value : this.bodyDocument,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    periodId: periodId.present ? periodId.value : this.periodId,
    title: title.present ? title.value : this.title,
    published: published ?? this.published,
    localDate: localDate.present ? localDate.value : this.localDate,
    revision: revision ?? this.revision,
  );
  SurvivalNote copyWithCompanion(SurvivalNotesCompanion data) {
    return SurvivalNote(
      id: data.id.present ? data.id.value : this.id,
      body: data.body.present ? data.body.value : this.body,
      bodyDocument: data.bodyDocument.present
          ? data.bodyDocument.value
          : this.bodyDocument,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      periodId: data.periodId.present ? data.periodId.value : this.periodId,
      title: data.title.present ? data.title.value : this.title,
      published: data.published.present ? data.published.value : this.published,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SurvivalNote(')
          ..write('id: $id, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('periodId: $periodId, ')
          ..write('title: $title, ')
          ..write('published: $published, ')
          ..write('localDate: $localDate, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    body,
    bodyDocument,
    createdAtUtc,
    periodId,
    title,
    published,
    localDate,
    revision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SurvivalNote &&
          other.id == this.id &&
          other.body == this.body &&
          other.bodyDocument == this.bodyDocument &&
          other.createdAtUtc == this.createdAtUtc &&
          other.periodId == this.periodId &&
          other.title == this.title &&
          other.published == this.published &&
          other.localDate == this.localDate &&
          other.revision == this.revision);
}

class SurvivalNotesCompanion extends UpdateCompanion<SurvivalNote> {
  final Value<int> id;
  final Value<String> body;
  final Value<String?> bodyDocument;
  final Value<DateTime> createdAtUtc;
  final Value<int?> periodId;
  final Value<String?> title;
  final Value<bool> published;
  final Value<String?> localDate;
  final Value<int> revision;
  const SurvivalNotesCompanion({
    this.id = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyDocument = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.periodId = const Value.absent(),
    this.title = const Value.absent(),
    this.published = const Value.absent(),
    this.localDate = const Value.absent(),
    this.revision = const Value.absent(),
  });
  SurvivalNotesCompanion.insert({
    this.id = const Value.absent(),
    required String body,
    this.bodyDocument = const Value.absent(),
    required DateTime createdAtUtc,
    this.periodId = const Value.absent(),
    this.title = const Value.absent(),
    this.published = const Value.absent(),
    this.localDate = const Value.absent(),
    this.revision = const Value.absent(),
  }) : body = Value(body),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<SurvivalNote> custom({
    Expression<int>? id,
    Expression<String>? body,
    Expression<String>? bodyDocument,
    Expression<DateTime>? createdAtUtc,
    Expression<int>? periodId,
    Expression<String>? title,
    Expression<bool>? published,
    Expression<String>? localDate,
    Expression<int>? revision,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (body != null) 'body': body,
      if (bodyDocument != null) 'body_document': bodyDocument,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (periodId != null) 'period_id': periodId,
      if (title != null) 'title': title,
      if (published != null) 'published': published,
      if (localDate != null) 'local_date': localDate,
      if (revision != null) 'revision': revision,
    });
  }

  SurvivalNotesCompanion copyWith({
    Value<int>? id,
    Value<String>? body,
    Value<String?>? bodyDocument,
    Value<DateTime>? createdAtUtc,
    Value<int?>? periodId,
    Value<String?>? title,
    Value<bool>? published,
    Value<String?>? localDate,
    Value<int>? revision,
  }) {
    return SurvivalNotesCompanion(
      id: id ?? this.id,
      body: body ?? this.body,
      bodyDocument: bodyDocument ?? this.bodyDocument,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      periodId: periodId ?? this.periodId,
      title: title ?? this.title,
      published: published ?? this.published,
      localDate: localDate ?? this.localDate,
      revision: revision ?? this.revision,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (bodyDocument.present) {
      map['body_document'] = Variable<String>(bodyDocument.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(
        $SurvivalNotesTable.$convertercreatedAtUtc.toSql(createdAtUtc.value),
      );
    }
    if (periodId.present) {
      map['period_id'] = Variable<int>(periodId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (published.present) {
      map['published'] = Variable<bool>(published.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SurvivalNotesCompanion(')
          ..write('id: $id, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('periodId: $periodId, ')
          ..write('title: $title, ')
          ..write('published: $published, ')
          ..write('localDate: $localDate, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }
}

class $PracticeCardsTable extends PracticeCards
    with TableInfo<$PracticeCardsTable, PracticeCardData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PracticeCardsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _cardTextMeta = const VerificationMeta(
    'cardText',
  );
  @override
  late final GeneratedColumn<String> cardText = GeneratedColumn<String>(
    'card_text',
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
  static const VerificationMeta _promptKindMeta = const VerificationMeta(
    'promptKind',
  );
  @override
  late final GeneratedColumn<String> promptKind = GeneratedColumn<String>(
    'prompt_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceReferenceMeta = const VerificationMeta(
    'sourceReference',
  );
  @override
  late final GeneratedColumn<String> sourceReference = GeneratedColumn<String>(
    'source_reference',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceNameMeta = const VerificationMeta(
    'sourceName',
  );
  @override
  late final GeneratedColumn<String> sourceName = GeneratedColumn<String>(
    'source_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceTextMeta = const VerificationMeta(
    'sourceText',
  );
  @override
  late final GeneratedColumn<String> sourceText = GeneratedColumn<String>(
    'source_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAtUtc =
      GeneratedColumn<DateTime>(
        'created_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($PracticeCardsTable.$convertercreatedAtUtc);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAtUtc =
      GeneratedColumn<DateTime>(
        'updated_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($PracticeCardsTable.$converterupdatedAtUtc);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime>
  activatedAtUtc = GeneratedColumn<DateTime>(
    'activated_at_utc',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  ).withConverter<DateTime?>($PracticeCardsTable.$converteractivatedAtUtcn);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    cardText,
    title,
    promptKind,
    status,
    sourceReference,
    sourceName,
    sourceText,
    createdAtUtc,
    updatedAtUtc,
    activatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'practice_cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<PracticeCardData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('card_text')) {
      context.handle(
        _cardTextMeta,
        cardText.isAcceptableOrUnknown(data['card_text']!, _cardTextMeta),
      );
    } else if (isInserting) {
      context.missing(_cardTextMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('prompt_kind')) {
      context.handle(
        _promptKindMeta,
        promptKind.isAcceptableOrUnknown(data['prompt_kind']!, _promptKindMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('source_reference')) {
      context.handle(
        _sourceReferenceMeta,
        sourceReference.isAcceptableOrUnknown(
          data['source_reference']!,
          _sourceReferenceMeta,
        ),
      );
    }
    if (data.containsKey('source_name')) {
      context.handle(
        _sourceNameMeta,
        sourceName.isAcceptableOrUnknown(data['source_name']!, _sourceNameMeta),
      );
    }
    if (data.containsKey('source_text')) {
      context.handle(
        _sourceTextMeta,
        sourceText.isAcceptableOrUnknown(data['source_text']!, _sourceTextMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PracticeCardData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PracticeCardData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      cardText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_text'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      promptKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prompt_kind'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      sourceReference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_reference'],
      ),
      sourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_name'],
      ),
      sourceText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_text'],
      ),
      createdAtUtc: $PracticeCardsTable.$convertercreatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at_utc'],
        )!,
      ),
      updatedAtUtc: $PracticeCardsTable.$converterupdatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at_utc'],
        )!,
      ),
      activatedAtUtc: $PracticeCardsTable.$converteractivatedAtUtcn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}activated_at_utc'],
        ),
      ),
    );
  }

  @override
  $PracticeCardsTable createAlias(String alias) {
    return $PracticeCardsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime, DateTime> $converterupdatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime, DateTime> $converteractivatedAtUtc =
      const UtcInstant();
  static TypeConverter<DateTime?, DateTime?> $converteractivatedAtUtcn =
      NullAwareTypeConverter.wrap($converteractivatedAtUtc);
}

class PracticeCardData extends DataClass
    implements Insertable<PracticeCardData> {
  final int id;
  final String cardText;
  final String? title;
  final String? promptKind;
  final String status;
  final String? sourceReference;
  final String? sourceName;
  final String? sourceText;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final DateTime? activatedAtUtc;
  const PracticeCardData({
    required this.id,
    required this.cardText,
    this.title,
    this.promptKind,
    required this.status,
    this.sourceReference,
    this.sourceName,
    this.sourceText,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.activatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['card_text'] = Variable<String>(cardText);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || promptKind != null) {
      map['prompt_kind'] = Variable<String>(promptKind);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || sourceReference != null) {
      map['source_reference'] = Variable<String>(sourceReference);
    }
    if (!nullToAbsent || sourceName != null) {
      map['source_name'] = Variable<String>(sourceName);
    }
    if (!nullToAbsent || sourceText != null) {
      map['source_text'] = Variable<String>(sourceText);
    }
    {
      map['created_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$convertercreatedAtUtc.toSql(createdAtUtc),
      );
    }
    {
      map['updated_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$converterupdatedAtUtc.toSql(updatedAtUtc),
      );
    }
    if (!nullToAbsent || activatedAtUtc != null) {
      map['activated_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$converteractivatedAtUtcn.toSql(activatedAtUtc),
      );
    }
    return map;
  }

  PracticeCardsCompanion toCompanion(bool nullToAbsent) {
    return PracticeCardsCompanion(
      id: Value(id),
      cardText: Value(cardText),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      promptKind: promptKind == null && nullToAbsent
          ? const Value.absent()
          : Value(promptKind),
      status: Value(status),
      sourceReference: sourceReference == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceReference),
      sourceName: sourceName == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceName),
      sourceText: sourceText == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceText),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
      activatedAtUtc: activatedAtUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(activatedAtUtc),
    );
  }

  factory PracticeCardData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PracticeCardData(
      id: serializer.fromJson<int>(json['id']),
      cardText: serializer.fromJson<String>(json['cardText']),
      title: serializer.fromJson<String?>(json['title']),
      promptKind: serializer.fromJson<String?>(json['promptKind']),
      status: serializer.fromJson<String>(json['status']),
      sourceReference: serializer.fromJson<String?>(json['sourceReference']),
      sourceName: serializer.fromJson<String?>(json['sourceName']),
      sourceText: serializer.fromJson<String?>(json['sourceText']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<DateTime>(json['updatedAtUtc']),
      activatedAtUtc: serializer.fromJson<DateTime?>(json['activatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'cardText': serializer.toJson<String>(cardText),
      'title': serializer.toJson<String?>(title),
      'promptKind': serializer.toJson<String?>(promptKind),
      'status': serializer.toJson<String>(status),
      'sourceReference': serializer.toJson<String?>(sourceReference),
      'sourceName': serializer.toJson<String?>(sourceName),
      'sourceText': serializer.toJson<String?>(sourceText),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<DateTime>(updatedAtUtc),
      'activatedAtUtc': serializer.toJson<DateTime?>(activatedAtUtc),
    };
  }

  PracticeCardData copyWith({
    int? id,
    String? cardText,
    Value<String?> title = const Value.absent(),
    Value<String?> promptKind = const Value.absent(),
    String? status,
    Value<String?> sourceReference = const Value.absent(),
    Value<String?> sourceName = const Value.absent(),
    Value<String?> sourceText = const Value.absent(),
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
    Value<DateTime?> activatedAtUtc = const Value.absent(),
  }) => PracticeCardData(
    id: id ?? this.id,
    cardText: cardText ?? this.cardText,
    title: title.present ? title.value : this.title,
    promptKind: promptKind.present ? promptKind.value : this.promptKind,
    status: status ?? this.status,
    sourceReference: sourceReference.present
        ? sourceReference.value
        : this.sourceReference,
    sourceName: sourceName.present ? sourceName.value : this.sourceName,
    sourceText: sourceText.present ? sourceText.value : this.sourceText,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    activatedAtUtc: activatedAtUtc.present
        ? activatedAtUtc.value
        : this.activatedAtUtc,
  );
  PracticeCardData copyWithCompanion(PracticeCardsCompanion data) {
    return PracticeCardData(
      id: data.id.present ? data.id.value : this.id,
      cardText: data.cardText.present ? data.cardText.value : this.cardText,
      title: data.title.present ? data.title.value : this.title,
      promptKind: data.promptKind.present
          ? data.promptKind.value
          : this.promptKind,
      status: data.status.present ? data.status.value : this.status,
      sourceReference: data.sourceReference.present
          ? data.sourceReference.value
          : this.sourceReference,
      sourceName: data.sourceName.present
          ? data.sourceName.value
          : this.sourceName,
      sourceText: data.sourceText.present
          ? data.sourceText.value
          : this.sourceText,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
      activatedAtUtc: data.activatedAtUtc.present
          ? data.activatedAtUtc.value
          : this.activatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PracticeCardData(')
          ..write('id: $id, ')
          ..write('cardText: $cardText, ')
          ..write('title: $title, ')
          ..write('promptKind: $promptKind, ')
          ..write('status: $status, ')
          ..write('sourceReference: $sourceReference, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceText: $sourceText, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('activatedAtUtc: $activatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    cardText,
    title,
    promptKind,
    status,
    sourceReference,
    sourceName,
    sourceText,
    createdAtUtc,
    updatedAtUtc,
    activatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PracticeCardData &&
          other.id == this.id &&
          other.cardText == this.cardText &&
          other.title == this.title &&
          other.promptKind == this.promptKind &&
          other.status == this.status &&
          other.sourceReference == this.sourceReference &&
          other.sourceName == this.sourceName &&
          other.sourceText == this.sourceText &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc &&
          other.activatedAtUtc == this.activatedAtUtc);
}

class PracticeCardsCompanion extends UpdateCompanion<PracticeCardData> {
  final Value<int> id;
  final Value<String> cardText;
  final Value<String?> title;
  final Value<String?> promptKind;
  final Value<String> status;
  final Value<String?> sourceReference;
  final Value<String?> sourceName;
  final Value<String?> sourceText;
  final Value<DateTime> createdAtUtc;
  final Value<DateTime> updatedAtUtc;
  final Value<DateTime?> activatedAtUtc;
  const PracticeCardsCompanion({
    this.id = const Value.absent(),
    this.cardText = const Value.absent(),
    this.title = const Value.absent(),
    this.promptKind = const Value.absent(),
    this.status = const Value.absent(),
    this.sourceReference = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceText = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.activatedAtUtc = const Value.absent(),
  });
  PracticeCardsCompanion.insert({
    this.id = const Value.absent(),
    required String cardText,
    this.title = const Value.absent(),
    this.promptKind = const Value.absent(),
    required String status,
    this.sourceReference = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceText = const Value.absent(),
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
    this.activatedAtUtc = const Value.absent(),
  }) : cardText = Value(cardText),
       status = Value(status),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<PracticeCardData> custom({
    Expression<int>? id,
    Expression<String>? cardText,
    Expression<String>? title,
    Expression<String>? promptKind,
    Expression<String>? status,
    Expression<String>? sourceReference,
    Expression<String>? sourceName,
    Expression<String>? sourceText,
    Expression<DateTime>? createdAtUtc,
    Expression<DateTime>? updatedAtUtc,
    Expression<DateTime>? activatedAtUtc,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cardText != null) 'card_text': cardText,
      if (title != null) 'title': title,
      if (promptKind != null) 'prompt_kind': promptKind,
      if (status != null) 'status': status,
      if (sourceReference != null) 'source_reference': sourceReference,
      if (sourceName != null) 'source_name': sourceName,
      if (sourceText != null) 'source_text': sourceText,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (activatedAtUtc != null) 'activated_at_utc': activatedAtUtc,
    });
  }

  PracticeCardsCompanion copyWith({
    Value<int>? id,
    Value<String>? cardText,
    Value<String?>? title,
    Value<String?>? promptKind,
    Value<String>? status,
    Value<String?>? sourceReference,
    Value<String?>? sourceName,
    Value<String?>? sourceText,
    Value<DateTime>? createdAtUtc,
    Value<DateTime>? updatedAtUtc,
    Value<DateTime?>? activatedAtUtc,
  }) {
    return PracticeCardsCompanion(
      id: id ?? this.id,
      cardText: cardText ?? this.cardText,
      title: title ?? this.title,
      promptKind: promptKind ?? this.promptKind,
      status: status ?? this.status,
      sourceReference: sourceReference ?? this.sourceReference,
      sourceName: sourceName ?? this.sourceName,
      sourceText: sourceText ?? this.sourceText,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      activatedAtUtc: activatedAtUtc ?? this.activatedAtUtc,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (cardText.present) {
      map['card_text'] = Variable<String>(cardText.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (promptKind.present) {
      map['prompt_kind'] = Variable<String>(promptKind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sourceReference.present) {
      map['source_reference'] = Variable<String>(sourceReference.value);
    }
    if (sourceName.present) {
      map['source_name'] = Variable<String>(sourceName.value);
    }
    if (sourceText.present) {
      map['source_text'] = Variable<String>(sourceText.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$convertercreatedAtUtc.toSql(createdAtUtc.value),
      );
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$converterupdatedAtUtc.toSql(updatedAtUtc.value),
      );
    }
    if (activatedAtUtc.present) {
      map['activated_at_utc'] = Variable<DateTime>(
        $PracticeCardsTable.$converteractivatedAtUtcn.toSql(
          activatedAtUtc.value,
        ),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PracticeCardsCompanion(')
          ..write('id: $id, ')
          ..write('cardText: $cardText, ')
          ..write('title: $title, ')
          ..write('promptKind: $promptKind, ')
          ..write('status: $status, ')
          ..write('sourceReference: $sourceReference, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceText: $sourceText, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('activatedAtUtc: $activatedAtUtc')
          ..write(')'))
        .toString();
  }
}

class $DailyReflectionsTable extends DailyReflections
    with TableInfo<$DailyReflectionsTable, DailyReflection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyReflectionsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _periodIdMeta = const VerificationMeta(
    'periodId',
  );
  @override
  late final GeneratedColumn<int> periodId = GeneratedColumn<int>(
    'period_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
  );
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<int> mood = GeneratedColumn<int>(
    'mood',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _promptMeta = const VerificationMeta('prompt');
  @override
  late final GeneratedColumn<String> prompt = GeneratedColumn<String>(
    'prompt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('best'),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyDocumentMeta = const VerificationMeta(
    'bodyDocument',
  );
  @override
  late final GeneratedColumn<String> bodyDocument = GeneratedColumn<String>(
    'body_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteDocumentMeta = const VerificationMeta(
    'noteDocument',
  );
  @override
  late final GeneratedColumn<String> noteDocument = GeneratedColumn<String>(
    'note_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _practiceSnapshotMeta = const VerificationMeta(
    'practiceSnapshot',
  );
  @override
  late final GeneratedColumn<String> practiceSnapshot = GeneratedColumn<String>(
    'practice_snapshot',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _observationMeta = const VerificationMeta(
    'observation',
  );
  @override
  late final GeneratedColumn<String> observation = GeneratedColumn<String>(
    'observation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _practiceSelectedCardIdMeta =
      const VerificationMeta('practiceSelectedCardId');
  @override
  late final GeneratedColumn<int> practiceSelectedCardId = GeneratedColumn<int>(
    'practice_selected_card_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    periodId,
    localDate,
    mood,
    prompt,
    body,
    bodyDocument,
    noteDocument,
    practiceSnapshot,
    observation,
    note,
    completed,
    title,
    practiceSelectedCardId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_reflections';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyReflection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('period_id')) {
      context.handle(
        _periodIdMeta,
        periodId.isAcceptableOrUnknown(data['period_id']!, _periodIdMeta),
      );
    } else if (isInserting) {
      context.missing(_periodIdMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('prompt')) {
      context.handle(
        _promptMeta,
        prompt.isAcceptableOrUnknown(data['prompt']!, _promptMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('body_document')) {
      context.handle(
        _bodyDocumentMeta,
        bodyDocument.isAcceptableOrUnknown(
          data['body_document']!,
          _bodyDocumentMeta,
        ),
      );
    }
    if (data.containsKey('note_document')) {
      context.handle(
        _noteDocumentMeta,
        noteDocument.isAcceptableOrUnknown(
          data['note_document']!,
          _noteDocumentMeta,
        ),
      );
    }
    if (data.containsKey('practice_snapshot')) {
      context.handle(
        _practiceSnapshotMeta,
        practiceSnapshot.isAcceptableOrUnknown(
          data['practice_snapshot']!,
          _practiceSnapshotMeta,
        ),
      );
    }
    if (data.containsKey('observation')) {
      context.handle(
        _observationMeta,
        observation.isAcceptableOrUnknown(
          data['observation']!,
          _observationMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('practice_selected_card_id')) {
      context.handle(
        _practiceSelectedCardIdMeta,
        practiceSelectedCardId.isAcceptableOrUnknown(
          data['practice_selected_card_id']!,
          _practiceSelectedCardIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DailyReflection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyReflection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      periodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}period_id'],
      )!,
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      )!,
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood'],
      ),
      prompt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prompt'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      bodyDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_document'],
      ),
      noteDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_document'],
      ),
      practiceSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}practice_snapshot'],
      ),
      observation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}observation'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      practiceSelectedCardId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}practice_selected_card_id'],
      ),
    );
  }

  @override
  $DailyReflectionsTable createAlias(String alias) {
    return $DailyReflectionsTable(attachedDatabase, alias);
  }
}

class DailyReflection extends DataClass implements Insertable<DailyReflection> {
  final int id;
  final int periodId;
  final String localDate;
  final int? mood;
  final String prompt;
  final String body;
  final String? bodyDocument;
  final String? noteDocument;
  final String? practiceSnapshot;
  final String? observation;
  final String note;
  final bool completed;
  final String? title;
  final int? practiceSelectedCardId;
  const DailyReflection({
    required this.id,
    required this.periodId,
    required this.localDate,
    this.mood,
    required this.prompt,
    required this.body,
    this.bodyDocument,
    this.noteDocument,
    this.practiceSnapshot,
    this.observation,
    required this.note,
    required this.completed,
    this.title,
    this.practiceSelectedCardId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['period_id'] = Variable<int>(periodId);
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || mood != null) {
      map['mood'] = Variable<int>(mood);
    }
    map['prompt'] = Variable<String>(prompt);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || bodyDocument != null) {
      map['body_document'] = Variable<String>(bodyDocument);
    }
    if (!nullToAbsent || noteDocument != null) {
      map['note_document'] = Variable<String>(noteDocument);
    }
    if (!nullToAbsent || practiceSnapshot != null) {
      map['practice_snapshot'] = Variable<String>(practiceSnapshot);
    }
    if (!nullToAbsent || observation != null) {
      map['observation'] = Variable<String>(observation);
    }
    map['note'] = Variable<String>(note);
    map['completed'] = Variable<bool>(completed);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || practiceSelectedCardId != null) {
      map['practice_selected_card_id'] = Variable<int>(practiceSelectedCardId);
    }
    return map;
  }

  DailyReflectionsCompanion toCompanion(bool nullToAbsent) {
    return DailyReflectionsCompanion(
      id: Value(id),
      periodId: Value(periodId),
      localDate: Value(localDate),
      mood: mood == null && nullToAbsent ? const Value.absent() : Value(mood),
      prompt: Value(prompt),
      body: Value(body),
      bodyDocument: bodyDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyDocument),
      noteDocument: noteDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(noteDocument),
      practiceSnapshot: practiceSnapshot == null && nullToAbsent
          ? const Value.absent()
          : Value(practiceSnapshot),
      observation: observation == null && nullToAbsent
          ? const Value.absent()
          : Value(observation),
      note: Value(note),
      completed: Value(completed),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      practiceSelectedCardId: practiceSelectedCardId == null && nullToAbsent
          ? const Value.absent()
          : Value(practiceSelectedCardId),
    );
  }

  factory DailyReflection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyReflection(
      id: serializer.fromJson<int>(json['id']),
      periodId: serializer.fromJson<int>(json['periodId']),
      localDate: serializer.fromJson<String>(json['localDate']),
      mood: serializer.fromJson<int?>(json['mood']),
      prompt: serializer.fromJson<String>(json['prompt']),
      body: serializer.fromJson<String>(json['body']),
      bodyDocument: serializer.fromJson<String?>(json['bodyDocument']),
      noteDocument: serializer.fromJson<String?>(json['noteDocument']),
      practiceSnapshot: serializer.fromJson<String?>(json['practiceSnapshot']),
      observation: serializer.fromJson<String?>(json['observation']),
      note: serializer.fromJson<String>(json['note']),
      completed: serializer.fromJson<bool>(json['completed']),
      title: serializer.fromJson<String?>(json['title']),
      practiceSelectedCardId: serializer.fromJson<int?>(
        json['practiceSelectedCardId'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'periodId': serializer.toJson<int>(periodId),
      'localDate': serializer.toJson<String>(localDate),
      'mood': serializer.toJson<int?>(mood),
      'prompt': serializer.toJson<String>(prompt),
      'body': serializer.toJson<String>(body),
      'bodyDocument': serializer.toJson<String?>(bodyDocument),
      'noteDocument': serializer.toJson<String?>(noteDocument),
      'practiceSnapshot': serializer.toJson<String?>(practiceSnapshot),
      'observation': serializer.toJson<String?>(observation),
      'note': serializer.toJson<String>(note),
      'completed': serializer.toJson<bool>(completed),
      'title': serializer.toJson<String?>(title),
      'practiceSelectedCardId': serializer.toJson<int?>(practiceSelectedCardId),
    };
  }

  DailyReflection copyWith({
    int? id,
    int? periodId,
    String? localDate,
    Value<int?> mood = const Value.absent(),
    String? prompt,
    String? body,
    Value<String?> bodyDocument = const Value.absent(),
    Value<String?> noteDocument = const Value.absent(),
    Value<String?> practiceSnapshot = const Value.absent(),
    Value<String?> observation = const Value.absent(),
    String? note,
    bool? completed,
    Value<String?> title = const Value.absent(),
    Value<int?> practiceSelectedCardId = const Value.absent(),
  }) => DailyReflection(
    id: id ?? this.id,
    periodId: periodId ?? this.periodId,
    localDate: localDate ?? this.localDate,
    mood: mood.present ? mood.value : this.mood,
    prompt: prompt ?? this.prompt,
    body: body ?? this.body,
    bodyDocument: bodyDocument.present ? bodyDocument.value : this.bodyDocument,
    noteDocument: noteDocument.present ? noteDocument.value : this.noteDocument,
    practiceSnapshot: practiceSnapshot.present
        ? practiceSnapshot.value
        : this.practiceSnapshot,
    observation: observation.present ? observation.value : this.observation,
    note: note ?? this.note,
    completed: completed ?? this.completed,
    title: title.present ? title.value : this.title,
    practiceSelectedCardId: practiceSelectedCardId.present
        ? practiceSelectedCardId.value
        : this.practiceSelectedCardId,
  );
  DailyReflection copyWithCompanion(DailyReflectionsCompanion data) {
    return DailyReflection(
      id: data.id.present ? data.id.value : this.id,
      periodId: data.periodId.present ? data.periodId.value : this.periodId,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      mood: data.mood.present ? data.mood.value : this.mood,
      prompt: data.prompt.present ? data.prompt.value : this.prompt,
      body: data.body.present ? data.body.value : this.body,
      bodyDocument: data.bodyDocument.present
          ? data.bodyDocument.value
          : this.bodyDocument,
      noteDocument: data.noteDocument.present
          ? data.noteDocument.value
          : this.noteDocument,
      practiceSnapshot: data.practiceSnapshot.present
          ? data.practiceSnapshot.value
          : this.practiceSnapshot,
      observation: data.observation.present
          ? data.observation.value
          : this.observation,
      note: data.note.present ? data.note.value : this.note,
      completed: data.completed.present ? data.completed.value : this.completed,
      title: data.title.present ? data.title.value : this.title,
      practiceSelectedCardId: data.practiceSelectedCardId.present
          ? data.practiceSelectedCardId.value
          : this.practiceSelectedCardId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyReflection(')
          ..write('id: $id, ')
          ..write('periodId: $periodId, ')
          ..write('localDate: $localDate, ')
          ..write('mood: $mood, ')
          ..write('prompt: $prompt, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument, ')
          ..write('noteDocument: $noteDocument, ')
          ..write('practiceSnapshot: $practiceSnapshot, ')
          ..write('observation: $observation, ')
          ..write('note: $note, ')
          ..write('completed: $completed, ')
          ..write('title: $title, ')
          ..write('practiceSelectedCardId: $practiceSelectedCardId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    periodId,
    localDate,
    mood,
    prompt,
    body,
    bodyDocument,
    noteDocument,
    practiceSnapshot,
    observation,
    note,
    completed,
    title,
    practiceSelectedCardId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyReflection &&
          other.id == this.id &&
          other.periodId == this.periodId &&
          other.localDate == this.localDate &&
          other.mood == this.mood &&
          other.prompt == this.prompt &&
          other.body == this.body &&
          other.bodyDocument == this.bodyDocument &&
          other.noteDocument == this.noteDocument &&
          other.practiceSnapshot == this.practiceSnapshot &&
          other.observation == this.observation &&
          other.note == this.note &&
          other.completed == this.completed &&
          other.title == this.title &&
          other.practiceSelectedCardId == this.practiceSelectedCardId);
}

class DailyReflectionsCompanion extends UpdateCompanion<DailyReflection> {
  final Value<int> id;
  final Value<int> periodId;
  final Value<String> localDate;
  final Value<int?> mood;
  final Value<String> prompt;
  final Value<String> body;
  final Value<String?> bodyDocument;
  final Value<String?> noteDocument;
  final Value<String?> practiceSnapshot;
  final Value<String?> observation;
  final Value<String> note;
  final Value<bool> completed;
  final Value<String?> title;
  final Value<int?> practiceSelectedCardId;
  const DailyReflectionsCompanion({
    this.id = const Value.absent(),
    this.periodId = const Value.absent(),
    this.localDate = const Value.absent(),
    this.mood = const Value.absent(),
    this.prompt = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyDocument = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.practiceSnapshot = const Value.absent(),
    this.observation = const Value.absent(),
    this.note = const Value.absent(),
    this.completed = const Value.absent(),
    this.title = const Value.absent(),
    this.practiceSelectedCardId = const Value.absent(),
  });
  DailyReflectionsCompanion.insert({
    this.id = const Value.absent(),
    required int periodId,
    required String localDate,
    this.mood = const Value.absent(),
    this.prompt = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyDocument = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.practiceSnapshot = const Value.absent(),
    this.observation = const Value.absent(),
    this.note = const Value.absent(),
    this.completed = const Value.absent(),
    this.title = const Value.absent(),
    this.practiceSelectedCardId = const Value.absent(),
  }) : periodId = Value(periodId),
       localDate = Value(localDate);
  static Insertable<DailyReflection> custom({
    Expression<int>? id,
    Expression<int>? periodId,
    Expression<String>? localDate,
    Expression<int>? mood,
    Expression<String>? prompt,
    Expression<String>? body,
    Expression<String>? bodyDocument,
    Expression<String>? noteDocument,
    Expression<String>? practiceSnapshot,
    Expression<String>? observation,
    Expression<String>? note,
    Expression<bool>? completed,
    Expression<String>? title,
    Expression<int>? practiceSelectedCardId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (periodId != null) 'period_id': periodId,
      if (localDate != null) 'local_date': localDate,
      if (mood != null) 'mood': mood,
      if (prompt != null) 'prompt': prompt,
      if (body != null) 'body': body,
      if (bodyDocument != null) 'body_document': bodyDocument,
      if (noteDocument != null) 'note_document': noteDocument,
      if (practiceSnapshot != null) 'practice_snapshot': practiceSnapshot,
      if (observation != null) 'observation': observation,
      if (note != null) 'note': note,
      if (completed != null) 'completed': completed,
      if (title != null) 'title': title,
      if (practiceSelectedCardId != null)
        'practice_selected_card_id': practiceSelectedCardId,
    });
  }

  DailyReflectionsCompanion copyWith({
    Value<int>? id,
    Value<int>? periodId,
    Value<String>? localDate,
    Value<int?>? mood,
    Value<String>? prompt,
    Value<String>? body,
    Value<String?>? bodyDocument,
    Value<String?>? noteDocument,
    Value<String?>? practiceSnapshot,
    Value<String?>? observation,
    Value<String>? note,
    Value<bool>? completed,
    Value<String?>? title,
    Value<int?>? practiceSelectedCardId,
  }) {
    return DailyReflectionsCompanion(
      id: id ?? this.id,
      periodId: periodId ?? this.periodId,
      localDate: localDate ?? this.localDate,
      mood: mood ?? this.mood,
      prompt: prompt ?? this.prompt,
      body: body ?? this.body,
      bodyDocument: bodyDocument ?? this.bodyDocument,
      noteDocument: noteDocument ?? this.noteDocument,
      practiceSnapshot: practiceSnapshot ?? this.practiceSnapshot,
      observation: observation ?? this.observation,
      note: note ?? this.note,
      completed: completed ?? this.completed,
      title: title ?? this.title,
      practiceSelectedCardId:
          practiceSelectedCardId ?? this.practiceSelectedCardId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (periodId.present) {
      map['period_id'] = Variable<int>(periodId.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (mood.present) {
      map['mood'] = Variable<int>(mood.value);
    }
    if (prompt.present) {
      map['prompt'] = Variable<String>(prompt.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (bodyDocument.present) {
      map['body_document'] = Variable<String>(bodyDocument.value);
    }
    if (noteDocument.present) {
      map['note_document'] = Variable<String>(noteDocument.value);
    }
    if (practiceSnapshot.present) {
      map['practice_snapshot'] = Variable<String>(practiceSnapshot.value);
    }
    if (observation.present) {
      map['observation'] = Variable<String>(observation.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (practiceSelectedCardId.present) {
      map['practice_selected_card_id'] = Variable<int>(
        practiceSelectedCardId.value,
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyReflectionsCompanion(')
          ..write('id: $id, ')
          ..write('periodId: $periodId, ')
          ..write('localDate: $localDate, ')
          ..write('mood: $mood, ')
          ..write('prompt: $prompt, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument, ')
          ..write('noteDocument: $noteDocument, ')
          ..write('practiceSnapshot: $practiceSnapshot, ')
          ..write('observation: $observation, ')
          ..write('note: $note, ')
          ..write('completed: $completed, ')
          ..write('title: $title, ')
          ..write('practiceSelectedCardId: $practiceSelectedCardId')
          ..write(')'))
        .toString();
  }
}

class $ReflectionPracticeAnswersTable extends ReflectionPracticeAnswers
    with
        TableInfo<
          $ReflectionPracticeAnswersTable,
          ReflectionPracticeAnswerData
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReflectionPracticeAnswersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reflectionIdMeta = const VerificationMeta(
    'reflectionId',
  );
  @override
  late final GeneratedColumn<int> reflectionId = GeneratedColumn<int>(
    'reflection_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES daily_reflections (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<int> cardId = GeneratedColumn<int>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _cardTextMeta = const VerificationMeta(
    'cardText',
  );
  @override
  late final GeneratedColumn<String> cardText = GeneratedColumn<String>(
    'card_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _observationMeta = const VerificationMeta(
    'observation',
  );
  @override
  late final GeneratedColumn<String> observation = GeneratedColumn<String>(
    'observation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteDocumentMeta = const VerificationMeta(
    'noteDocument',
  );
  @override
  late final GeneratedColumn<String> noteDocument = GeneratedColumn<String>(
    'note_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    reflectionId,
    cardId,
    title,
    cardText,
    observation,
    note,
    noteDocument,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reflection_practice_answers';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReflectionPracticeAnswerData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reflection_id')) {
      context.handle(
        _reflectionIdMeta,
        reflectionId.isAcceptableOrUnknown(
          data['reflection_id']!,
          _reflectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reflectionIdMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('card_text')) {
      context.handle(
        _cardTextMeta,
        cardText.isAcceptableOrUnknown(data['card_text']!, _cardTextMeta),
      );
    } else if (isInserting) {
      context.missing(_cardTextMeta);
    }
    if (data.containsKey('observation')) {
      context.handle(
        _observationMeta,
        observation.isAcceptableOrUnknown(
          data['observation']!,
          _observationMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('note_document')) {
      context.handle(
        _noteDocumentMeta,
        noteDocument.isAcceptableOrUnknown(
          data['note_document']!,
          _noteDocumentMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {reflectionId, cardId};
  @override
  ReflectionPracticeAnswerData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReflectionPracticeAnswerData(
      reflectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reflection_id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}card_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      cardText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_text'],
      )!,
      observation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}observation'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      noteDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_document'],
      ),
    );
  }

  @override
  $ReflectionPracticeAnswersTable createAlias(String alias) {
    return $ReflectionPracticeAnswersTable(attachedDatabase, alias);
  }
}

class ReflectionPracticeAnswerData extends DataClass
    implements Insertable<ReflectionPracticeAnswerData> {
  final int reflectionId;
  final int cardId;
  final String? title;
  final String cardText;
  final String? observation;
  final String note;
  final String? noteDocument;
  const ReflectionPracticeAnswerData({
    required this.reflectionId,
    required this.cardId,
    this.title,
    required this.cardText,
    this.observation,
    required this.note,
    this.noteDocument,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reflection_id'] = Variable<int>(reflectionId);
    map['card_id'] = Variable<int>(cardId);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['card_text'] = Variable<String>(cardText);
    if (!nullToAbsent || observation != null) {
      map['observation'] = Variable<String>(observation);
    }
    map['note'] = Variable<String>(note);
    if (!nullToAbsent || noteDocument != null) {
      map['note_document'] = Variable<String>(noteDocument);
    }
    return map;
  }

  ReflectionPracticeAnswersCompanion toCompanion(bool nullToAbsent) {
    return ReflectionPracticeAnswersCompanion(
      reflectionId: Value(reflectionId),
      cardId: Value(cardId),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      cardText: Value(cardText),
      observation: observation == null && nullToAbsent
          ? const Value.absent()
          : Value(observation),
      note: Value(note),
      noteDocument: noteDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(noteDocument),
    );
  }

  factory ReflectionPracticeAnswerData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReflectionPracticeAnswerData(
      reflectionId: serializer.fromJson<int>(json['reflectionId']),
      cardId: serializer.fromJson<int>(json['cardId']),
      title: serializer.fromJson<String?>(json['title']),
      cardText: serializer.fromJson<String>(json['cardText']),
      observation: serializer.fromJson<String?>(json['observation']),
      note: serializer.fromJson<String>(json['note']),
      noteDocument: serializer.fromJson<String?>(json['noteDocument']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reflectionId': serializer.toJson<int>(reflectionId),
      'cardId': serializer.toJson<int>(cardId),
      'title': serializer.toJson<String?>(title),
      'cardText': serializer.toJson<String>(cardText),
      'observation': serializer.toJson<String?>(observation),
      'note': serializer.toJson<String>(note),
      'noteDocument': serializer.toJson<String?>(noteDocument),
    };
  }

  ReflectionPracticeAnswerData copyWith({
    int? reflectionId,
    int? cardId,
    Value<String?> title = const Value.absent(),
    String? cardText,
    Value<String?> observation = const Value.absent(),
    String? note,
    Value<String?> noteDocument = const Value.absent(),
  }) => ReflectionPracticeAnswerData(
    reflectionId: reflectionId ?? this.reflectionId,
    cardId: cardId ?? this.cardId,
    title: title.present ? title.value : this.title,
    cardText: cardText ?? this.cardText,
    observation: observation.present ? observation.value : this.observation,
    note: note ?? this.note,
    noteDocument: noteDocument.present ? noteDocument.value : this.noteDocument,
  );
  ReflectionPracticeAnswerData copyWithCompanion(
    ReflectionPracticeAnswersCompanion data,
  ) {
    return ReflectionPracticeAnswerData(
      reflectionId: data.reflectionId.present
          ? data.reflectionId.value
          : this.reflectionId,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      title: data.title.present ? data.title.value : this.title,
      cardText: data.cardText.present ? data.cardText.value : this.cardText,
      observation: data.observation.present
          ? data.observation.value
          : this.observation,
      note: data.note.present ? data.note.value : this.note,
      noteDocument: data.noteDocument.present
          ? data.noteDocument.value
          : this.noteDocument,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReflectionPracticeAnswerData(')
          ..write('reflectionId: $reflectionId, ')
          ..write('cardId: $cardId, ')
          ..write('title: $title, ')
          ..write('cardText: $cardText, ')
          ..write('observation: $observation, ')
          ..write('note: $note, ')
          ..write('noteDocument: $noteDocument')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    reflectionId,
    cardId,
    title,
    cardText,
    observation,
    note,
    noteDocument,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReflectionPracticeAnswerData &&
          other.reflectionId == this.reflectionId &&
          other.cardId == this.cardId &&
          other.title == this.title &&
          other.cardText == this.cardText &&
          other.observation == this.observation &&
          other.note == this.note &&
          other.noteDocument == this.noteDocument);
}

class ReflectionPracticeAnswersCompanion
    extends UpdateCompanion<ReflectionPracticeAnswerData> {
  final Value<int> reflectionId;
  final Value<int> cardId;
  final Value<String?> title;
  final Value<String> cardText;
  final Value<String?> observation;
  final Value<String> note;
  final Value<String?> noteDocument;
  final Value<int> rowid;
  const ReflectionPracticeAnswersCompanion({
    this.reflectionId = const Value.absent(),
    this.cardId = const Value.absent(),
    this.title = const Value.absent(),
    this.cardText = const Value.absent(),
    this.observation = const Value.absent(),
    this.note = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReflectionPracticeAnswersCompanion.insert({
    required int reflectionId,
    required int cardId,
    this.title = const Value.absent(),
    required String cardText,
    this.observation = const Value.absent(),
    this.note = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : reflectionId = Value(reflectionId),
       cardId = Value(cardId),
       cardText = Value(cardText);
  static Insertable<ReflectionPracticeAnswerData> custom({
    Expression<int>? reflectionId,
    Expression<int>? cardId,
    Expression<String>? title,
    Expression<String>? cardText,
    Expression<String>? observation,
    Expression<String>? note,
    Expression<String>? noteDocument,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (reflectionId != null) 'reflection_id': reflectionId,
      if (cardId != null) 'card_id': cardId,
      if (title != null) 'title': title,
      if (cardText != null) 'card_text': cardText,
      if (observation != null) 'observation': observation,
      if (note != null) 'note': note,
      if (noteDocument != null) 'note_document': noteDocument,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReflectionPracticeAnswersCompanion copyWith({
    Value<int>? reflectionId,
    Value<int>? cardId,
    Value<String?>? title,
    Value<String>? cardText,
    Value<String?>? observation,
    Value<String>? note,
    Value<String?>? noteDocument,
    Value<int>? rowid,
  }) {
    return ReflectionPracticeAnswersCompanion(
      reflectionId: reflectionId ?? this.reflectionId,
      cardId: cardId ?? this.cardId,
      title: title ?? this.title,
      cardText: cardText ?? this.cardText,
      observation: observation ?? this.observation,
      note: note ?? this.note,
      noteDocument: noteDocument ?? this.noteDocument,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reflectionId.present) {
      map['reflection_id'] = Variable<int>(reflectionId.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<int>(cardId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (cardText.present) {
      map['card_text'] = Variable<String>(cardText.value);
    }
    if (observation.present) {
      map['observation'] = Variable<String>(observation.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (noteDocument.present) {
      map['note_document'] = Variable<String>(noteDocument.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReflectionPracticeAnswersCompanion(')
          ..write('reflectionId: $reflectionId, ')
          ..write('cardId: $cardId, ')
          ..write('title: $title, ')
          ..write('cardText: $cardText, ')
          ..write('observation: $observation, ')
          ..write('note: $note, ')
          ..write('noteDocument: $noteDocument, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PracticeEntriesTable extends PracticeEntries
    with TableInfo<$PracticeEntriesTable, PracticeEntryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PracticeEntriesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _periodIdMeta = const VerificationMeta(
    'periodId',
  );
  @override
  late final GeneratedColumn<int> periodId = GeneratedColumn<int>(
    'period_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
  );
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<int> cardId = GeneratedColumn<int>(
    'card_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardTitleMeta = const VerificationMeta(
    'cardTitle',
  );
  @override
  late final GeneratedColumn<String> cardTitle = GeneratedColumn<String>(
    'card_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardTextMeta = const VerificationMeta(
    'cardText',
  );
  @override
  late final GeneratedColumn<String> cardText = GeneratedColumn<String>(
    'card_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _answerMeta = const VerificationMeta('answer');
  @override
  late final GeneratedColumn<String> answer = GeneratedColumn<String>(
    'answer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteDocumentMeta = const VerificationMeta(
    'noteDocument',
  );
  @override
  late final GeneratedColumn<String> noteDocument = GeneratedColumn<String>(
    'note_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    periodId,
    localDate,
    cardId,
    cardTitle,
    cardText,
    answer,
    note,
    noteDocument,
    title,
    completed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'practice_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<PracticeEntryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('period_id')) {
      context.handle(
        _periodIdMeta,
        periodId.isAcceptableOrUnknown(data['period_id']!, _periodIdMeta),
      );
    } else if (isInserting) {
      context.missing(_periodIdMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    }
    if (data.containsKey('card_title')) {
      context.handle(
        _cardTitleMeta,
        cardTitle.isAcceptableOrUnknown(data['card_title']!, _cardTitleMeta),
      );
    }
    if (data.containsKey('card_text')) {
      context.handle(
        _cardTextMeta,
        cardText.isAcceptableOrUnknown(data['card_text']!, _cardTextMeta),
      );
    } else if (isInserting) {
      context.missing(_cardTextMeta);
    }
    if (data.containsKey('answer')) {
      context.handle(
        _answerMeta,
        answer.isAcceptableOrUnknown(data['answer']!, _answerMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('note_document')) {
      context.handle(
        _noteDocumentMeta,
        noteDocument.isAcceptableOrUnknown(
          data['note_document']!,
          _noteDocumentMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PracticeEntryData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PracticeEntryData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      periodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}period_id'],
      )!,
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}card_id'],
      ),
      cardTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_title'],
      ),
      cardText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_text'],
      )!,
      answer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}answer'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      noteDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_document'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
    );
  }

  @override
  $PracticeEntriesTable createAlias(String alias) {
    return $PracticeEntriesTable(attachedDatabase, alias);
  }
}

class PracticeEntryData extends DataClass
    implements Insertable<PracticeEntryData> {
  final int id;
  final int periodId;
  final String localDate;
  final int? cardId;
  final String? cardTitle;
  final String cardText;
  final String? answer;
  final String note;
  final String? noteDocument;
  final String? title;
  final bool completed;
  const PracticeEntryData({
    required this.id,
    required this.periodId,
    required this.localDate,
    this.cardId,
    this.cardTitle,
    required this.cardText,
    this.answer,
    required this.note,
    this.noteDocument,
    this.title,
    required this.completed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['period_id'] = Variable<int>(periodId);
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || cardId != null) {
      map['card_id'] = Variable<int>(cardId);
    }
    if (!nullToAbsent || cardTitle != null) {
      map['card_title'] = Variable<String>(cardTitle);
    }
    map['card_text'] = Variable<String>(cardText);
    if (!nullToAbsent || answer != null) {
      map['answer'] = Variable<String>(answer);
    }
    map['note'] = Variable<String>(note);
    if (!nullToAbsent || noteDocument != null) {
      map['note_document'] = Variable<String>(noteDocument);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['completed'] = Variable<bool>(completed);
    return map;
  }

  PracticeEntriesCompanion toCompanion(bool nullToAbsent) {
    return PracticeEntriesCompanion(
      id: Value(id),
      periodId: Value(periodId),
      localDate: Value(localDate),
      cardId: cardId == null && nullToAbsent
          ? const Value.absent()
          : Value(cardId),
      cardTitle: cardTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(cardTitle),
      cardText: Value(cardText),
      answer: answer == null && nullToAbsent
          ? const Value.absent()
          : Value(answer),
      note: Value(note),
      noteDocument: noteDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(noteDocument),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      completed: Value(completed),
    );
  }

  factory PracticeEntryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PracticeEntryData(
      id: serializer.fromJson<int>(json['id']),
      periodId: serializer.fromJson<int>(json['periodId']),
      localDate: serializer.fromJson<String>(json['localDate']),
      cardId: serializer.fromJson<int?>(json['cardId']),
      cardTitle: serializer.fromJson<String?>(json['cardTitle']),
      cardText: serializer.fromJson<String>(json['cardText']),
      answer: serializer.fromJson<String?>(json['answer']),
      note: serializer.fromJson<String>(json['note']),
      noteDocument: serializer.fromJson<String?>(json['noteDocument']),
      title: serializer.fromJson<String?>(json['title']),
      completed: serializer.fromJson<bool>(json['completed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'periodId': serializer.toJson<int>(periodId),
      'localDate': serializer.toJson<String>(localDate),
      'cardId': serializer.toJson<int?>(cardId),
      'cardTitle': serializer.toJson<String?>(cardTitle),
      'cardText': serializer.toJson<String>(cardText),
      'answer': serializer.toJson<String?>(answer),
      'note': serializer.toJson<String>(note),
      'noteDocument': serializer.toJson<String?>(noteDocument),
      'title': serializer.toJson<String?>(title),
      'completed': serializer.toJson<bool>(completed),
    };
  }

  PracticeEntryData copyWith({
    int? id,
    int? periodId,
    String? localDate,
    Value<int?> cardId = const Value.absent(),
    Value<String?> cardTitle = const Value.absent(),
    String? cardText,
    Value<String?> answer = const Value.absent(),
    String? note,
    Value<String?> noteDocument = const Value.absent(),
    Value<String?> title = const Value.absent(),
    bool? completed,
  }) => PracticeEntryData(
    id: id ?? this.id,
    periodId: periodId ?? this.periodId,
    localDate: localDate ?? this.localDate,
    cardId: cardId.present ? cardId.value : this.cardId,
    cardTitle: cardTitle.present ? cardTitle.value : this.cardTitle,
    cardText: cardText ?? this.cardText,
    answer: answer.present ? answer.value : this.answer,
    note: note ?? this.note,
    noteDocument: noteDocument.present ? noteDocument.value : this.noteDocument,
    title: title.present ? title.value : this.title,
    completed: completed ?? this.completed,
  );
  PracticeEntryData copyWithCompanion(PracticeEntriesCompanion data) {
    return PracticeEntryData(
      id: data.id.present ? data.id.value : this.id,
      periodId: data.periodId.present ? data.periodId.value : this.periodId,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      cardTitle: data.cardTitle.present ? data.cardTitle.value : this.cardTitle,
      cardText: data.cardText.present ? data.cardText.value : this.cardText,
      answer: data.answer.present ? data.answer.value : this.answer,
      note: data.note.present ? data.note.value : this.note,
      noteDocument: data.noteDocument.present
          ? data.noteDocument.value
          : this.noteDocument,
      title: data.title.present ? data.title.value : this.title,
      completed: data.completed.present ? data.completed.value : this.completed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PracticeEntryData(')
          ..write('id: $id, ')
          ..write('periodId: $periodId, ')
          ..write('localDate: $localDate, ')
          ..write('cardId: $cardId, ')
          ..write('cardTitle: $cardTitle, ')
          ..write('cardText: $cardText, ')
          ..write('answer: $answer, ')
          ..write('note: $note, ')
          ..write('noteDocument: $noteDocument, ')
          ..write('title: $title, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    periodId,
    localDate,
    cardId,
    cardTitle,
    cardText,
    answer,
    note,
    noteDocument,
    title,
    completed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PracticeEntryData &&
          other.id == this.id &&
          other.periodId == this.periodId &&
          other.localDate == this.localDate &&
          other.cardId == this.cardId &&
          other.cardTitle == this.cardTitle &&
          other.cardText == this.cardText &&
          other.answer == this.answer &&
          other.note == this.note &&
          other.noteDocument == this.noteDocument &&
          other.title == this.title &&
          other.completed == this.completed);
}

class PracticeEntriesCompanion extends UpdateCompanion<PracticeEntryData> {
  final Value<int> id;
  final Value<int> periodId;
  final Value<String> localDate;
  final Value<int?> cardId;
  final Value<String?> cardTitle;
  final Value<String> cardText;
  final Value<String?> answer;
  final Value<String> note;
  final Value<String?> noteDocument;
  final Value<String?> title;
  final Value<bool> completed;
  const PracticeEntriesCompanion({
    this.id = const Value.absent(),
    this.periodId = const Value.absent(),
    this.localDate = const Value.absent(),
    this.cardId = const Value.absent(),
    this.cardTitle = const Value.absent(),
    this.cardText = const Value.absent(),
    this.answer = const Value.absent(),
    this.note = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.title = const Value.absent(),
    this.completed = const Value.absent(),
  });
  PracticeEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int periodId,
    required String localDate,
    this.cardId = const Value.absent(),
    this.cardTitle = const Value.absent(),
    required String cardText,
    this.answer = const Value.absent(),
    this.note = const Value.absent(),
    this.noteDocument = const Value.absent(),
    this.title = const Value.absent(),
    this.completed = const Value.absent(),
  }) : periodId = Value(periodId),
       localDate = Value(localDate),
       cardText = Value(cardText);
  static Insertable<PracticeEntryData> custom({
    Expression<int>? id,
    Expression<int>? periodId,
    Expression<String>? localDate,
    Expression<int>? cardId,
    Expression<String>? cardTitle,
    Expression<String>? cardText,
    Expression<String>? answer,
    Expression<String>? note,
    Expression<String>? noteDocument,
    Expression<String>? title,
    Expression<bool>? completed,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (periodId != null) 'period_id': periodId,
      if (localDate != null) 'local_date': localDate,
      if (cardId != null) 'card_id': cardId,
      if (cardTitle != null) 'card_title': cardTitle,
      if (cardText != null) 'card_text': cardText,
      if (answer != null) 'answer': answer,
      if (note != null) 'note': note,
      if (noteDocument != null) 'note_document': noteDocument,
      if (title != null) 'title': title,
      if (completed != null) 'completed': completed,
    });
  }

  PracticeEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? periodId,
    Value<String>? localDate,
    Value<int?>? cardId,
    Value<String?>? cardTitle,
    Value<String>? cardText,
    Value<String?>? answer,
    Value<String>? note,
    Value<String?>? noteDocument,
    Value<String?>? title,
    Value<bool>? completed,
  }) {
    return PracticeEntriesCompanion(
      id: id ?? this.id,
      periodId: periodId ?? this.periodId,
      localDate: localDate ?? this.localDate,
      cardId: cardId ?? this.cardId,
      cardTitle: cardTitle ?? this.cardTitle,
      cardText: cardText ?? this.cardText,
      answer: answer ?? this.answer,
      note: note ?? this.note,
      noteDocument: noteDocument ?? this.noteDocument,
      title: title ?? this.title,
      completed: completed ?? this.completed,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (periodId.present) {
      map['period_id'] = Variable<int>(periodId.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<int>(cardId.value);
    }
    if (cardTitle.present) {
      map['card_title'] = Variable<String>(cardTitle.value);
    }
    if (cardText.present) {
      map['card_text'] = Variable<String>(cardText.value);
    }
    if (answer.present) {
      map['answer'] = Variable<String>(answer.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (noteDocument.present) {
      map['note_document'] = Variable<String>(noteDocument.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PracticeEntriesCompanion(')
          ..write('id: $id, ')
          ..write('periodId: $periodId, ')
          ..write('localDate: $localDate, ')
          ..write('cardId: $cardId, ')
          ..write('cardTitle: $cardTitle, ')
          ..write('cardText: $cardText, ')
          ..write('answer: $answer, ')
          ..write('note: $note, ')
          ..write('noteDocument: $noteDocument, ')
          ..write('title: $title, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }
}

class $MeetingsTable extends Meetings with TableInfo<$MeetingsTable, Meeting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MeetingsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startLocalDateMeta = const VerificationMeta(
    'startLocalDate',
  );
  @override
  late final GeneratedColumn<String> startLocalDate = GeneratedColumn<String>(
    'start_local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMinuteMeta = const VerificationMeta(
    'startMinute',
  );
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
    'start_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMinuteMeta = const VerificationMeta(
    'endMinute',
  );
  @override
  late final GeneratedColumn<int> endMinute = GeneratedColumn<int>(
    'end_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekdaysMeta = const VerificationMeta(
    'weekdays',
  );
  @override
  late final GeneratedColumn<String> weekdays = GeneratedColumn<String>(
    'weekdays',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _onlineMeta = const VerificationMeta('online');
  @override
  late final GeneratedColumn<bool> online = GeneratedColumn<bool>(
    'online',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("online" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _locationMeta = const VerificationMeta(
    'location',
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _closedMeta = const VerificationMeta('closed');
  @override
  late final GeneratedColumn<bool> closed = GeneratedColumn<bool>(
    'closed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("closed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    startLocalDate,
    startMinute,
    endMinute,
    weekdays,
    online,
    location,
    address,
    link,
    closed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meetings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Meeting> instance, {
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
    if (data.containsKey('start_local_date')) {
      context.handle(
        _startLocalDateMeta,
        startLocalDate.isAcceptableOrUnknown(
          data['start_local_date']!,
          _startLocalDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startLocalDateMeta);
    }
    if (data.containsKey('start_minute')) {
      context.handle(
        _startMinuteMeta,
        startMinute.isAcceptableOrUnknown(
          data['start_minute']!,
          _startMinuteMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startMinuteMeta);
    }
    if (data.containsKey('end_minute')) {
      context.handle(
        _endMinuteMeta,
        endMinute.isAcceptableOrUnknown(data['end_minute']!, _endMinuteMeta),
      );
    } else if (isInserting) {
      context.missing(_endMinuteMeta);
    }
    if (data.containsKey('weekdays')) {
      context.handle(
        _weekdaysMeta,
        weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta),
      );
    }
    if (data.containsKey('online')) {
      context.handle(
        _onlineMeta,
        online.isAcceptableOrUnknown(data['online']!, _onlineMeta),
      );
    }
    if (data.containsKey('location')) {
      context.handle(
        _locationMeta,
        location.isAcceptableOrUnknown(data['location']!, _locationMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    }
    if (data.containsKey('closed')) {
      context.handle(
        _closedMeta,
        closed.isAcceptableOrUnknown(data['closed']!, _closedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Meeting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Meeting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      startLocalDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_local_date'],
      )!,
      startMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minute'],
      )!,
      endMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_minute'],
      )!,
      weekdays: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weekdays'],
      )!,
      online: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}online'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      )!,
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
      closed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}closed'],
      )!,
    );
  }

  @override
  $MeetingsTable createAlias(String alias) {
    return $MeetingsTable(attachedDatabase, alias);
  }
}

class Meeting extends DataClass implements Insertable<Meeting> {
  final int id;
  final String name;
  final String startLocalDate;
  final int startMinute;
  final int endMinute;
  final String weekdays;
  final bool online;
  final String location;
  final String address;
  final String link;
  final bool closed;
  const Meeting({
    required this.id,
    required this.name,
    required this.startLocalDate,
    required this.startMinute,
    required this.endMinute,
    required this.weekdays,
    required this.online,
    required this.location,
    required this.address,
    required this.link,
    required this.closed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['start_local_date'] = Variable<String>(startLocalDate);
    map['start_minute'] = Variable<int>(startMinute);
    map['end_minute'] = Variable<int>(endMinute);
    map['weekdays'] = Variable<String>(weekdays);
    map['online'] = Variable<bool>(online);
    map['location'] = Variable<String>(location);
    map['address'] = Variable<String>(address);
    map['link'] = Variable<String>(link);
    map['closed'] = Variable<bool>(closed);
    return map;
  }

  MeetingsCompanion toCompanion(bool nullToAbsent) {
    return MeetingsCompanion(
      id: Value(id),
      name: Value(name),
      startLocalDate: Value(startLocalDate),
      startMinute: Value(startMinute),
      endMinute: Value(endMinute),
      weekdays: Value(weekdays),
      online: Value(online),
      location: Value(location),
      address: Value(address),
      link: Value(link),
      closed: Value(closed),
    );
  }

  factory Meeting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Meeting(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      startLocalDate: serializer.fromJson<String>(json['startLocalDate']),
      startMinute: serializer.fromJson<int>(json['startMinute']),
      endMinute: serializer.fromJson<int>(json['endMinute']),
      weekdays: serializer.fromJson<String>(json['weekdays']),
      online: serializer.fromJson<bool>(json['online']),
      location: serializer.fromJson<String>(json['location']),
      address: serializer.fromJson<String>(json['address']),
      link: serializer.fromJson<String>(json['link']),
      closed: serializer.fromJson<bool>(json['closed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'startLocalDate': serializer.toJson<String>(startLocalDate),
      'startMinute': serializer.toJson<int>(startMinute),
      'endMinute': serializer.toJson<int>(endMinute),
      'weekdays': serializer.toJson<String>(weekdays),
      'online': serializer.toJson<bool>(online),
      'location': serializer.toJson<String>(location),
      'address': serializer.toJson<String>(address),
      'link': serializer.toJson<String>(link),
      'closed': serializer.toJson<bool>(closed),
    };
  }

  Meeting copyWith({
    int? id,
    String? name,
    String? startLocalDate,
    int? startMinute,
    int? endMinute,
    String? weekdays,
    bool? online,
    String? location,
    String? address,
    String? link,
    bool? closed,
  }) => Meeting(
    id: id ?? this.id,
    name: name ?? this.name,
    startLocalDate: startLocalDate ?? this.startLocalDate,
    startMinute: startMinute ?? this.startMinute,
    endMinute: endMinute ?? this.endMinute,
    weekdays: weekdays ?? this.weekdays,
    online: online ?? this.online,
    location: location ?? this.location,
    address: address ?? this.address,
    link: link ?? this.link,
    closed: closed ?? this.closed,
  );
  Meeting copyWithCompanion(MeetingsCompanion data) {
    return Meeting(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      startLocalDate: data.startLocalDate.present
          ? data.startLocalDate.value
          : this.startLocalDate,
      startMinute: data.startMinute.present
          ? data.startMinute.value
          : this.startMinute,
      endMinute: data.endMinute.present ? data.endMinute.value : this.endMinute,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      online: data.online.present ? data.online.value : this.online,
      location: data.location.present ? data.location.value : this.location,
      address: data.address.present ? data.address.value : this.address,
      link: data.link.present ? data.link.value : this.link,
      closed: data.closed.present ? data.closed.value : this.closed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Meeting(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startLocalDate: $startLocalDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('weekdays: $weekdays, ')
          ..write('online: $online, ')
          ..write('location: $location, ')
          ..write('address: $address, ')
          ..write('link: $link, ')
          ..write('closed: $closed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    startLocalDate,
    startMinute,
    endMinute,
    weekdays,
    online,
    location,
    address,
    link,
    closed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Meeting &&
          other.id == this.id &&
          other.name == this.name &&
          other.startLocalDate == this.startLocalDate &&
          other.startMinute == this.startMinute &&
          other.endMinute == this.endMinute &&
          other.weekdays == this.weekdays &&
          other.online == this.online &&
          other.location == this.location &&
          other.address == this.address &&
          other.link == this.link &&
          other.closed == this.closed);
}

class MeetingsCompanion extends UpdateCompanion<Meeting> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> startLocalDate;
  final Value<int> startMinute;
  final Value<int> endMinute;
  final Value<String> weekdays;
  final Value<bool> online;
  final Value<String> location;
  final Value<String> address;
  final Value<String> link;
  final Value<bool> closed;
  const MeetingsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.startLocalDate = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.online = const Value.absent(),
    this.location = const Value.absent(),
    this.address = const Value.absent(),
    this.link = const Value.absent(),
    this.closed = const Value.absent(),
  });
  MeetingsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String startLocalDate,
    required int startMinute,
    required int endMinute,
    this.weekdays = const Value.absent(),
    this.online = const Value.absent(),
    this.location = const Value.absent(),
    this.address = const Value.absent(),
    this.link = const Value.absent(),
    this.closed = const Value.absent(),
  }) : name = Value(name),
       startLocalDate = Value(startLocalDate),
       startMinute = Value(startMinute),
       endMinute = Value(endMinute);
  static Insertable<Meeting> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? startLocalDate,
    Expression<int>? startMinute,
    Expression<int>? endMinute,
    Expression<String>? weekdays,
    Expression<bool>? online,
    Expression<String>? location,
    Expression<String>? address,
    Expression<String>? link,
    Expression<bool>? closed,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (startLocalDate != null) 'start_local_date': startLocalDate,
      if (startMinute != null) 'start_minute': startMinute,
      if (endMinute != null) 'end_minute': endMinute,
      if (weekdays != null) 'weekdays': weekdays,
      if (online != null) 'online': online,
      if (location != null) 'location': location,
      if (address != null) 'address': address,
      if (link != null) 'link': link,
      if (closed != null) 'closed': closed,
    });
  }

  MeetingsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? startLocalDate,
    Value<int>? startMinute,
    Value<int>? endMinute,
    Value<String>? weekdays,
    Value<bool>? online,
    Value<String>? location,
    Value<String>? address,
    Value<String>? link,
    Value<bool>? closed,
  }) {
    return MeetingsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      startLocalDate: startLocalDate ?? this.startLocalDate,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      weekdays: weekdays ?? this.weekdays,
      online: online ?? this.online,
      location: location ?? this.location,
      address: address ?? this.address,
      link: link ?? this.link,
      closed: closed ?? this.closed,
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
    if (startLocalDate.present) {
      map['start_local_date'] = Variable<String>(startLocalDate.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (endMinute.present) {
      map['end_minute'] = Variable<int>(endMinute.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<String>(weekdays.value);
    }
    if (online.present) {
      map['online'] = Variable<bool>(online.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (closed.present) {
      map['closed'] = Variable<bool>(closed.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MeetingsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startLocalDate: $startLocalDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute, ')
          ..write('weekdays: $weekdays, ')
          ..write('online: $online, ')
          ..write('location: $location, ')
          ..write('address: $address, ')
          ..write('link: $link, ')
          ..write('closed: $closed')
          ..write(')'))
        .toString();
  }
}

class $MeetingOccurrencesTable extends MeetingOccurrences
    with TableInfo<$MeetingOccurrencesTable, MeetingOccurrence> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MeetingOccurrencesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _meetingIdMeta = const VerificationMeta(
    'meetingId',
  );
  @override
  late final GeneratedColumn<int> meetingId = GeneratedColumn<int>(
    'meeting_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES meetings (id)',
    ),
  );
  static const VerificationMeta _localDateMeta = const VerificationMeta(
    'localDate',
  );
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
    'local_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMinuteMeta = const VerificationMeta(
    'startMinute',
  );
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
    'start_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMinuteMeta = const VerificationMeta(
    'endMinute',
  );
  @override
  late final GeneratedColumn<int> endMinute = GeneratedColumn<int>(
    'end_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    meetingId,
    localDate,
    startMinute,
    endMinute,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meeting_occurrences';
  @override
  VerificationContext validateIntegrity(
    Insertable<MeetingOccurrence> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('meeting_id')) {
      context.handle(
        _meetingIdMeta,
        meetingId.isAcceptableOrUnknown(data['meeting_id']!, _meetingIdMeta),
      );
    } else if (isInserting) {
      context.missing(_meetingIdMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(
        _localDateMeta,
        localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta),
      );
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('start_minute')) {
      context.handle(
        _startMinuteMeta,
        startMinute.isAcceptableOrUnknown(
          data['start_minute']!,
          _startMinuteMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startMinuteMeta);
    }
    if (data.containsKey('end_minute')) {
      context.handle(
        _endMinuteMeta,
        endMinute.isAcceptableOrUnknown(data['end_minute']!, _endMinuteMeta),
      );
    } else if (isInserting) {
      context.missing(_endMinuteMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MeetingOccurrence map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MeetingOccurrence(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      meetingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}meeting_id'],
      )!,
      localDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_date'],
      )!,
      startMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minute'],
      )!,
      endMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_minute'],
      )!,
    );
  }

  @override
  $MeetingOccurrencesTable createAlias(String alias) {
    return $MeetingOccurrencesTable(attachedDatabase, alias);
  }
}

class MeetingOccurrence extends DataClass
    implements Insertable<MeetingOccurrence> {
  final int id;
  final int meetingId;
  final String localDate;
  final int startMinute;
  final int endMinute;
  const MeetingOccurrence({
    required this.id,
    required this.meetingId,
    required this.localDate,
    required this.startMinute,
    required this.endMinute,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['meeting_id'] = Variable<int>(meetingId);
    map['local_date'] = Variable<String>(localDate);
    map['start_minute'] = Variable<int>(startMinute);
    map['end_minute'] = Variable<int>(endMinute);
    return map;
  }

  MeetingOccurrencesCompanion toCompanion(bool nullToAbsent) {
    return MeetingOccurrencesCompanion(
      id: Value(id),
      meetingId: Value(meetingId),
      localDate: Value(localDate),
      startMinute: Value(startMinute),
      endMinute: Value(endMinute),
    );
  }

  factory MeetingOccurrence.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MeetingOccurrence(
      id: serializer.fromJson<int>(json['id']),
      meetingId: serializer.fromJson<int>(json['meetingId']),
      localDate: serializer.fromJson<String>(json['localDate']),
      startMinute: serializer.fromJson<int>(json['startMinute']),
      endMinute: serializer.fromJson<int>(json['endMinute']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'meetingId': serializer.toJson<int>(meetingId),
      'localDate': serializer.toJson<String>(localDate),
      'startMinute': serializer.toJson<int>(startMinute),
      'endMinute': serializer.toJson<int>(endMinute),
    };
  }

  MeetingOccurrence copyWith({
    int? id,
    int? meetingId,
    String? localDate,
    int? startMinute,
    int? endMinute,
  }) => MeetingOccurrence(
    id: id ?? this.id,
    meetingId: meetingId ?? this.meetingId,
    localDate: localDate ?? this.localDate,
    startMinute: startMinute ?? this.startMinute,
    endMinute: endMinute ?? this.endMinute,
  );
  MeetingOccurrence copyWithCompanion(MeetingOccurrencesCompanion data) {
    return MeetingOccurrence(
      id: data.id.present ? data.id.value : this.id,
      meetingId: data.meetingId.present ? data.meetingId.value : this.meetingId,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      startMinute: data.startMinute.present
          ? data.startMinute.value
          : this.startMinute,
      endMinute: data.endMinute.present ? data.endMinute.value : this.endMinute,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MeetingOccurrence(')
          ..write('id: $id, ')
          ..write('meetingId: $meetingId, ')
          ..write('localDate: $localDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, meetingId, localDate, startMinute, endMinute);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MeetingOccurrence &&
          other.id == this.id &&
          other.meetingId == this.meetingId &&
          other.localDate == this.localDate &&
          other.startMinute == this.startMinute &&
          other.endMinute == this.endMinute);
}

class MeetingOccurrencesCompanion extends UpdateCompanion<MeetingOccurrence> {
  final Value<int> id;
  final Value<int> meetingId;
  final Value<String> localDate;
  final Value<int> startMinute;
  final Value<int> endMinute;
  const MeetingOccurrencesCompanion({
    this.id = const Value.absent(),
    this.meetingId = const Value.absent(),
    this.localDate = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.endMinute = const Value.absent(),
  });
  MeetingOccurrencesCompanion.insert({
    this.id = const Value.absent(),
    required int meetingId,
    required String localDate,
    required int startMinute,
    required int endMinute,
  }) : meetingId = Value(meetingId),
       localDate = Value(localDate),
       startMinute = Value(startMinute),
       endMinute = Value(endMinute);
  static Insertable<MeetingOccurrence> custom({
    Expression<int>? id,
    Expression<int>? meetingId,
    Expression<String>? localDate,
    Expression<int>? startMinute,
    Expression<int>? endMinute,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (meetingId != null) 'meeting_id': meetingId,
      if (localDate != null) 'local_date': localDate,
      if (startMinute != null) 'start_minute': startMinute,
      if (endMinute != null) 'end_minute': endMinute,
    });
  }

  MeetingOccurrencesCompanion copyWith({
    Value<int>? id,
    Value<int>? meetingId,
    Value<String>? localDate,
    Value<int>? startMinute,
    Value<int>? endMinute,
  }) {
    return MeetingOccurrencesCompanion(
      id: id ?? this.id,
      meetingId: meetingId ?? this.meetingId,
      localDate: localDate ?? this.localDate,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (meetingId.present) {
      map['meeting_id'] = Variable<int>(meetingId.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (endMinute.present) {
      map['end_minute'] = Variable<int>(endMinute.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MeetingOccurrencesCompanion(')
          ..write('id: $id, ')
          ..write('meetingId: $meetingId, ')
          ..write('localDate: $localDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('endMinute: $endMinute')
          ..write(')'))
        .toString();
  }
}

class $MeetingAttendancesTable extends MeetingAttendances
    with TableInfo<$MeetingAttendancesTable, MeetingAttendance> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MeetingAttendancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<int> occurrenceId = GeneratedColumn<int>(
    'occurrence_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES meeting_occurrences (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _periodIdMeta = const VerificationMeta(
    'periodId',
  );
  @override
  late final GeneratedColumn<int> periodId = GeneratedColumn<int>(
    'period_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [occurrenceId, periodId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meeting_attendances';
  @override
  VerificationContext validateIntegrity(
    Insertable<MeetingAttendance> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    }
    if (data.containsKey('period_id')) {
      context.handle(
        _periodIdMeta,
        periodId.isAcceptableOrUnknown(data['period_id']!, _periodIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {occurrenceId};
  @override
  MeetingAttendance map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MeetingAttendance(
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurrence_id'],
      )!,
      periodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}period_id'],
      ),
    );
  }

  @override
  $MeetingAttendancesTable createAlias(String alias) {
    return $MeetingAttendancesTable(attachedDatabase, alias);
  }
}

class MeetingAttendance extends DataClass
    implements Insertable<MeetingAttendance> {
  final int occurrenceId;
  final int? periodId;
  const MeetingAttendance({required this.occurrenceId, this.periodId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['occurrence_id'] = Variable<int>(occurrenceId);
    if (!nullToAbsent || periodId != null) {
      map['period_id'] = Variable<int>(periodId);
    }
    return map;
  }

  MeetingAttendancesCompanion toCompanion(bool nullToAbsent) {
    return MeetingAttendancesCompanion(
      occurrenceId: Value(occurrenceId),
      periodId: periodId == null && nullToAbsent
          ? const Value.absent()
          : Value(periodId),
    );
  }

  factory MeetingAttendance.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MeetingAttendance(
      occurrenceId: serializer.fromJson<int>(json['occurrenceId']),
      periodId: serializer.fromJson<int?>(json['periodId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'occurrenceId': serializer.toJson<int>(occurrenceId),
      'periodId': serializer.toJson<int?>(periodId),
    };
  }

  MeetingAttendance copyWith({
    int? occurrenceId,
    Value<int?> periodId = const Value.absent(),
  }) => MeetingAttendance(
    occurrenceId: occurrenceId ?? this.occurrenceId,
    periodId: periodId.present ? periodId.value : this.periodId,
  );
  MeetingAttendance copyWithCompanion(MeetingAttendancesCompanion data) {
    return MeetingAttendance(
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      periodId: data.periodId.present ? data.periodId.value : this.periodId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MeetingAttendance(')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('periodId: $periodId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(occurrenceId, periodId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MeetingAttendance &&
          other.occurrenceId == this.occurrenceId &&
          other.periodId == this.periodId);
}

class MeetingAttendancesCompanion extends UpdateCompanion<MeetingAttendance> {
  final Value<int> occurrenceId;
  final Value<int?> periodId;
  const MeetingAttendancesCompanion({
    this.occurrenceId = const Value.absent(),
    this.periodId = const Value.absent(),
  });
  MeetingAttendancesCompanion.insert({
    this.occurrenceId = const Value.absent(),
    this.periodId = const Value.absent(),
  });
  static Insertable<MeetingAttendance> custom({
    Expression<int>? occurrenceId,
    Expression<int>? periodId,
  }) {
    return RawValuesInsertable({
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (periodId != null) 'period_id': periodId,
    });
  }

  MeetingAttendancesCompanion copyWith({
    Value<int>? occurrenceId,
    Value<int?>? periodId,
  }) {
    return MeetingAttendancesCompanion(
      occurrenceId: occurrenceId ?? this.occurrenceId,
      periodId: periodId ?? this.periodId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<int>(occurrenceId.value);
    }
    if (periodId.present) {
      map['period_id'] = Variable<int>(periodId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MeetingAttendancesCompanion(')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('periodId: $periodId')
          ..write(')'))
        .toString();
  }
}

class $MeetingMemoriesTable extends MeetingMemories
    with TableInfo<$MeetingMemoriesTable, MeetingMemory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MeetingMemoriesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _occurrenceIdMeta = const VerificationMeta(
    'occurrenceId',
  );
  @override
  late final GeneratedColumn<int> occurrenceId = GeneratedColumn<int>(
    'occurrence_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES meeting_occurrences (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _periodIdMeta = const VerificationMeta(
    'periodId',
  );
  @override
  late final GeneratedColumn<int> periodId = GeneratedColumn<int>(
    'period_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES recovery_periods (id)',
    ),
  );
  static const VerificationMeta _periodResolvedMeta = const VerificationMeta(
    'periodResolved',
  );
  @override
  late final GeneratedColumn<bool> periodResolved = GeneratedColumn<bool>(
    'period_resolved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("period_resolved" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyDocumentMeta = const VerificationMeta(
    'bodyDocument',
  );
  @override
  late final GeneratedColumn<String> bodyDocument = GeneratedColumn<String>(
    'body_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    occurrenceId,
    periodId,
    periodResolved,
    body,
    bodyDocument,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meeting_memories';
  @override
  VerificationContext validateIntegrity(
    Insertable<MeetingMemory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('occurrence_id')) {
      context.handle(
        _occurrenceIdMeta,
        occurrenceId.isAcceptableOrUnknown(
          data['occurrence_id']!,
          _occurrenceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurrenceIdMeta);
    }
    if (data.containsKey('period_id')) {
      context.handle(
        _periodIdMeta,
        periodId.isAcceptableOrUnknown(data['period_id']!, _periodIdMeta),
      );
    }
    if (data.containsKey('period_resolved')) {
      context.handle(
        _periodResolvedMeta,
        periodResolved.isAcceptableOrUnknown(
          data['period_resolved']!,
          _periodResolvedMeta,
        ),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('body_document')) {
      context.handle(
        _bodyDocumentMeta,
        bodyDocument.isAcceptableOrUnknown(
          data['body_document']!,
          _bodyDocumentMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MeetingMemory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MeetingMemory(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      occurrenceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurrence_id'],
      )!,
      periodId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}period_id'],
      ),
      periodResolved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}period_resolved'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      bodyDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_document'],
      ),
    );
  }

  @override
  $MeetingMemoriesTable createAlias(String alias) {
    return $MeetingMemoriesTable(attachedDatabase, alias);
  }
}

class MeetingMemory extends DataClass implements Insertable<MeetingMemory> {
  final int id;
  final int occurrenceId;
  final int? periodId;
  final bool periodResolved;
  final String body;
  final String? bodyDocument;
  const MeetingMemory({
    required this.id,
    required this.occurrenceId,
    this.periodId,
    required this.periodResolved,
    required this.body,
    this.bodyDocument,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['occurrence_id'] = Variable<int>(occurrenceId);
    if (!nullToAbsent || periodId != null) {
      map['period_id'] = Variable<int>(periodId);
    }
    map['period_resolved'] = Variable<bool>(periodResolved);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || bodyDocument != null) {
      map['body_document'] = Variable<String>(bodyDocument);
    }
    return map;
  }

  MeetingMemoriesCompanion toCompanion(bool nullToAbsent) {
    return MeetingMemoriesCompanion(
      id: Value(id),
      occurrenceId: Value(occurrenceId),
      periodId: periodId == null && nullToAbsent
          ? const Value.absent()
          : Value(periodId),
      periodResolved: Value(periodResolved),
      body: Value(body),
      bodyDocument: bodyDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyDocument),
    );
  }

  factory MeetingMemory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MeetingMemory(
      id: serializer.fromJson<int>(json['id']),
      occurrenceId: serializer.fromJson<int>(json['occurrenceId']),
      periodId: serializer.fromJson<int?>(json['periodId']),
      periodResolved: serializer.fromJson<bool>(json['periodResolved']),
      body: serializer.fromJson<String>(json['body']),
      bodyDocument: serializer.fromJson<String?>(json['bodyDocument']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'occurrenceId': serializer.toJson<int>(occurrenceId),
      'periodId': serializer.toJson<int?>(periodId),
      'periodResolved': serializer.toJson<bool>(periodResolved),
      'body': serializer.toJson<String>(body),
      'bodyDocument': serializer.toJson<String?>(bodyDocument),
    };
  }

  MeetingMemory copyWith({
    int? id,
    int? occurrenceId,
    Value<int?> periodId = const Value.absent(),
    bool? periodResolved,
    String? body,
    Value<String?> bodyDocument = const Value.absent(),
  }) => MeetingMemory(
    id: id ?? this.id,
    occurrenceId: occurrenceId ?? this.occurrenceId,
    periodId: periodId.present ? periodId.value : this.periodId,
    periodResolved: periodResolved ?? this.periodResolved,
    body: body ?? this.body,
    bodyDocument: bodyDocument.present ? bodyDocument.value : this.bodyDocument,
  );
  MeetingMemory copyWithCompanion(MeetingMemoriesCompanion data) {
    return MeetingMemory(
      id: data.id.present ? data.id.value : this.id,
      occurrenceId: data.occurrenceId.present
          ? data.occurrenceId.value
          : this.occurrenceId,
      periodId: data.periodId.present ? data.periodId.value : this.periodId,
      periodResolved: data.periodResolved.present
          ? data.periodResolved.value
          : this.periodResolved,
      body: data.body.present ? data.body.value : this.body,
      bodyDocument: data.bodyDocument.present
          ? data.bodyDocument.value
          : this.bodyDocument,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MeetingMemory(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('periodId: $periodId, ')
          ..write('periodResolved: $periodResolved, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    occurrenceId,
    periodId,
    periodResolved,
    body,
    bodyDocument,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MeetingMemory &&
          other.id == this.id &&
          other.occurrenceId == this.occurrenceId &&
          other.periodId == this.periodId &&
          other.periodResolved == this.periodResolved &&
          other.body == this.body &&
          other.bodyDocument == this.bodyDocument);
}

class MeetingMemoriesCompanion extends UpdateCompanion<MeetingMemory> {
  final Value<int> id;
  final Value<int> occurrenceId;
  final Value<int?> periodId;
  final Value<bool> periodResolved;
  final Value<String> body;
  final Value<String?> bodyDocument;
  const MeetingMemoriesCompanion({
    this.id = const Value.absent(),
    this.occurrenceId = const Value.absent(),
    this.periodId = const Value.absent(),
    this.periodResolved = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyDocument = const Value.absent(),
  });
  MeetingMemoriesCompanion.insert({
    this.id = const Value.absent(),
    required int occurrenceId,
    this.periodId = const Value.absent(),
    this.periodResolved = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyDocument = const Value.absent(),
  }) : occurrenceId = Value(occurrenceId);
  static Insertable<MeetingMemory> custom({
    Expression<int>? id,
    Expression<int>? occurrenceId,
    Expression<int>? periodId,
    Expression<bool>? periodResolved,
    Expression<String>? body,
    Expression<String>? bodyDocument,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (occurrenceId != null) 'occurrence_id': occurrenceId,
      if (periodId != null) 'period_id': periodId,
      if (periodResolved != null) 'period_resolved': periodResolved,
      if (body != null) 'body': body,
      if (bodyDocument != null) 'body_document': bodyDocument,
    });
  }

  MeetingMemoriesCompanion copyWith({
    Value<int>? id,
    Value<int>? occurrenceId,
    Value<int?>? periodId,
    Value<bool>? periodResolved,
    Value<String>? body,
    Value<String?>? bodyDocument,
  }) {
    return MeetingMemoriesCompanion(
      id: id ?? this.id,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      periodId: periodId ?? this.periodId,
      periodResolved: periodResolved ?? this.periodResolved,
      body: body ?? this.body,
      bodyDocument: bodyDocument ?? this.bodyDocument,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (occurrenceId.present) {
      map['occurrence_id'] = Variable<int>(occurrenceId.value);
    }
    if (periodId.present) {
      map['period_id'] = Variable<int>(periodId.value);
    }
    if (periodResolved.present) {
      map['period_resolved'] = Variable<bool>(periodResolved.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (bodyDocument.present) {
      map['body_document'] = Variable<String>(bodyDocument.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MeetingMemoriesCompanion(')
          ..write('id: $id, ')
          ..write('occurrenceId: $occurrenceId, ')
          ..write('periodId: $periodId, ')
          ..write('periodResolved: $periodResolved, ')
          ..write('body: $body, ')
          ..write('bodyDocument: $bodyDocument')
          ..write(')'))
        .toString();
  }
}

class $VoiceMemosTable extends VoiceMemos
    with TableInfo<$VoiceMemosTable, VoiceMemo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VoiceMemosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _memoIdMeta = const VerificationMeta('memoId');
  @override
  late final GeneratedColumn<String> memoId = GeneratedColumn<String>(
    'memo_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reflectionIdMeta = const VerificationMeta(
    'reflectionId',
  );
  @override
  late final GeneratedColumn<int> reflectionId = GeneratedColumn<int>(
    'reflection_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES daily_reflections (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _meetingMemoryIdMeta = const VerificationMeta(
    'meetingMemoryId',
  );
  @override
  late final GeneratedColumn<int> meetingMemoryId = GeneratedColumn<int>(
    'meeting_memory_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES meeting_memories (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAtUtc =
      GeneratedColumn<DateTime>(
        'created_at_utc',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($VoiceMemosTable.$convertercreatedAtUtc);
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _byteLengthMeta = const VerificationMeta(
    'byteLength',
  );
  @override
  late final GeneratedColumn<int> byteLength = GeneratedColumn<int>(
    'byte_length',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _displayTitleMeta = const VerificationMeta(
    'displayTitle',
  );
  @override
  late final GeneratedColumn<String> displayTitle = GeneratedColumn<String>(
    'display_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _survivalNoteIdMeta = const VerificationMeta(
    'survivalNoteId',
  );
  @override
  late final GeneratedColumn<int> survivalNoteId = GeneratedColumn<int>(
    'survival_note_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES survival_notes (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    memoId,
    reflectionId,
    meetingMemoryId,
    createdAtUtc,
    durationMs,
    byteLength,
    state,
    displayTitle,
    survivalNoteId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'voice_memos';
  @override
  VerificationContext validateIntegrity(
    Insertable<VoiceMemo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('memo_id')) {
      context.handle(
        _memoIdMeta,
        memoId.isAcceptableOrUnknown(data['memo_id']!, _memoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_memoIdMeta);
    }
    if (data.containsKey('reflection_id')) {
      context.handle(
        _reflectionIdMeta,
        reflectionId.isAcceptableOrUnknown(
          data['reflection_id']!,
          _reflectionIdMeta,
        ),
      );
    }
    if (data.containsKey('meeting_memory_id')) {
      context.handle(
        _meetingMemoryIdMeta,
        meetingMemoryId.isAcceptableOrUnknown(
          data['meeting_memory_id']!,
          _meetingMemoryIdMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('byte_length')) {
      context.handle(
        _byteLengthMeta,
        byteLength.isAcceptableOrUnknown(data['byte_length']!, _byteLengthMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('display_title')) {
      context.handle(
        _displayTitleMeta,
        displayTitle.isAcceptableOrUnknown(
          data['display_title']!,
          _displayTitleMeta,
        ),
      );
    }
    if (data.containsKey('survival_note_id')) {
      context.handle(
        _survivalNoteIdMeta,
        survivalNoteId.isAcceptableOrUnknown(
          data['survival_note_id']!,
          _survivalNoteIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {memoId};
  @override
  VoiceMemo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VoiceMemo(
      memoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo_id'],
      )!,
      reflectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reflection_id'],
      ),
      meetingMemoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}meeting_memory_id'],
      ),
      createdAtUtc: $VoiceMemosTable.$convertercreatedAtUtc.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at_utc'],
        )!,
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      byteLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_length'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      displayTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_title'],
      ),
      survivalNoteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}survival_note_id'],
      ),
    );
  }

  @override
  $VoiceMemosTable createAlias(String alias) {
    return $VoiceMemosTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAtUtc =
      const UtcInstant();
}

class VoiceMemo extends DataClass implements Insertable<VoiceMemo> {
  final String memoId;
  final int? reflectionId;
  final int? meetingMemoryId;
  final DateTime createdAtUtc;
  final int durationMs;
  final int byteLength;
  final String state;
  final String? displayTitle;
  final int? survivalNoteId;
  const VoiceMemo({
    required this.memoId,
    this.reflectionId,
    this.meetingMemoryId,
    required this.createdAtUtc,
    required this.durationMs,
    required this.byteLength,
    required this.state,
    this.displayTitle,
    this.survivalNoteId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['memo_id'] = Variable<String>(memoId);
    if (!nullToAbsent || reflectionId != null) {
      map['reflection_id'] = Variable<int>(reflectionId);
    }
    if (!nullToAbsent || meetingMemoryId != null) {
      map['meeting_memory_id'] = Variable<int>(meetingMemoryId);
    }
    {
      map['created_at_utc'] = Variable<DateTime>(
        $VoiceMemosTable.$convertercreatedAtUtc.toSql(createdAtUtc),
      );
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['byte_length'] = Variable<int>(byteLength);
    map['state'] = Variable<String>(state);
    if (!nullToAbsent || displayTitle != null) {
      map['display_title'] = Variable<String>(displayTitle);
    }
    if (!nullToAbsent || survivalNoteId != null) {
      map['survival_note_id'] = Variable<int>(survivalNoteId);
    }
    return map;
  }

  VoiceMemosCompanion toCompanion(bool nullToAbsent) {
    return VoiceMemosCompanion(
      memoId: Value(memoId),
      reflectionId: reflectionId == null && nullToAbsent
          ? const Value.absent()
          : Value(reflectionId),
      meetingMemoryId: meetingMemoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(meetingMemoryId),
      createdAtUtc: Value(createdAtUtc),
      durationMs: Value(durationMs),
      byteLength: Value(byteLength),
      state: Value(state),
      displayTitle: displayTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(displayTitle),
      survivalNoteId: survivalNoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(survivalNoteId),
    );
  }

  factory VoiceMemo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VoiceMemo(
      memoId: serializer.fromJson<String>(json['memoId']),
      reflectionId: serializer.fromJson<int?>(json['reflectionId']),
      meetingMemoryId: serializer.fromJson<int?>(json['meetingMemoryId']),
      createdAtUtc: serializer.fromJson<DateTime>(json['createdAtUtc']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      byteLength: serializer.fromJson<int>(json['byteLength']),
      state: serializer.fromJson<String>(json['state']),
      displayTitle: serializer.fromJson<String?>(json['displayTitle']),
      survivalNoteId: serializer.fromJson<int?>(json['survivalNoteId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'memoId': serializer.toJson<String>(memoId),
      'reflectionId': serializer.toJson<int?>(reflectionId),
      'meetingMemoryId': serializer.toJson<int?>(meetingMemoryId),
      'createdAtUtc': serializer.toJson<DateTime>(createdAtUtc),
      'durationMs': serializer.toJson<int>(durationMs),
      'byteLength': serializer.toJson<int>(byteLength),
      'state': serializer.toJson<String>(state),
      'displayTitle': serializer.toJson<String?>(displayTitle),
      'survivalNoteId': serializer.toJson<int?>(survivalNoteId),
    };
  }

  VoiceMemo copyWith({
    String? memoId,
    Value<int?> reflectionId = const Value.absent(),
    Value<int?> meetingMemoryId = const Value.absent(),
    DateTime? createdAtUtc,
    int? durationMs,
    int? byteLength,
    String? state,
    Value<String?> displayTitle = const Value.absent(),
    Value<int?> survivalNoteId = const Value.absent(),
  }) => VoiceMemo(
    memoId: memoId ?? this.memoId,
    reflectionId: reflectionId.present ? reflectionId.value : this.reflectionId,
    meetingMemoryId: meetingMemoryId.present
        ? meetingMemoryId.value
        : this.meetingMemoryId,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    durationMs: durationMs ?? this.durationMs,
    byteLength: byteLength ?? this.byteLength,
    state: state ?? this.state,
    displayTitle: displayTitle.present ? displayTitle.value : this.displayTitle,
    survivalNoteId: survivalNoteId.present
        ? survivalNoteId.value
        : this.survivalNoteId,
  );
  VoiceMemo copyWithCompanion(VoiceMemosCompanion data) {
    return VoiceMemo(
      memoId: data.memoId.present ? data.memoId.value : this.memoId,
      reflectionId: data.reflectionId.present
          ? data.reflectionId.value
          : this.reflectionId,
      meetingMemoryId: data.meetingMemoryId.present
          ? data.meetingMemoryId.value
          : this.meetingMemoryId,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      byteLength: data.byteLength.present
          ? data.byteLength.value
          : this.byteLength,
      state: data.state.present ? data.state.value : this.state,
      displayTitle: data.displayTitle.present
          ? data.displayTitle.value
          : this.displayTitle,
      survivalNoteId: data.survivalNoteId.present
          ? data.survivalNoteId.value
          : this.survivalNoteId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VoiceMemo(')
          ..write('memoId: $memoId, ')
          ..write('reflectionId: $reflectionId, ')
          ..write('meetingMemoryId: $meetingMemoryId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('durationMs: $durationMs, ')
          ..write('byteLength: $byteLength, ')
          ..write('state: $state, ')
          ..write('displayTitle: $displayTitle, ')
          ..write('survivalNoteId: $survivalNoteId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    memoId,
    reflectionId,
    meetingMemoryId,
    createdAtUtc,
    durationMs,
    byteLength,
    state,
    displayTitle,
    survivalNoteId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VoiceMemo &&
          other.memoId == this.memoId &&
          other.reflectionId == this.reflectionId &&
          other.meetingMemoryId == this.meetingMemoryId &&
          other.createdAtUtc == this.createdAtUtc &&
          other.durationMs == this.durationMs &&
          other.byteLength == this.byteLength &&
          other.state == this.state &&
          other.displayTitle == this.displayTitle &&
          other.survivalNoteId == this.survivalNoteId);
}

class VoiceMemosCompanion extends UpdateCompanion<VoiceMemo> {
  final Value<String> memoId;
  final Value<int?> reflectionId;
  final Value<int?> meetingMemoryId;
  final Value<DateTime> createdAtUtc;
  final Value<int> durationMs;
  final Value<int> byteLength;
  final Value<String> state;
  final Value<String?> displayTitle;
  final Value<int?> survivalNoteId;
  final Value<int> rowid;
  const VoiceMemosCompanion({
    this.memoId = const Value.absent(),
    this.reflectionId = const Value.absent(),
    this.meetingMemoryId = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.byteLength = const Value.absent(),
    this.state = const Value.absent(),
    this.displayTitle = const Value.absent(),
    this.survivalNoteId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VoiceMemosCompanion.insert({
    required String memoId,
    this.reflectionId = const Value.absent(),
    this.meetingMemoryId = const Value.absent(),
    required DateTime createdAtUtc,
    this.durationMs = const Value.absent(),
    this.byteLength = const Value.absent(),
    this.state = const Value.absent(),
    this.displayTitle = const Value.absent(),
    this.survivalNoteId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : memoId = Value(memoId),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<VoiceMemo> custom({
    Expression<String>? memoId,
    Expression<int>? reflectionId,
    Expression<int>? meetingMemoryId,
    Expression<DateTime>? createdAtUtc,
    Expression<int>? durationMs,
    Expression<int>? byteLength,
    Expression<String>? state,
    Expression<String>? displayTitle,
    Expression<int>? survivalNoteId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (memoId != null) 'memo_id': memoId,
      if (reflectionId != null) 'reflection_id': reflectionId,
      if (meetingMemoryId != null) 'meeting_memory_id': meetingMemoryId,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (durationMs != null) 'duration_ms': durationMs,
      if (byteLength != null) 'byte_length': byteLength,
      if (state != null) 'state': state,
      if (displayTitle != null) 'display_title': displayTitle,
      if (survivalNoteId != null) 'survival_note_id': survivalNoteId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VoiceMemosCompanion copyWith({
    Value<String>? memoId,
    Value<int?>? reflectionId,
    Value<int?>? meetingMemoryId,
    Value<DateTime>? createdAtUtc,
    Value<int>? durationMs,
    Value<int>? byteLength,
    Value<String>? state,
    Value<String?>? displayTitle,
    Value<int?>? survivalNoteId,
    Value<int>? rowid,
  }) {
    return VoiceMemosCompanion(
      memoId: memoId ?? this.memoId,
      reflectionId: reflectionId ?? this.reflectionId,
      meetingMemoryId: meetingMemoryId ?? this.meetingMemoryId,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      durationMs: durationMs ?? this.durationMs,
      byteLength: byteLength ?? this.byteLength,
      state: state ?? this.state,
      displayTitle: displayTitle ?? this.displayTitle,
      survivalNoteId: survivalNoteId ?? this.survivalNoteId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (memoId.present) {
      map['memo_id'] = Variable<String>(memoId.value);
    }
    if (reflectionId.present) {
      map['reflection_id'] = Variable<int>(reflectionId.value);
    }
    if (meetingMemoryId.present) {
      map['meeting_memory_id'] = Variable<int>(meetingMemoryId.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<DateTime>(
        $VoiceMemosTable.$convertercreatedAtUtc.toSql(createdAtUtc.value),
      );
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (byteLength.present) {
      map['byte_length'] = Variable<int>(byteLength.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (displayTitle.present) {
      map['display_title'] = Variable<String>(displayTitle.value);
    }
    if (survivalNoteId.present) {
      map['survival_note_id'] = Variable<int>(survivalNoteId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VoiceMemosCompanion(')
          ..write('memoId: $memoId, ')
          ..write('reflectionId: $reflectionId, ')
          ..write('meetingMemoryId: $meetingMemoryId, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('durationMs: $durationMs, ')
          ..write('byteLength: $byteLength, ')
          ..write('state: $state, ')
          ..write('displayTitle: $displayTitle, ')
          ..write('survivalNoteId: $survivalNoteId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VoiceCleanupTable extends VoiceCleanup
    with TableInfo<$VoiceCleanupTable, VoiceCleanupData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VoiceCleanupTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _memoIdMeta = const VerificationMeta('memoId');
  @override
  late final GeneratedColumn<String> memoId = GeneratedColumn<String>(
    'memo_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [memoId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'voice_cleanup';
  @override
  VerificationContext validateIntegrity(
    Insertable<VoiceCleanupData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('memo_id')) {
      context.handle(
        _memoIdMeta,
        memoId.isAcceptableOrUnknown(data['memo_id']!, _memoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_memoIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {memoId};
  @override
  VoiceCleanupData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VoiceCleanupData(
      memoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo_id'],
      )!,
    );
  }

  @override
  $VoiceCleanupTable createAlias(String alias) {
    return $VoiceCleanupTable(attachedDatabase, alias);
  }
}

class VoiceCleanupData extends DataClass
    implements Insertable<VoiceCleanupData> {
  final String memoId;
  const VoiceCleanupData({required this.memoId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['memo_id'] = Variable<String>(memoId);
    return map;
  }

  VoiceCleanupCompanion toCompanion(bool nullToAbsent) {
    return VoiceCleanupCompanion(memoId: Value(memoId));
  }

  factory VoiceCleanupData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VoiceCleanupData(
      memoId: serializer.fromJson<String>(json['memoId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'memoId': serializer.toJson<String>(memoId)};
  }

  VoiceCleanupData copyWith({String? memoId}) =>
      VoiceCleanupData(memoId: memoId ?? this.memoId);
  VoiceCleanupData copyWithCompanion(VoiceCleanupCompanion data) {
    return VoiceCleanupData(
      memoId: data.memoId.present ? data.memoId.value : this.memoId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VoiceCleanupData(')
          ..write('memoId: $memoId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => memoId.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VoiceCleanupData && other.memoId == this.memoId);
}

class VoiceCleanupCompanion extends UpdateCompanion<VoiceCleanupData> {
  final Value<String> memoId;
  final Value<int> rowid;
  const VoiceCleanupCompanion({
    this.memoId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VoiceCleanupCompanion.insert({
    required String memoId,
    this.rowid = const Value.absent(),
  }) : memoId = Value(memoId);
  static Insertable<VoiceCleanupData> custom({
    Expression<String>? memoId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (memoId != null) 'memo_id': memoId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VoiceCleanupCompanion copyWith({Value<String>? memoId, Value<int>? rowid}) {
    return VoiceCleanupCompanion(
      memoId: memoId ?? this.memoId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (memoId.present) {
      map['memo_id'] = Variable<String>(memoId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VoiceCleanupCompanion(')
          ..write('memoId: $memoId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WaterInventoryTable extends WaterInventory
    with TableInfo<$WaterInventoryTable, WaterInventoryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WaterInventoryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [type, count];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'water_inventory';
  @override
  VerificationContext validateIntegrity(
    Insertable<WaterInventoryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {type};
  @override
  WaterInventoryData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WaterInventoryData(
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
    );
  }

  @override
  $WaterInventoryTable createAlias(String alias) {
    return $WaterInventoryTable(attachedDatabase, alias);
  }
}

class WaterInventoryData extends DataClass
    implements Insertable<WaterInventoryData> {
  final String type;
  final int count;
  const WaterInventoryData({required this.type, required this.count});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['type'] = Variable<String>(type);
    map['count'] = Variable<int>(count);
    return map;
  }

  WaterInventoryCompanion toCompanion(bool nullToAbsent) {
    return WaterInventoryCompanion(type: Value(type), count: Value(count));
  }

  factory WaterInventoryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WaterInventoryData(
      type: serializer.fromJson<String>(json['type']),
      count: serializer.fromJson<int>(json['count']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'type': serializer.toJson<String>(type),
      'count': serializer.toJson<int>(count),
    };
  }

  WaterInventoryData copyWith({String? type, int? count}) =>
      WaterInventoryData(type: type ?? this.type, count: count ?? this.count);
  WaterInventoryData copyWithCompanion(WaterInventoryCompanion data) {
    return WaterInventoryData(
      type: data.type.present ? data.type.value : this.type,
      count: data.count.present ? data.count.value : this.count,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WaterInventoryData(')
          ..write('type: $type, ')
          ..write('count: $count')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(type, count);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WaterInventoryData &&
          other.type == this.type &&
          other.count == this.count);
}

class WaterInventoryCompanion extends UpdateCompanion<WaterInventoryData> {
  final Value<String> type;
  final Value<int> count;
  final Value<int> rowid;
  const WaterInventoryCompanion({
    this.type = const Value.absent(),
    this.count = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WaterInventoryCompanion.insert({
    required String type,
    this.count = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : type = Value(type);
  static Insertable<WaterInventoryData> custom({
    Expression<String>? type,
    Expression<int>? count,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (type != null) 'type': type,
      if (count != null) 'count': count,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WaterInventoryCompanion copyWith({
    Value<String>? type,
    Value<int>? count,
    Value<int>? rowid,
  }) {
    return WaterInventoryCompanion(
      type: type ?? this.type,
      count: count ?? this.count,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WaterInventoryCompanion(')
          ..write('type: $type, ')
          ..write('count: $count, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WaterTilesTable extends WaterTiles
    with TableInfo<$WaterTilesTable, WaterTile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WaterTilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _columnMeta = const VerificationMeta('column');
  @override
  late final GeneratedColumn<int> column = GeneratedColumn<int>(
    'column',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowMeta = const VerificationMeta('row');
  @override
  late final GeneratedColumn<int> row = GeneratedColumn<int>(
    'row',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _turnsMeta = const VerificationMeta('turns');
  @override
  late final GeneratedColumn<int> turns = GeneratedColumn<int>(
    'turns',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _variantIdMeta = const VerificationMeta(
    'variantId',
  );
  @override
  late final GeneratedColumn<String> variantId = GeneratedColumn<String>(
    'variant_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _visualSeedMeta = const VerificationMeta(
    'visualSeed',
  );
  @override
  late final GeneratedColumn<int> visualSeed = GeneratedColumn<int>(
    'visual_seed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artVersionMeta = const VerificationMeta(
    'artVersion',
  );
  @override
  late final GeneratedColumn<int> artVersion = GeneratedColumn<int>(
    'art_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  @override
  List<GeneratedColumn> get $columns => [
    column,
    row,
    type,
    turns,
    variantId,
    visualSeed,
    artVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'water_tiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<WaterTile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('column')) {
      context.handle(
        _columnMeta,
        column.isAcceptableOrUnknown(data['column']!, _columnMeta),
      );
    } else if (isInserting) {
      context.missing(_columnMeta);
    }
    if (data.containsKey('row')) {
      context.handle(
        _rowMeta,
        row.isAcceptableOrUnknown(data['row']!, _rowMeta),
      );
    } else if (isInserting) {
      context.missing(_rowMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('turns')) {
      context.handle(
        _turnsMeta,
        turns.isAcceptableOrUnknown(data['turns']!, _turnsMeta),
      );
    } else if (isInserting) {
      context.missing(_turnsMeta);
    }
    if (data.containsKey('variant_id')) {
      context.handle(
        _variantIdMeta,
        variantId.isAcceptableOrUnknown(data['variant_id']!, _variantIdMeta),
      );
    } else if (isInserting) {
      context.missing(_variantIdMeta);
    }
    if (data.containsKey('visual_seed')) {
      context.handle(
        _visualSeedMeta,
        visualSeed.isAcceptableOrUnknown(data['visual_seed']!, _visualSeedMeta),
      );
    } else if (isInserting) {
      context.missing(_visualSeedMeta);
    }
    if (data.containsKey('art_version')) {
      context.handle(
        _artVersionMeta,
        artVersion.isAcceptableOrUnknown(data['art_version']!, _artVersionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {column, row};
  @override
  WaterTile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WaterTile(
      column: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}column'],
      )!,
      row: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      turns: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}turns'],
      )!,
      variantId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variant_id'],
      )!,
      visualSeed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}visual_seed'],
      )!,
      artVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}art_version'],
      )!,
    );
  }

  @override
  $WaterTilesTable createAlias(String alias) {
    return $WaterTilesTable(attachedDatabase, alias);
  }
}

class WaterTile extends DataClass implements Insertable<WaterTile> {
  final int column;
  final int row;
  final String type;
  final int turns;
  final String variantId;
  final int visualSeed;
  final int artVersion;
  const WaterTile({
    required this.column,
    required this.row,
    required this.type,
    required this.turns,
    required this.variantId,
    required this.visualSeed,
    required this.artVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['column'] = Variable<int>(column);
    map['row'] = Variable<int>(row);
    map['type'] = Variable<String>(type);
    map['turns'] = Variable<int>(turns);
    map['variant_id'] = Variable<String>(variantId);
    map['visual_seed'] = Variable<int>(visualSeed);
    map['art_version'] = Variable<int>(artVersion);
    return map;
  }

  WaterTilesCompanion toCompanion(bool nullToAbsent) {
    return WaterTilesCompanion(
      column: Value(column),
      row: Value(row),
      type: Value(type),
      turns: Value(turns),
      variantId: Value(variantId),
      visualSeed: Value(visualSeed),
      artVersion: Value(artVersion),
    );
  }

  factory WaterTile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WaterTile(
      column: serializer.fromJson<int>(json['column']),
      row: serializer.fromJson<int>(json['row']),
      type: serializer.fromJson<String>(json['type']),
      turns: serializer.fromJson<int>(json['turns']),
      variantId: serializer.fromJson<String>(json['variantId']),
      visualSeed: serializer.fromJson<int>(json['visualSeed']),
      artVersion: serializer.fromJson<int>(json['artVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'column': serializer.toJson<int>(column),
      'row': serializer.toJson<int>(row),
      'type': serializer.toJson<String>(type),
      'turns': serializer.toJson<int>(turns),
      'variantId': serializer.toJson<String>(variantId),
      'visualSeed': serializer.toJson<int>(visualSeed),
      'artVersion': serializer.toJson<int>(artVersion),
    };
  }

  WaterTile copyWith({
    int? column,
    int? row,
    String? type,
    int? turns,
    String? variantId,
    int? visualSeed,
    int? artVersion,
  }) => WaterTile(
    column: column ?? this.column,
    row: row ?? this.row,
    type: type ?? this.type,
    turns: turns ?? this.turns,
    variantId: variantId ?? this.variantId,
    visualSeed: visualSeed ?? this.visualSeed,
    artVersion: artVersion ?? this.artVersion,
  );
  WaterTile copyWithCompanion(WaterTilesCompanion data) {
    return WaterTile(
      column: data.column.present ? data.column.value : this.column,
      row: data.row.present ? data.row.value : this.row,
      type: data.type.present ? data.type.value : this.type,
      turns: data.turns.present ? data.turns.value : this.turns,
      variantId: data.variantId.present ? data.variantId.value : this.variantId,
      visualSeed: data.visualSeed.present
          ? data.visualSeed.value
          : this.visualSeed,
      artVersion: data.artVersion.present
          ? data.artVersion.value
          : this.artVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WaterTile(')
          ..write('column: $column, ')
          ..write('row: $row, ')
          ..write('type: $type, ')
          ..write('turns: $turns, ')
          ..write('variantId: $variantId, ')
          ..write('visualSeed: $visualSeed, ')
          ..write('artVersion: $artVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(column, row, type, turns, variantId, visualSeed, artVersion);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WaterTile &&
          other.column == this.column &&
          other.row == this.row &&
          other.type == this.type &&
          other.turns == this.turns &&
          other.variantId == this.variantId &&
          other.visualSeed == this.visualSeed &&
          other.artVersion == this.artVersion);
}

class WaterTilesCompanion extends UpdateCompanion<WaterTile> {
  final Value<int> column;
  final Value<int> row;
  final Value<String> type;
  final Value<int> turns;
  final Value<String> variantId;
  final Value<int> visualSeed;
  final Value<int> artVersion;
  final Value<int> rowid;
  const WaterTilesCompanion({
    this.column = const Value.absent(),
    this.row = const Value.absent(),
    this.type = const Value.absent(),
    this.turns = const Value.absent(),
    this.variantId = const Value.absent(),
    this.visualSeed = const Value.absent(),
    this.artVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WaterTilesCompanion.insert({
    required int column,
    required int row,
    required String type,
    required int turns,
    required String variantId,
    required int visualSeed,
    this.artVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : column = Value(column),
       row = Value(row),
       type = Value(type),
       turns = Value(turns),
       variantId = Value(variantId),
       visualSeed = Value(visualSeed);
  static Insertable<WaterTile> custom({
    Expression<int>? column,
    Expression<int>? row,
    Expression<String>? type,
    Expression<int>? turns,
    Expression<String>? variantId,
    Expression<int>? visualSeed,
    Expression<int>? artVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (column != null) 'column': column,
      if (row != null) 'row': row,
      if (type != null) 'type': type,
      if (turns != null) 'turns': turns,
      if (variantId != null) 'variant_id': variantId,
      if (visualSeed != null) 'visual_seed': visualSeed,
      if (artVersion != null) 'art_version': artVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WaterTilesCompanion copyWith({
    Value<int>? column,
    Value<int>? row,
    Value<String>? type,
    Value<int>? turns,
    Value<String>? variantId,
    Value<int>? visualSeed,
    Value<int>? artVersion,
    Value<int>? rowid,
  }) {
    return WaterTilesCompanion(
      column: column ?? this.column,
      row: row ?? this.row,
      type: type ?? this.type,
      turns: turns ?? this.turns,
      variantId: variantId ?? this.variantId,
      visualSeed: visualSeed ?? this.visualSeed,
      artVersion: artVersion ?? this.artVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (column.present) {
      map['column'] = Variable<int>(column.value);
    }
    if (row.present) {
      map['row'] = Variable<int>(row.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (turns.present) {
      map['turns'] = Variable<int>(turns.value);
    }
    if (variantId.present) {
      map['variant_id'] = Variable<String>(variantId.value);
    }
    if (visualSeed.present) {
      map['visual_seed'] = Variable<int>(visualSeed.value);
    }
    if (artVersion.present) {
      map['art_version'] = Variable<int>(artVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WaterTilesCompanion(')
          ..write('column: $column, ')
          ..write('row: $row, ')
          ..write('type: $type, ')
          ..write('turns: $turns, ')
          ..write('variantId: $variantId, ')
          ..write('visualSeed: $visualSeed, ')
          ..write('artVersion: $artVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WaterGameTable extends WaterGame
    with TableInfo<$WaterGameTable, WaterGameData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WaterGameTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _perspectiveMeta = const VerificationMeta(
    'perspective',
  );
  @override
  late final GeneratedColumn<bool> perspective = GeneratedColumn<bool>(
    'perspective',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("perspective" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _boardSeedMeta = const VerificationMeta(
    'boardSeed',
  );
  @override
  late final GeneratedColumn<int> boardSeed = GeneratedColumn<int>(
    'board_seed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _placementSerialMeta = const VerificationMeta(
    'placementSerial',
  );
  @override
  late final GeneratedColumn<int> placementSerial = GeneratedColumn<int>(
    'placement_serial',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _showStationCardsMeta = const VerificationMeta(
    'showStationCards',
  );
  @override
  late final GeneratedColumn<bool> showStationCards = GeneratedColumn<bool>(
    'show_station_cards',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_station_cards" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _legacyRecoveryRequiredMeta =
      const VerificationMeta('legacyRecoveryRequired');
  @override
  late final GeneratedColumn<bool> legacyRecoveryRequired =
      GeneratedColumn<bool>(
        'legacy_recovery_required',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("legacy_recovery_required" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _tileEngineMeta = const VerificationMeta(
    'tileEngine',
  );
  @override
  late final GeneratedColumn<String> tileEngine = GeneratedColumn<String>(
    'tile_engine',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('extended'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    revision,
    perspective,
    boardSeed,
    placementSerial,
    showStationCards,
    legacyRecoveryRequired,
    tileEngine,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'water_game';
  @override
  VerificationContext validateIntegrity(
    Insertable<WaterGameData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    if (data.containsKey('perspective')) {
      context.handle(
        _perspectiveMeta,
        perspective.isAcceptableOrUnknown(
          data['perspective']!,
          _perspectiveMeta,
        ),
      );
    }
    if (data.containsKey('board_seed')) {
      context.handle(
        _boardSeedMeta,
        boardSeed.isAcceptableOrUnknown(data['board_seed']!, _boardSeedMeta),
      );
    }
    if (data.containsKey('placement_serial')) {
      context.handle(
        _placementSerialMeta,
        placementSerial.isAcceptableOrUnknown(
          data['placement_serial']!,
          _placementSerialMeta,
        ),
      );
    }
    if (data.containsKey('show_station_cards')) {
      context.handle(
        _showStationCardsMeta,
        showStationCards.isAcceptableOrUnknown(
          data['show_station_cards']!,
          _showStationCardsMeta,
        ),
      );
    }
    if (data.containsKey('legacy_recovery_required')) {
      context.handle(
        _legacyRecoveryRequiredMeta,
        legacyRecoveryRequired.isAcceptableOrUnknown(
          data['legacy_recovery_required']!,
          _legacyRecoveryRequiredMeta,
        ),
      );
    }
    if (data.containsKey('tile_engine')) {
      context.handle(
        _tileEngineMeta,
        tileEngine.isAcceptableOrUnknown(data['tile_engine']!, _tileEngineMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WaterGameData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WaterGameData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
      perspective: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}perspective'],
      )!,
      boardSeed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}board_seed'],
      )!,
      placementSerial: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}placement_serial'],
      )!,
      showStationCards: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_station_cards'],
      )!,
      legacyRecoveryRequired: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}legacy_recovery_required'],
      )!,
      tileEngine: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tile_engine'],
      )!,
    );
  }

  @override
  $WaterGameTable createAlias(String alias) {
    return $WaterGameTable(attachedDatabase, alias);
  }
}

class WaterGameData extends DataClass implements Insertable<WaterGameData> {
  final int id;
  final int revision;
  final bool perspective;
  final int boardSeed;
  final int placementSerial;
  final bool showStationCards;
  final bool legacyRecoveryRequired;
  final String tileEngine;
  const WaterGameData({
    required this.id,
    required this.revision,
    required this.perspective,
    required this.boardSeed,
    required this.placementSerial,
    required this.showStationCards,
    required this.legacyRecoveryRequired,
    required this.tileEngine,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['revision'] = Variable<int>(revision);
    map['perspective'] = Variable<bool>(perspective);
    map['board_seed'] = Variable<int>(boardSeed);
    map['placement_serial'] = Variable<int>(placementSerial);
    map['show_station_cards'] = Variable<bool>(showStationCards);
    map['legacy_recovery_required'] = Variable<bool>(legacyRecoveryRequired);
    map['tile_engine'] = Variable<String>(tileEngine);
    return map;
  }

  WaterGameCompanion toCompanion(bool nullToAbsent) {
    return WaterGameCompanion(
      id: Value(id),
      revision: Value(revision),
      perspective: Value(perspective),
      boardSeed: Value(boardSeed),
      placementSerial: Value(placementSerial),
      showStationCards: Value(showStationCards),
      legacyRecoveryRequired: Value(legacyRecoveryRequired),
      tileEngine: Value(tileEngine),
    );
  }

  factory WaterGameData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WaterGameData(
      id: serializer.fromJson<int>(json['id']),
      revision: serializer.fromJson<int>(json['revision']),
      perspective: serializer.fromJson<bool>(json['perspective']),
      boardSeed: serializer.fromJson<int>(json['boardSeed']),
      placementSerial: serializer.fromJson<int>(json['placementSerial']),
      showStationCards: serializer.fromJson<bool>(json['showStationCards']),
      legacyRecoveryRequired: serializer.fromJson<bool>(
        json['legacyRecoveryRequired'],
      ),
      tileEngine: serializer.fromJson<String>(json['tileEngine']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'revision': serializer.toJson<int>(revision),
      'perspective': serializer.toJson<bool>(perspective),
      'boardSeed': serializer.toJson<int>(boardSeed),
      'placementSerial': serializer.toJson<int>(placementSerial),
      'showStationCards': serializer.toJson<bool>(showStationCards),
      'legacyRecoveryRequired': serializer.toJson<bool>(legacyRecoveryRequired),
      'tileEngine': serializer.toJson<String>(tileEngine),
    };
  }

  WaterGameData copyWith({
    int? id,
    int? revision,
    bool? perspective,
    int? boardSeed,
    int? placementSerial,
    bool? showStationCards,
    bool? legacyRecoveryRequired,
    String? tileEngine,
  }) => WaterGameData(
    id: id ?? this.id,
    revision: revision ?? this.revision,
    perspective: perspective ?? this.perspective,
    boardSeed: boardSeed ?? this.boardSeed,
    placementSerial: placementSerial ?? this.placementSerial,
    showStationCards: showStationCards ?? this.showStationCards,
    legacyRecoveryRequired:
        legacyRecoveryRequired ?? this.legacyRecoveryRequired,
    tileEngine: tileEngine ?? this.tileEngine,
  );
  WaterGameData copyWithCompanion(WaterGameCompanion data) {
    return WaterGameData(
      id: data.id.present ? data.id.value : this.id,
      revision: data.revision.present ? data.revision.value : this.revision,
      perspective: data.perspective.present
          ? data.perspective.value
          : this.perspective,
      boardSeed: data.boardSeed.present ? data.boardSeed.value : this.boardSeed,
      placementSerial: data.placementSerial.present
          ? data.placementSerial.value
          : this.placementSerial,
      showStationCards: data.showStationCards.present
          ? data.showStationCards.value
          : this.showStationCards,
      legacyRecoveryRequired: data.legacyRecoveryRequired.present
          ? data.legacyRecoveryRequired.value
          : this.legacyRecoveryRequired,
      tileEngine: data.tileEngine.present
          ? data.tileEngine.value
          : this.tileEngine,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WaterGameData(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('perspective: $perspective, ')
          ..write('boardSeed: $boardSeed, ')
          ..write('placementSerial: $placementSerial, ')
          ..write('showStationCards: $showStationCards, ')
          ..write('legacyRecoveryRequired: $legacyRecoveryRequired, ')
          ..write('tileEngine: $tileEngine')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    revision,
    perspective,
    boardSeed,
    placementSerial,
    showStationCards,
    legacyRecoveryRequired,
    tileEngine,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WaterGameData &&
          other.id == this.id &&
          other.revision == this.revision &&
          other.perspective == this.perspective &&
          other.boardSeed == this.boardSeed &&
          other.placementSerial == this.placementSerial &&
          other.showStationCards == this.showStationCards &&
          other.legacyRecoveryRequired == this.legacyRecoveryRequired &&
          other.tileEngine == this.tileEngine);
}

class WaterGameCompanion extends UpdateCompanion<WaterGameData> {
  final Value<int> id;
  final Value<int> revision;
  final Value<bool> perspective;
  final Value<int> boardSeed;
  final Value<int> placementSerial;
  final Value<bool> showStationCards;
  final Value<bool> legacyRecoveryRequired;
  final Value<String> tileEngine;
  const WaterGameCompanion({
    this.id = const Value.absent(),
    this.revision = const Value.absent(),
    this.perspective = const Value.absent(),
    this.boardSeed = const Value.absent(),
    this.placementSerial = const Value.absent(),
    this.showStationCards = const Value.absent(),
    this.legacyRecoveryRequired = const Value.absent(),
    this.tileEngine = const Value.absent(),
  });
  WaterGameCompanion.insert({
    this.id = const Value.absent(),
    this.revision = const Value.absent(),
    this.perspective = const Value.absent(),
    this.boardSeed = const Value.absent(),
    this.placementSerial = const Value.absent(),
    this.showStationCards = const Value.absent(),
    this.legacyRecoveryRequired = const Value.absent(),
    this.tileEngine = const Value.absent(),
  });
  static Insertable<WaterGameData> custom({
    Expression<int>? id,
    Expression<int>? revision,
    Expression<bool>? perspective,
    Expression<int>? boardSeed,
    Expression<int>? placementSerial,
    Expression<bool>? showStationCards,
    Expression<bool>? legacyRecoveryRequired,
    Expression<String>? tileEngine,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (revision != null) 'revision': revision,
      if (perspective != null) 'perspective': perspective,
      if (boardSeed != null) 'board_seed': boardSeed,
      if (placementSerial != null) 'placement_serial': placementSerial,
      if (showStationCards != null) 'show_station_cards': showStationCards,
      if (legacyRecoveryRequired != null)
        'legacy_recovery_required': legacyRecoveryRequired,
      if (tileEngine != null) 'tile_engine': tileEngine,
    });
  }

  WaterGameCompanion copyWith({
    Value<int>? id,
    Value<int>? revision,
    Value<bool>? perspective,
    Value<int>? boardSeed,
    Value<int>? placementSerial,
    Value<bool>? showStationCards,
    Value<bool>? legacyRecoveryRequired,
    Value<String>? tileEngine,
  }) {
    return WaterGameCompanion(
      id: id ?? this.id,
      revision: revision ?? this.revision,
      perspective: perspective ?? this.perspective,
      boardSeed: boardSeed ?? this.boardSeed,
      placementSerial: placementSerial ?? this.placementSerial,
      showStationCards: showStationCards ?? this.showStationCards,
      legacyRecoveryRequired:
          legacyRecoveryRequired ?? this.legacyRecoveryRequired,
      tileEngine: tileEngine ?? this.tileEngine,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    if (perspective.present) {
      map['perspective'] = Variable<bool>(perspective.value);
    }
    if (boardSeed.present) {
      map['board_seed'] = Variable<int>(boardSeed.value);
    }
    if (placementSerial.present) {
      map['placement_serial'] = Variable<int>(placementSerial.value);
    }
    if (showStationCards.present) {
      map['show_station_cards'] = Variable<bool>(showStationCards.value);
    }
    if (legacyRecoveryRequired.present) {
      map['legacy_recovery_required'] = Variable<bool>(
        legacyRecoveryRequired.value,
      );
    }
    if (tileEngine.present) {
      map['tile_engine'] = Variable<String>(tileEngine.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WaterGameCompanion(')
          ..write('id: $id, ')
          ..write('revision: $revision, ')
          ..write('perspective: $perspective, ')
          ..write('boardSeed: $boardSeed, ')
          ..write('placementSerial: $placementSerial, ')
          ..write('showStationCards: $showStationCards, ')
          ..write('legacyRecoveryRequired: $legacyRecoveryRequired, ')
          ..write('tileEngine: $tileEngine')
          ..write(')'))
        .toString();
  }
}

class $WaterMilestonesTable extends WaterMilestones
    with TableInfo<$WaterMilestonesTable, WaterMilestone> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WaterMilestonesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _columnMeta = const VerificationMeta('column');
  @override
  late final GeneratedColumn<int> column = GeneratedColumn<int>(
    'column',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowMeta = const VerificationMeta('row');
  @override
  late final GeneratedColumn<int> row = GeneratedColumn<int>(
    'row',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reachedMeta = const VerificationMeta(
    'reached',
  );
  @override
  late final GeneratedColumn<bool> reached = GeneratedColumn<bool>(
    'reached',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reached" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints:
        'NOT NULL DEFAULT 1 CHECK (size IN (1, 2, 3) AND "column" >= 0 AND "row" >= 0 AND "column" + size <= 16 AND "row" + size <= 16)',
    defaultValue: const CustomExpression('1'),
  );
  @override
  List<GeneratedColumn> get $columns => [key, column, row, reached, size];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'water_milestones';
  @override
  VerificationContext validateIntegrity(
    Insertable<WaterMilestone> instance, {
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
    if (data.containsKey('column')) {
      context.handle(
        _columnMeta,
        column.isAcceptableOrUnknown(data['column']!, _columnMeta),
      );
    } else if (isInserting) {
      context.missing(_columnMeta);
    }
    if (data.containsKey('row')) {
      context.handle(
        _rowMeta,
        row.isAcceptableOrUnknown(data['row']!, _rowMeta),
      );
    } else if (isInserting) {
      context.missing(_rowMeta);
    }
    if (data.containsKey('reached')) {
      context.handle(
        _reachedMeta,
        reached.isAcceptableOrUnknown(data['reached']!, _reachedMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {column, row},
  ];
  @override
  WaterMilestone map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WaterMilestone(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      column: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}column'],
      )!,
      row: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row'],
      )!,
      reached: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reached'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
    );
  }

  @override
  $WaterMilestonesTable createAlias(String alias) {
    return $WaterMilestonesTable(attachedDatabase, alias);
  }
}

class WaterMilestone extends DataClass implements Insertable<WaterMilestone> {
  final String key;
  final int column;
  final int row;
  final bool reached;
  final int size;
  const WaterMilestone({
    required this.key,
    required this.column,
    required this.row,
    required this.reached,
    required this.size,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['column'] = Variable<int>(column);
    map['row'] = Variable<int>(row);
    map['reached'] = Variable<bool>(reached);
    map['size'] = Variable<int>(size);
    return map;
  }

  WaterMilestonesCompanion toCompanion(bool nullToAbsent) {
    return WaterMilestonesCompanion(
      key: Value(key),
      column: Value(column),
      row: Value(row),
      reached: Value(reached),
      size: Value(size),
    );
  }

  factory WaterMilestone.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WaterMilestone(
      key: serializer.fromJson<String>(json['key']),
      column: serializer.fromJson<int>(json['column']),
      row: serializer.fromJson<int>(json['row']),
      reached: serializer.fromJson<bool>(json['reached']),
      size: serializer.fromJson<int>(json['size']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'column': serializer.toJson<int>(column),
      'row': serializer.toJson<int>(row),
      'reached': serializer.toJson<bool>(reached),
      'size': serializer.toJson<int>(size),
    };
  }

  WaterMilestone copyWith({
    String? key,
    int? column,
    int? row,
    bool? reached,
    int? size,
  }) => WaterMilestone(
    key: key ?? this.key,
    column: column ?? this.column,
    row: row ?? this.row,
    reached: reached ?? this.reached,
    size: size ?? this.size,
  );
  WaterMilestone copyWithCompanion(WaterMilestonesCompanion data) {
    return WaterMilestone(
      key: data.key.present ? data.key.value : this.key,
      column: data.column.present ? data.column.value : this.column,
      row: data.row.present ? data.row.value : this.row,
      reached: data.reached.present ? data.reached.value : this.reached,
      size: data.size.present ? data.size.value : this.size,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WaterMilestone(')
          ..write('key: $key, ')
          ..write('column: $column, ')
          ..write('row: $row, ')
          ..write('reached: $reached, ')
          ..write('size: $size')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, column, row, reached, size);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WaterMilestone &&
          other.key == this.key &&
          other.column == this.column &&
          other.row == this.row &&
          other.reached == this.reached &&
          other.size == this.size);
}

class WaterMilestonesCompanion extends UpdateCompanion<WaterMilestone> {
  final Value<String> key;
  final Value<int> column;
  final Value<int> row;
  final Value<bool> reached;
  final Value<int> size;
  final Value<int> rowid;
  const WaterMilestonesCompanion({
    this.key = const Value.absent(),
    this.column = const Value.absent(),
    this.row = const Value.absent(),
    this.reached = const Value.absent(),
    this.size = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WaterMilestonesCompanion.insert({
    required String key,
    required int column,
    required int row,
    this.reached = const Value.absent(),
    this.size = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       column = Value(column),
       row = Value(row);
  static Insertable<WaterMilestone> custom({
    Expression<String>? key,
    Expression<int>? column,
    Expression<int>? row,
    Expression<bool>? reached,
    Expression<int>? size,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (column != null) 'column': column,
      if (row != null) 'row': row,
      if (reached != null) 'reached': reached,
      if (size != null) 'size': size,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WaterMilestonesCompanion copyWith({
    Value<String>? key,
    Value<int>? column,
    Value<int>? row,
    Value<bool>? reached,
    Value<int>? size,
    Value<int>? rowid,
  }) {
    return WaterMilestonesCompanion(
      key: key ?? this.key,
      column: column ?? this.column,
      row: row ?? this.row,
      reached: reached ?? this.reached,
      size: size ?? this.size,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (column.present) {
      map['column'] = Variable<int>(column.value);
    }
    if (row.present) {
      map['row'] = Variable<int>(row.value);
    }
    if (reached.present) {
      map['reached'] = Variable<bool>(reached.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WaterMilestonesCompanion(')
          ..write('key: $key, ')
          ..write('column: $column, ')
          ..write('row: $row, ')
          ..write('reached: $reached, ')
          ..write('size: $size, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WaterRewardsTable extends WaterRewards
    with TableInfo<$WaterRewardsTable, WaterReward> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WaterRewardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shownMeta = const VerificationMeta('shown');
  @override
  late final GeneratedColumn<bool> shown = GeneratedColumn<bool>(
    'shown',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("shown" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [key, shown];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'water_rewards';
  @override
  VerificationContext validateIntegrity(
    Insertable<WaterReward> instance, {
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
    if (data.containsKey('shown')) {
      context.handle(
        _shownMeta,
        shown.isAcceptableOrUnknown(data['shown']!, _shownMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  WaterReward map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WaterReward(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      shown: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shown'],
      )!,
    );
  }

  @override
  $WaterRewardsTable createAlias(String alias) {
    return $WaterRewardsTable(attachedDatabase, alias);
  }
}

class WaterReward extends DataClass implements Insertable<WaterReward> {
  final String key;
  final bool shown;
  const WaterReward({required this.key, required this.shown});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['shown'] = Variable<bool>(shown);
    return map;
  }

  WaterRewardsCompanion toCompanion(bool nullToAbsent) {
    return WaterRewardsCompanion(key: Value(key), shown: Value(shown));
  }

  factory WaterReward.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WaterReward(
      key: serializer.fromJson<String>(json['key']),
      shown: serializer.fromJson<bool>(json['shown']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'shown': serializer.toJson<bool>(shown),
    };
  }

  WaterReward copyWith({String? key, bool? shown}) =>
      WaterReward(key: key ?? this.key, shown: shown ?? this.shown);
  WaterReward copyWithCompanion(WaterRewardsCompanion data) {
    return WaterReward(
      key: data.key.present ? data.key.value : this.key,
      shown: data.shown.present ? data.shown.value : this.shown,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WaterReward(')
          ..write('key: $key, ')
          ..write('shown: $shown')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, shown);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WaterReward &&
          other.key == this.key &&
          other.shown == this.shown);
}

class WaterRewardsCompanion extends UpdateCompanion<WaterReward> {
  final Value<String> key;
  final Value<bool> shown;
  final Value<int> rowid;
  const WaterRewardsCompanion({
    this.key = const Value.absent(),
    this.shown = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WaterRewardsCompanion.insert({
    required String key,
    this.shown = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key);
  static Insertable<WaterReward> custom({
    Expression<String>? key,
    Expression<bool>? shown,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (shown != null) 'shown': shown,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WaterRewardsCompanion copyWith({
    Value<String>? key,
    Value<bool>? shown,
    Value<int>? rowid,
  }) {
    return WaterRewardsCompanion(
      key: key ?? this.key,
      shown: shown ?? this.shown,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (shown.present) {
      map['shown'] = Variable<bool>(shown.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WaterRewardsCompanion(')
          ..write('key: $key, ')
          ..write('shown: $shown, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$HajnalDatabase extends GeneratedDatabase {
  _$HajnalDatabase(QueryExecutor e) : super(e);
  $HajnalDatabaseManager get managers => $HajnalDatabaseManager(this);
  late final $RecoveryPeriodsTable recoveryPeriods = $RecoveryPeriodsTable(
    this,
  );
  late final $ArtworkOverridesTable artworkOverrides = $ArtworkOverridesTable(
    this,
  );
  late final $LockSettingsTable lockSettings = $LockSettingsTable(this);
  late final $OnboardingProfilesTable onboardingProfiles =
      $OnboardingProfilesTable(this);
  late final $SponsorContactsTable sponsorContacts = $SponsorContactsTable(
    this,
  );
  late final $SponsorAvailabilityTable sponsorAvailability =
      $SponsorAvailabilityTable(this);
  late final $SponsorBackupContactsTable sponsorBackupContacts =
      $SponsorBackupContactsTable(this);
  late final $SponsorAppointmentsTable sponsorAppointments =
      $SponsorAppointmentsTable(this);
  late final $SponsorTopicsTable sponsorTopics = $SponsorTopicsTable(this);
  late final $OnboardingDraftsTable onboardingDrafts = $OnboardingDraftsTable(
    this,
  );
  late final $StyleSettingsTable styleSettings = $StyleSettingsTable(this);
  late final $SurvivalSessionsTable survivalSessions = $SurvivalSessionsTable(
    this,
  );
  late final $SurvivalNotesTable survivalNotes = $SurvivalNotesTable(this);
  late final $PracticeCardsTable practiceCards = $PracticeCardsTable(this);
  late final $DailyReflectionsTable dailyReflections = $DailyReflectionsTable(
    this,
  );
  late final $ReflectionPracticeAnswersTable reflectionPracticeAnswers =
      $ReflectionPracticeAnswersTable(this);
  late final $PracticeEntriesTable practiceEntries = $PracticeEntriesTable(
    this,
  );
  late final $MeetingsTable meetings = $MeetingsTable(this);
  late final $MeetingOccurrencesTable meetingOccurrences =
      $MeetingOccurrencesTable(this);
  late final $MeetingAttendancesTable meetingAttendances =
      $MeetingAttendancesTable(this);
  late final $MeetingMemoriesTable meetingMemories = $MeetingMemoriesTable(
    this,
  );
  late final $VoiceMemosTable voiceMemos = $VoiceMemosTable(this);
  late final $VoiceCleanupTable voiceCleanup = $VoiceCleanupTable(this);
  late final $WaterInventoryTable waterInventory = $WaterInventoryTable(this);
  late final $WaterTilesTable waterTiles = $WaterTilesTable(this);
  late final $WaterGameTable waterGame = $WaterGameTable(this);
  late final $WaterMilestonesTable waterMilestones = $WaterMilestonesTable(
    this,
  );
  late final $WaterRewardsTable waterRewards = $WaterRewardsTable(this);
  late final Index oneActivePeriod = Index(
    'one_active_period',
    'CREATE UNIQUE INDEX one_active_period ON recovery_periods ((1)) WHERE closed_at_utc IS NULL',
  );
  late final Index sponsorTopicList = Index(
    'sponsor_topic_list',
    'CREATE INDEX sponsor_topic_list ON sponsor_topics (discussed_at_utc, created_at_utc, id)',
  );
  late final Index sponsorTopicPeriod = Index(
    'sponsor_topic_period',
    'CREATE INDEX sponsor_topic_period ON sponsor_topics (discussed_period_id, discussed_at_utc)',
  );
  late final Index oneActivePractice = Index(
    'one_active_practice',
    'CREATE UNIQUE INDEX one_active_practice ON practice_cards (status) WHERE status = \'active\'',
  );
  late final Index reflectionPeriodDay = Index(
    'reflection_period_day',
    'CREATE UNIQUE INDEX reflection_period_day ON daily_reflections (period_id, local_date)',
  );
  late final Index practiceEntryDayCard = Index(
    'practice_entry_day_card',
    'CREATE UNIQUE INDEX practice_entry_day_card ON practice_entries (period_id, local_date, card_id)',
  );
  late final Index meetingStartDay = Index(
    'meeting_start_day',
    'CREATE INDEX meeting_start_day ON meetings (start_local_date)',
  );
  late final Index meetingOccurrenceDay = Index(
    'meeting_occurrence_day',
    'CREATE UNIQUE INDEX meeting_occurrence_day ON meeting_occurrences (meeting_id, local_date)',
  );
  late final Index meetingOccurrenceDate = Index(
    'meeting_occurrence_date',
    'CREATE INDEX meeting_occurrence_date ON meeting_occurrences (local_date)',
  );
  late final Index meetingMemoryOccurrence = Index(
    'meeting_memory_occurrence',
    'CREATE UNIQUE INDEX meeting_memory_occurrence ON meeting_memories (occurrence_id)',
  );
  late final Index voiceMeetingOrder = Index(
    'voice_meeting_order',
    'CREATE INDEX IF NOT EXISTS voice_meeting_order ON voice_memos (meeting_memory_id, created_at_utc, memo_id)',
  );
  late final Index voiceReflectionOrder = Index(
    'voice_reflection_order',
    'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos (reflection_id, created_at_utc, memo_id)',
  );
  late final Index voicePanicOrder = Index(
    'voice_panic_order',
    'CREATE INDEX IF NOT EXISTS voice_panic_order ON voice_memos (survival_note_id, created_at_utc, memo_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    recoveryPeriods,
    artworkOverrides,
    lockSettings,
    onboardingProfiles,
    sponsorContacts,
    sponsorAvailability,
    sponsorBackupContacts,
    sponsorAppointments,
    sponsorTopics,
    onboardingDrafts,
    styleSettings,
    survivalSessions,
    survivalNotes,
    practiceCards,
    dailyReflections,
    reflectionPracticeAnswers,
    practiceEntries,
    meetings,
    meetingOccurrences,
    meetingAttendances,
    meetingMemories,
    voiceMemos,
    voiceCleanup,
    waterInventory,
    waterTiles,
    waterGame,
    waterMilestones,
    waterRewards,
    oneActivePeriod,
    sponsorTopicList,
    sponsorTopicPeriod,
    oneActivePractice,
    reflectionPeriodDay,
    practiceEntryDayCard,
    meetingStartDay,
    meetingOccurrenceDay,
    meetingOccurrenceDate,
    meetingMemoryOccurrence,
    voiceMeetingOrder,
    voiceReflectionOrder,
    voicePanicOrder,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'daily_reflections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('reflection_practice_answers', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'meeting_occurrences',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('meeting_attendances', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'meeting_occurrences',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('meeting_memories', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'daily_reflections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('voice_memos', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'meeting_memories',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('voice_memos', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'survival_notes',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('voice_memos', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RecoveryPeriodsTableCreateCompanionBuilder =
    RecoveryPeriodsCompanion Function({
      Value<int> id,
      required String startLocalDate,
      required DateTime createdAtUtc,
      Value<DateTime?> closedAtUtc,
      Value<String?> name,
    });
typedef $$RecoveryPeriodsTableUpdateCompanionBuilder =
    RecoveryPeriodsCompanion Function({
      Value<int> id,
      Value<String> startLocalDate,
      Value<DateTime> createdAtUtc,
      Value<DateTime?> closedAtUtc,
      Value<String?> name,
    });

final class $$RecoveryPeriodsTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $RecoveryPeriodsTable,
          RecoveryPeriod
        > {
  $$RecoveryPeriodsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$SponsorTopicsTable, List<SponsorTopic>>
  _sponsorTopicsRefsTable(_$HajnalDatabase db) => MultiTypedResultKey.fromTable(
    db.sponsorTopics,
    aliasName: $_aliasNameGenerator(
      db.recoveryPeriods.id,
      db.sponsorTopics.discussedPeriodId,
    ),
  );

  $$SponsorTopicsTableProcessedTableManager get sponsorTopicsRefs {
    final manager = $$SponsorTopicsTableTableManager(
      $_db,
      $_db.sponsorTopics,
    ).filter((f) => f.discussedPeriodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_sponsorTopicsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SurvivalNotesTable, List<SurvivalNote>>
  _survivalNotesRefsTable(_$HajnalDatabase db) => MultiTypedResultKey.fromTable(
    db.survivalNotes,
    aliasName: $_aliasNameGenerator(
      db.recoveryPeriods.id,
      db.survivalNotes.periodId,
    ),
  );

  $$SurvivalNotesTableProcessedTableManager get survivalNotesRefs {
    final manager = $$SurvivalNotesTableTableManager(
      $_db,
      $_db.survivalNotes,
    ).filter((f) => f.periodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_survivalNotesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DailyReflectionsTable, List<DailyReflection>>
  _dailyReflectionsRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.dailyReflections,
        aliasName: $_aliasNameGenerator(
          db.recoveryPeriods.id,
          db.dailyReflections.periodId,
        ),
      );

  $$DailyReflectionsTableProcessedTableManager get dailyReflectionsRefs {
    final manager = $$DailyReflectionsTableTableManager(
      $_db,
      $_db.dailyReflections,
    ).filter((f) => f.periodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _dailyReflectionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PracticeEntriesTable, List<PracticeEntryData>>
  _practiceEntriesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.practiceEntries,
        aliasName: $_aliasNameGenerator(
          db.recoveryPeriods.id,
          db.practiceEntries.periodId,
        ),
      );

  $$PracticeEntriesTableProcessedTableManager get practiceEntriesRefs {
    final manager = $$PracticeEntriesTableTableManager(
      $_db,
      $_db.practiceEntries,
    ).filter((f) => f.periodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _practiceEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MeetingAttendancesTable, List<MeetingAttendance>>
  _meetingAttendancesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.meetingAttendances,
        aliasName: $_aliasNameGenerator(
          db.recoveryPeriods.id,
          db.meetingAttendances.periodId,
        ),
      );

  $$MeetingAttendancesTableProcessedTableManager get meetingAttendancesRefs {
    final manager = $$MeetingAttendancesTableTableManager(
      $_db,
      $_db.meetingAttendances,
    ).filter((f) => f.periodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _meetingAttendancesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MeetingMemoriesTable, List<MeetingMemory>>
  _meetingMemoriesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.meetingMemories,
        aliasName: $_aliasNameGenerator(
          db.recoveryPeriods.id,
          db.meetingMemories.periodId,
        ),
      );

  $$MeetingMemoriesTableProcessedTableManager get meetingMemoriesRefs {
    final manager = $$MeetingMemoriesTableTableManager(
      $_db,
      $_db.meetingMemories,
    ).filter((f) => f.periodId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _meetingMemoriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecoveryPeriodsTableFilterComposer
    extends Composer<_$HajnalDatabase, $RecoveryPeriodsTable> {
  $$RecoveryPeriodsTableFilterComposer({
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

  ColumnFilters<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime>
  get closedAtUtc => $composableBuilder(
    column: $table.closedAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> sponsorTopicsRefs(
    Expression<bool> Function($$SponsorTopicsTableFilterComposer f) f,
  ) {
    final $$SponsorTopicsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sponsorTopics,
      getReferencedColumn: (t) => t.discussedPeriodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SponsorTopicsTableFilterComposer(
            $db: $db,
            $table: $db.sponsorTopics,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> survivalNotesRefs(
    Expression<bool> Function($$SurvivalNotesTableFilterComposer f) f,
  ) {
    final $$SurvivalNotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.survivalNotes,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurvivalNotesTableFilterComposer(
            $db: $db,
            $table: $db.survivalNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> dailyReflectionsRefs(
    Expression<bool> Function($$DailyReflectionsTableFilterComposer f) f,
  ) {
    final $$DailyReflectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableFilterComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> practiceEntriesRefs(
    Expression<bool> Function($$PracticeEntriesTableFilterComposer f) f,
  ) {
    final $$PracticeEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.practiceEntries,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PracticeEntriesTableFilterComposer(
            $db: $db,
            $table: $db.practiceEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> meetingAttendancesRefs(
    Expression<bool> Function($$MeetingAttendancesTableFilterComposer f) f,
  ) {
    final $$MeetingAttendancesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingAttendances,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingAttendancesTableFilterComposer(
            $db: $db,
            $table: $db.meetingAttendances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> meetingMemoriesRefs(
    Expression<bool> Function($$MeetingMemoriesTableFilterComposer f) f,
  ) {
    final $$MeetingMemoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableFilterComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecoveryPeriodsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $RecoveryPeriodsTable> {
  $$RecoveryPeriodsTableOrderingComposer({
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

  ColumnOrderings<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get closedAtUtc => $composableBuilder(
    column: $table.closedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecoveryPeriodsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $RecoveryPeriodsTable> {
  $$RecoveryPeriodsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAtUtc =>
      $composableBuilder(
        column: $table.createdAtUtc,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get closedAtUtc =>
      $composableBuilder(
        column: $table.closedAtUtc,
        builder: (column) => column,
      );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  Expression<T> sponsorTopicsRefs<T extends Object>(
    Expression<T> Function($$SponsorTopicsTableAnnotationComposer a) f,
  ) {
    final $$SponsorTopicsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sponsorTopics,
      getReferencedColumn: (t) => t.discussedPeriodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SponsorTopicsTableAnnotationComposer(
            $db: $db,
            $table: $db.sponsorTopics,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> survivalNotesRefs<T extends Object>(
    Expression<T> Function($$SurvivalNotesTableAnnotationComposer a) f,
  ) {
    final $$SurvivalNotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.survivalNotes,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurvivalNotesTableAnnotationComposer(
            $db: $db,
            $table: $db.survivalNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> dailyReflectionsRefs<T extends Object>(
    Expression<T> Function($$DailyReflectionsTableAnnotationComposer a) f,
  ) {
    final $$DailyReflectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> practiceEntriesRefs<T extends Object>(
    Expression<T> Function($$PracticeEntriesTableAnnotationComposer a) f,
  ) {
    final $$PracticeEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.practiceEntries,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PracticeEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.practiceEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> meetingAttendancesRefs<T extends Object>(
    Expression<T> Function($$MeetingAttendancesTableAnnotationComposer a) f,
  ) {
    final $$MeetingAttendancesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.meetingAttendances,
          getReferencedColumn: (t) => t.periodId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MeetingAttendancesTableAnnotationComposer(
                $db: $db,
                $table: $db.meetingAttendances,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> meetingMemoriesRefs<T extends Object>(
    Expression<T> Function($$MeetingMemoriesTableAnnotationComposer a) f,
  ) {
    final $$MeetingMemoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.periodId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecoveryPeriodsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $RecoveryPeriodsTable,
          RecoveryPeriod,
          $$RecoveryPeriodsTableFilterComposer,
          $$RecoveryPeriodsTableOrderingComposer,
          $$RecoveryPeriodsTableAnnotationComposer,
          $$RecoveryPeriodsTableCreateCompanionBuilder,
          $$RecoveryPeriodsTableUpdateCompanionBuilder,
          (RecoveryPeriod, $$RecoveryPeriodsTableReferences),
          RecoveryPeriod,
          PrefetchHooks Function({
            bool sponsorTopicsRefs,
            bool survivalNotesRefs,
            bool dailyReflectionsRefs,
            bool practiceEntriesRefs,
            bool meetingAttendancesRefs,
            bool meetingMemoriesRefs,
          })
        > {
  $$RecoveryPeriodsTableTableManager(
    _$HajnalDatabase db,
    $RecoveryPeriodsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecoveryPeriodsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecoveryPeriodsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecoveryPeriodsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> startLocalDate = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<DateTime?> closedAtUtc = const Value.absent(),
                Value<String?> name = const Value.absent(),
              }) => RecoveryPeriodsCompanion(
                id: id,
                startLocalDate: startLocalDate,
                createdAtUtc: createdAtUtc,
                closedAtUtc: closedAtUtc,
                name: name,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String startLocalDate,
                required DateTime createdAtUtc,
                Value<DateTime?> closedAtUtc = const Value.absent(),
                Value<String?> name = const Value.absent(),
              }) => RecoveryPeriodsCompanion.insert(
                id: id,
                startLocalDate: startLocalDate,
                createdAtUtc: createdAtUtc,
                closedAtUtc: closedAtUtc,
                name: name,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecoveryPeriodsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sponsorTopicsRefs = false,
                survivalNotesRefs = false,
                dailyReflectionsRefs = false,
                practiceEntriesRefs = false,
                meetingAttendancesRefs = false,
                meetingMemoriesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (sponsorTopicsRefs) db.sponsorTopics,
                    if (survivalNotesRefs) db.survivalNotes,
                    if (dailyReflectionsRefs) db.dailyReflections,
                    if (practiceEntriesRefs) db.practiceEntries,
                    if (meetingAttendancesRefs) db.meetingAttendances,
                    if (meetingMemoriesRefs) db.meetingMemories,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (sponsorTopicsRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          SponsorTopic
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._sponsorTopicsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).sponsorTopicsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.discussedPeriodId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (survivalNotesRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          SurvivalNote
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._survivalNotesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).survivalNotesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.periodId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (dailyReflectionsRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          DailyReflection
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._dailyReflectionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).dailyReflectionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.periodId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (practiceEntriesRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          PracticeEntryData
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._practiceEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).practiceEntriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.periodId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (meetingAttendancesRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          MeetingAttendance
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._meetingAttendancesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).meetingAttendancesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.periodId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (meetingMemoriesRefs)
                        await $_getPrefetchedData<
                          RecoveryPeriod,
                          $RecoveryPeriodsTable,
                          MeetingMemory
                        >(
                          currentTable: table,
                          referencedTable: $$RecoveryPeriodsTableReferences
                              ._meetingMemoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecoveryPeriodsTableReferences(
                                db,
                                table,
                                p0,
                              ).meetingMemoriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.periodId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RecoveryPeriodsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $RecoveryPeriodsTable,
      RecoveryPeriod,
      $$RecoveryPeriodsTableFilterComposer,
      $$RecoveryPeriodsTableOrderingComposer,
      $$RecoveryPeriodsTableAnnotationComposer,
      $$RecoveryPeriodsTableCreateCompanionBuilder,
      $$RecoveryPeriodsTableUpdateCompanionBuilder,
      (RecoveryPeriod, $$RecoveryPeriodsTableReferences),
      RecoveryPeriod,
      PrefetchHooks Function({
        bool sponsorTopicsRefs,
        bool survivalNotesRefs,
        bool dailyReflectionsRefs,
        bool practiceEntriesRefs,
        bool meetingAttendancesRefs,
        bool meetingMemoriesRefs,
      })
    >;
typedef $$ArtworkOverridesTableCreateCompanionBuilder =
    ArtworkOverridesCompanion Function({
      required String role,
      required String filename,
      required String revision,
      Value<int> rowid,
    });
typedef $$ArtworkOverridesTableUpdateCompanionBuilder =
    ArtworkOverridesCompanion Function({
      Value<String> role,
      Value<String> filename,
      Value<String> revision,
      Value<int> rowid,
    });

class $$ArtworkOverridesTableFilterComposer
    extends Composer<_$HajnalDatabase, $ArtworkOverridesTable> {
  $$ArtworkOverridesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filename => $composableBuilder(
    column: $table.filename,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ArtworkOverridesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $ArtworkOverridesTable> {
  $$ArtworkOverridesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filename => $composableBuilder(
    column: $table.filename,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ArtworkOverridesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $ArtworkOverridesTable> {
  $$ArtworkOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get filename =>
      $composableBuilder(column: $table.filename, builder: (column) => column);

  GeneratedColumn<String> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);
}

class $$ArtworkOverridesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $ArtworkOverridesTable,
          ArtworkOverride,
          $$ArtworkOverridesTableFilterComposer,
          $$ArtworkOverridesTableOrderingComposer,
          $$ArtworkOverridesTableAnnotationComposer,
          $$ArtworkOverridesTableCreateCompanionBuilder,
          $$ArtworkOverridesTableUpdateCompanionBuilder,
          (
            ArtworkOverride,
            BaseReferences<
              _$HajnalDatabase,
              $ArtworkOverridesTable,
              ArtworkOverride
            >,
          ),
          ArtworkOverride,
          PrefetchHooks Function()
        > {
  $$ArtworkOverridesTableTableManager(
    _$HajnalDatabase db,
    $ArtworkOverridesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ArtworkOverridesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ArtworkOverridesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ArtworkOverridesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> role = const Value.absent(),
                Value<String> filename = const Value.absent(),
                Value<String> revision = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtworkOverridesCompanion(
                role: role,
                filename: filename,
                revision: revision,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String role,
                required String filename,
                required String revision,
                Value<int> rowid = const Value.absent(),
              }) => ArtworkOverridesCompanion.insert(
                role: role,
                filename: filename,
                revision: revision,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ArtworkOverridesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $ArtworkOverridesTable,
      ArtworkOverride,
      $$ArtworkOverridesTableFilterComposer,
      $$ArtworkOverridesTableOrderingComposer,
      $$ArtworkOverridesTableAnnotationComposer,
      $$ArtworkOverridesTableCreateCompanionBuilder,
      $$ArtworkOverridesTableUpdateCompanionBuilder,
      (
        ArtworkOverride,
        BaseReferences<
          _$HajnalDatabase,
          $ArtworkOverridesTable,
          ArtworkOverride
        >,
      ),
      ArtworkOverride,
      PrefetchHooks Function()
    >;
typedef $$LockSettingsTableCreateCompanionBuilder =
    LockSettingsCompanion Function({
      Value<int> id,
      required int mode,
      Value<String?> credentialSlot,
      Value<int> failedAttempts,
      Value<int> retryDeadline,
      Value<String> retryBoot,
    });
typedef $$LockSettingsTableUpdateCompanionBuilder =
    LockSettingsCompanion Function({
      Value<int> id,
      Value<int> mode,
      Value<String?> credentialSlot,
      Value<int> failedAttempts,
      Value<int> retryDeadline,
      Value<String> retryBoot,
    });

class $$LockSettingsTableFilterComposer
    extends Composer<_$HajnalDatabase, $LockSettingsTable> {
  $$LockSettingsTableFilterComposer({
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

  ColumnFilters<int> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get credentialSlot => $composableBuilder(
    column: $table.credentialSlot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get failedAttempts => $composableBuilder(
    column: $table.failedAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryDeadline => $composableBuilder(
    column: $table.retryDeadline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get retryBoot => $composableBuilder(
    column: $table.retryBoot,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LockSettingsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $LockSettingsTable> {
  $$LockSettingsTableOrderingComposer({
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

  ColumnOrderings<int> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get credentialSlot => $composableBuilder(
    column: $table.credentialSlot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get failedAttempts => $composableBuilder(
    column: $table.failedAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryDeadline => $composableBuilder(
    column: $table.retryDeadline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get retryBoot => $composableBuilder(
    column: $table.retryBoot,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LockSettingsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $LockSettingsTable> {
  $$LockSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get credentialSlot => $composableBuilder(
    column: $table.credentialSlot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get failedAttempts => $composableBuilder(
    column: $table.failedAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryDeadline => $composableBuilder(
    column: $table.retryDeadline,
    builder: (column) => column,
  );

  GeneratedColumn<String> get retryBoot =>
      $composableBuilder(column: $table.retryBoot, builder: (column) => column);
}

class $$LockSettingsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $LockSettingsTable,
          LockSetting,
          $$LockSettingsTableFilterComposer,
          $$LockSettingsTableOrderingComposer,
          $$LockSettingsTableAnnotationComposer,
          $$LockSettingsTableCreateCompanionBuilder,
          $$LockSettingsTableUpdateCompanionBuilder,
          (
            LockSetting,
            BaseReferences<_$HajnalDatabase, $LockSettingsTable, LockSetting>,
          ),
          LockSetting,
          PrefetchHooks Function()
        > {
  $$LockSettingsTableTableManager(_$HajnalDatabase db, $LockSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LockSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LockSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LockSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> mode = const Value.absent(),
                Value<String?> credentialSlot = const Value.absent(),
                Value<int> failedAttempts = const Value.absent(),
                Value<int> retryDeadline = const Value.absent(),
                Value<String> retryBoot = const Value.absent(),
              }) => LockSettingsCompanion(
                id: id,
                mode: mode,
                credentialSlot: credentialSlot,
                failedAttempts: failedAttempts,
                retryDeadline: retryDeadline,
                retryBoot: retryBoot,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int mode,
                Value<String?> credentialSlot = const Value.absent(),
                Value<int> failedAttempts = const Value.absent(),
                Value<int> retryDeadline = const Value.absent(),
                Value<String> retryBoot = const Value.absent(),
              }) => LockSettingsCompanion.insert(
                id: id,
                mode: mode,
                credentialSlot: credentialSlot,
                failedAttempts: failedAttempts,
                retryDeadline: retryDeadline,
                retryBoot: retryBoot,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LockSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $LockSettingsTable,
      LockSetting,
      $$LockSettingsTableFilterComposer,
      $$LockSettingsTableOrderingComposer,
      $$LockSettingsTableAnnotationComposer,
      $$LockSettingsTableCreateCompanionBuilder,
      $$LockSettingsTableUpdateCompanionBuilder,
      (
        LockSetting,
        BaseReferences<_$HajnalDatabase, $LockSettingsTable, LockSetting>,
      ),
      LockSetting,
      PrefetchHooks Function()
    >;
typedef $$OnboardingProfilesTableCreateCompanionBuilder =
    OnboardingProfilesCompanion Function({
      Value<int> id,
      Value<String> motivation,
      Value<int> modules,
      Value<bool> completed,
    });
typedef $$OnboardingProfilesTableUpdateCompanionBuilder =
    OnboardingProfilesCompanion Function({
      Value<int> id,
      Value<String> motivation,
      Value<int> modules,
      Value<bool> completed,
    });

class $$OnboardingProfilesTableFilterComposer
    extends Composer<_$HajnalDatabase, $OnboardingProfilesTable> {
  $$OnboardingProfilesTableFilterComposer({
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

  ColumnFilters<String> get motivation => $composableBuilder(
    column: $table.motivation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get modules => $composableBuilder(
    column: $table.modules,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OnboardingProfilesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $OnboardingProfilesTable> {
  $$OnboardingProfilesTableOrderingComposer({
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

  ColumnOrderings<String> get motivation => $composableBuilder(
    column: $table.motivation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get modules => $composableBuilder(
    column: $table.modules,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OnboardingProfilesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $OnboardingProfilesTable> {
  $$OnboardingProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get motivation => $composableBuilder(
    column: $table.motivation,
    builder: (column) => column,
  );

  GeneratedColumn<int> get modules =>
      $composableBuilder(column: $table.modules, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);
}

class $$OnboardingProfilesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $OnboardingProfilesTable,
          OnboardingProfile,
          $$OnboardingProfilesTableFilterComposer,
          $$OnboardingProfilesTableOrderingComposer,
          $$OnboardingProfilesTableAnnotationComposer,
          $$OnboardingProfilesTableCreateCompanionBuilder,
          $$OnboardingProfilesTableUpdateCompanionBuilder,
          (
            OnboardingProfile,
            BaseReferences<
              _$HajnalDatabase,
              $OnboardingProfilesTable,
              OnboardingProfile
            >,
          ),
          OnboardingProfile,
          PrefetchHooks Function()
        > {
  $$OnboardingProfilesTableTableManager(
    _$HajnalDatabase db,
    $OnboardingProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OnboardingProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OnboardingProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OnboardingProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> motivation = const Value.absent(),
                Value<int> modules = const Value.absent(),
                Value<bool> completed = const Value.absent(),
              }) => OnboardingProfilesCompanion(
                id: id,
                motivation: motivation,
                modules: modules,
                completed: completed,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> motivation = const Value.absent(),
                Value<int> modules = const Value.absent(),
                Value<bool> completed = const Value.absent(),
              }) => OnboardingProfilesCompanion.insert(
                id: id,
                motivation: motivation,
                modules: modules,
                completed: completed,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OnboardingProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $OnboardingProfilesTable,
      OnboardingProfile,
      $$OnboardingProfilesTableFilterComposer,
      $$OnboardingProfilesTableOrderingComposer,
      $$OnboardingProfilesTableAnnotationComposer,
      $$OnboardingProfilesTableCreateCompanionBuilder,
      $$OnboardingProfilesTableUpdateCompanionBuilder,
      (
        OnboardingProfile,
        BaseReferences<
          _$HajnalDatabase,
          $OnboardingProfilesTable,
          OnboardingProfile
        >,
      ),
      OnboardingProfile,
      PrefetchHooks Function()
    >;
typedef $$SponsorContactsTableCreateCompanionBuilder =
    SponsorContactsCompanion Function({
      Value<int> id,
      required String name,
      Value<String> phone,
      Value<String?> sinceLocalDate,
      Value<bool> anytime,
    });
typedef $$SponsorContactsTableUpdateCompanionBuilder =
    SponsorContactsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String> phone,
      Value<String?> sinceLocalDate,
      Value<bool> anytime,
    });

class $$SponsorContactsTableFilterComposer
    extends Composer<_$HajnalDatabase, $SponsorContactsTable> {
  $$SponsorContactsTableFilterComposer({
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

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sinceLocalDate => $composableBuilder(
    column: $table.sinceLocalDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get anytime => $composableBuilder(
    column: $table.anytime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SponsorContactsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SponsorContactsTable> {
  $$SponsorContactsTableOrderingComposer({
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

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sinceLocalDate => $composableBuilder(
    column: $table.sinceLocalDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get anytime => $composableBuilder(
    column: $table.anytime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SponsorContactsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SponsorContactsTable> {
  $$SponsorContactsTableAnnotationComposer({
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

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get sinceLocalDate => $composableBuilder(
    column: $table.sinceLocalDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get anytime =>
      $composableBuilder(column: $table.anytime, builder: (column) => column);
}

class $$SponsorContactsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SponsorContactsTable,
          SponsorContact,
          $$SponsorContactsTableFilterComposer,
          $$SponsorContactsTableOrderingComposer,
          $$SponsorContactsTableAnnotationComposer,
          $$SponsorContactsTableCreateCompanionBuilder,
          $$SponsorContactsTableUpdateCompanionBuilder,
          (
            SponsorContact,
            BaseReferences<
              _$HajnalDatabase,
              $SponsorContactsTable,
              SponsorContact
            >,
          ),
          SponsorContact,
          PrefetchHooks Function()
        > {
  $$SponsorContactsTableTableManager(
    _$HajnalDatabase db,
    $SponsorContactsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SponsorContactsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SponsorContactsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SponsorContactsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> phone = const Value.absent(),
                Value<String?> sinceLocalDate = const Value.absent(),
                Value<bool> anytime = const Value.absent(),
              }) => SponsorContactsCompanion(
                id: id,
                name: name,
                phone: phone,
                sinceLocalDate: sinceLocalDate,
                anytime: anytime,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> phone = const Value.absent(),
                Value<String?> sinceLocalDate = const Value.absent(),
                Value<bool> anytime = const Value.absent(),
              }) => SponsorContactsCompanion.insert(
                id: id,
                name: name,
                phone: phone,
                sinceLocalDate: sinceLocalDate,
                anytime: anytime,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SponsorContactsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SponsorContactsTable,
      SponsorContact,
      $$SponsorContactsTableFilterComposer,
      $$SponsorContactsTableOrderingComposer,
      $$SponsorContactsTableAnnotationComposer,
      $$SponsorContactsTableCreateCompanionBuilder,
      $$SponsorContactsTableUpdateCompanionBuilder,
      (
        SponsorContact,
        BaseReferences<_$HajnalDatabase, $SponsorContactsTable, SponsorContact>,
      ),
      SponsorContact,
      PrefetchHooks Function()
    >;
typedef $$SponsorAvailabilityTableCreateCompanionBuilder =
    SponsorAvailabilityCompanion Function({
      Value<int> weekday,
      required int startMinute,
      required int endMinute,
      Value<bool> enabled,
    });
typedef $$SponsorAvailabilityTableUpdateCompanionBuilder =
    SponsorAvailabilityCompanion Function({
      Value<int> weekday,
      Value<int> startMinute,
      Value<int> endMinute,
      Value<bool> enabled,
    });

class $$SponsorAvailabilityTableFilterComposer
    extends Composer<_$HajnalDatabase, $SponsorAvailabilityTable> {
  $$SponsorAvailabilityTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get weekday => $composableBuilder(
    column: $table.weekday,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SponsorAvailabilityTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SponsorAvailabilityTable> {
  $$SponsorAvailabilityTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get weekday => $composableBuilder(
    column: $table.weekday,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SponsorAvailabilityTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SponsorAvailabilityTable> {
  $$SponsorAvailabilityTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get weekday =>
      $composableBuilder(column: $table.weekday, builder: (column) => column);

  GeneratedColumn<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endMinute =>
      $composableBuilder(column: $table.endMinute, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);
}

class $$SponsorAvailabilityTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SponsorAvailabilityTable,
          SponsorAvailabilityData,
          $$SponsorAvailabilityTableFilterComposer,
          $$SponsorAvailabilityTableOrderingComposer,
          $$SponsorAvailabilityTableAnnotationComposer,
          $$SponsorAvailabilityTableCreateCompanionBuilder,
          $$SponsorAvailabilityTableUpdateCompanionBuilder,
          (
            SponsorAvailabilityData,
            BaseReferences<
              _$HajnalDatabase,
              $SponsorAvailabilityTable,
              SponsorAvailabilityData
            >,
          ),
          SponsorAvailabilityData,
          PrefetchHooks Function()
        > {
  $$SponsorAvailabilityTableTableManager(
    _$HajnalDatabase db,
    $SponsorAvailabilityTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SponsorAvailabilityTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SponsorAvailabilityTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SponsorAvailabilityTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> weekday = const Value.absent(),
                Value<int> startMinute = const Value.absent(),
                Value<int> endMinute = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
              }) => SponsorAvailabilityCompanion(
                weekday: weekday,
                startMinute: startMinute,
                endMinute: endMinute,
                enabled: enabled,
              ),
          createCompanionCallback:
              ({
                Value<int> weekday = const Value.absent(),
                required int startMinute,
                required int endMinute,
                Value<bool> enabled = const Value.absent(),
              }) => SponsorAvailabilityCompanion.insert(
                weekday: weekday,
                startMinute: startMinute,
                endMinute: endMinute,
                enabled: enabled,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SponsorAvailabilityTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SponsorAvailabilityTable,
      SponsorAvailabilityData,
      $$SponsorAvailabilityTableFilterComposer,
      $$SponsorAvailabilityTableOrderingComposer,
      $$SponsorAvailabilityTableAnnotationComposer,
      $$SponsorAvailabilityTableCreateCompanionBuilder,
      $$SponsorAvailabilityTableUpdateCompanionBuilder,
      (
        SponsorAvailabilityData,
        BaseReferences<
          _$HajnalDatabase,
          $SponsorAvailabilityTable,
          SponsorAvailabilityData
        >,
      ),
      SponsorAvailabilityData,
      PrefetchHooks Function()
    >;
typedef $$SponsorBackupContactsTableCreateCompanionBuilder =
    SponsorBackupContactsCompanion Function({
      Value<int> id,
      required String name,
      Value<String> phone,
    });
typedef $$SponsorBackupContactsTableUpdateCompanionBuilder =
    SponsorBackupContactsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String> phone,
    });

class $$SponsorBackupContactsTableFilterComposer
    extends Composer<_$HajnalDatabase, $SponsorBackupContactsTable> {
  $$SponsorBackupContactsTableFilterComposer({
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

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SponsorBackupContactsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SponsorBackupContactsTable> {
  $$SponsorBackupContactsTableOrderingComposer({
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

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SponsorBackupContactsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SponsorBackupContactsTable> {
  $$SponsorBackupContactsTableAnnotationComposer({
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

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);
}

class $$SponsorBackupContactsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SponsorBackupContactsTable,
          SponsorBackupContact,
          $$SponsorBackupContactsTableFilterComposer,
          $$SponsorBackupContactsTableOrderingComposer,
          $$SponsorBackupContactsTableAnnotationComposer,
          $$SponsorBackupContactsTableCreateCompanionBuilder,
          $$SponsorBackupContactsTableUpdateCompanionBuilder,
          (
            SponsorBackupContact,
            BaseReferences<
              _$HajnalDatabase,
              $SponsorBackupContactsTable,
              SponsorBackupContact
            >,
          ),
          SponsorBackupContact,
          PrefetchHooks Function()
        > {
  $$SponsorBackupContactsTableTableManager(
    _$HajnalDatabase db,
    $SponsorBackupContactsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SponsorBackupContactsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$SponsorBackupContactsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SponsorBackupContactsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> phone = const Value.absent(),
              }) => SponsorBackupContactsCompanion(
                id: id,
                name: name,
                phone: phone,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> phone = const Value.absent(),
              }) => SponsorBackupContactsCompanion.insert(
                id: id,
                name: name,
                phone: phone,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SponsorBackupContactsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SponsorBackupContactsTable,
      SponsorBackupContact,
      $$SponsorBackupContactsTableFilterComposer,
      $$SponsorBackupContactsTableOrderingComposer,
      $$SponsorBackupContactsTableAnnotationComposer,
      $$SponsorBackupContactsTableCreateCompanionBuilder,
      $$SponsorBackupContactsTableUpdateCompanionBuilder,
      (
        SponsorBackupContact,
        BaseReferences<
          _$HajnalDatabase,
          $SponsorBackupContactsTable,
          SponsorBackupContact
        >,
      ),
      SponsorBackupContact,
      PrefetchHooks Function()
    >;
typedef $$SponsorAppointmentsTableCreateCompanionBuilder =
    SponsorAppointmentsCompanion Function({
      Value<int> id,
      required String localDate,
      required int minute,
    });
typedef $$SponsorAppointmentsTableUpdateCompanionBuilder =
    SponsorAppointmentsCompanion Function({
      Value<int> id,
      Value<String> localDate,
      Value<int> minute,
    });

class $$SponsorAppointmentsTableFilterComposer
    extends Composer<_$HajnalDatabase, $SponsorAppointmentsTable> {
  $$SponsorAppointmentsTableFilterComposer({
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

  ColumnFilters<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SponsorAppointmentsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SponsorAppointmentsTable> {
  $$SponsorAppointmentsTableOrderingComposer({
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

  ColumnOrderings<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minute => $composableBuilder(
    column: $table.minute,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SponsorAppointmentsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SponsorAppointmentsTable> {
  $$SponsorAppointmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => column);
}

class $$SponsorAppointmentsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SponsorAppointmentsTable,
          SponsorAppointment,
          $$SponsorAppointmentsTableFilterComposer,
          $$SponsorAppointmentsTableOrderingComposer,
          $$SponsorAppointmentsTableAnnotationComposer,
          $$SponsorAppointmentsTableCreateCompanionBuilder,
          $$SponsorAppointmentsTableUpdateCompanionBuilder,
          (
            SponsorAppointment,
            BaseReferences<
              _$HajnalDatabase,
              $SponsorAppointmentsTable,
              SponsorAppointment
            >,
          ),
          SponsorAppointment,
          PrefetchHooks Function()
        > {
  $$SponsorAppointmentsTableTableManager(
    _$HajnalDatabase db,
    $SponsorAppointmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SponsorAppointmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SponsorAppointmentsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SponsorAppointmentsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> localDate = const Value.absent(),
                Value<int> minute = const Value.absent(),
              }) => SponsorAppointmentsCompanion(
                id: id,
                localDate: localDate,
                minute: minute,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String localDate,
                required int minute,
              }) => SponsorAppointmentsCompanion.insert(
                id: id,
                localDate: localDate,
                minute: minute,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SponsorAppointmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SponsorAppointmentsTable,
      SponsorAppointment,
      $$SponsorAppointmentsTableFilterComposer,
      $$SponsorAppointmentsTableOrderingComposer,
      $$SponsorAppointmentsTableAnnotationComposer,
      $$SponsorAppointmentsTableCreateCompanionBuilder,
      $$SponsorAppointmentsTableUpdateCompanionBuilder,
      (
        SponsorAppointment,
        BaseReferences<
          _$HajnalDatabase,
          $SponsorAppointmentsTable,
          SponsorAppointment
        >,
      ),
      SponsorAppointment,
      PrefetchHooks Function()
    >;
typedef $$SponsorTopicsTableCreateCompanionBuilder =
    SponsorTopicsCompanion Function({
      Value<int> id,
      required String title,
      Value<String> takeaway,
      Value<String?> takeawayDocument,
      required DateTime createdAtUtc,
      required DateTime updatedAtUtc,
      Value<DateTime?> discussedAtUtc,
      Value<int?> discussedPeriodId,
    });
typedef $$SponsorTopicsTableUpdateCompanionBuilder =
    SponsorTopicsCompanion Function({
      Value<int> id,
      Value<String> title,
      Value<String> takeaway,
      Value<String?> takeawayDocument,
      Value<DateTime> createdAtUtc,
      Value<DateTime> updatedAtUtc,
      Value<DateTime?> discussedAtUtc,
      Value<int?> discussedPeriodId,
    });

final class $$SponsorTopicsTableReferences
    extends
        BaseReferences<_$HajnalDatabase, $SponsorTopicsTable, SponsorTopic> {
  $$SponsorTopicsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecoveryPeriodsTable _discussedPeriodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(
          db.sponsorTopics.discussedPeriodId,
          db.recoveryPeriods.id,
        ),
      );

  $$RecoveryPeriodsTableProcessedTableManager? get discussedPeriodId {
    final $_column = $_itemColumn<int>('discussed_period_id');
    if ($_column == null) return null;
    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_discussedPeriodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SponsorTopicsTableFilterComposer
    extends Composer<_$HajnalDatabase, $SponsorTopicsTable> {
  $$SponsorTopicsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get takeaway => $composableBuilder(
    column: $table.takeaway,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get takeawayDocument => $composableBuilder(
    column: $table.takeawayDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime>
  get discussedAtUtc => $composableBuilder(
    column: $table.discussedAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$RecoveryPeriodsTableFilterComposer get discussedPeriodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.discussedPeriodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SponsorTopicsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SponsorTopicsTable> {
  $$SponsorTopicsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get takeaway => $composableBuilder(
    column: $table.takeaway,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get takeawayDocument => $composableBuilder(
    column: $table.takeawayDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get discussedAtUtc => $composableBuilder(
    column: $table.discussedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecoveryPeriodsTableOrderingComposer get discussedPeriodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.discussedPeriodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SponsorTopicsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SponsorTopicsTable> {
  $$SponsorTopicsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get takeaway =>
      $composableBuilder(column: $table.takeaway, builder: (column) => column);

  GeneratedColumn<String> get takeawayDocument => $composableBuilder(
    column: $table.takeawayDocument,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAtUtc =>
      $composableBuilder(
        column: $table.createdAtUtc,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAtUtc =>
      $composableBuilder(
        column: $table.updatedAtUtc,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get discussedAtUtc =>
      $composableBuilder(
        column: $table.discussedAtUtc,
        builder: (column) => column,
      );

  $$RecoveryPeriodsTableAnnotationComposer get discussedPeriodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.discussedPeriodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SponsorTopicsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SponsorTopicsTable,
          SponsorTopic,
          $$SponsorTopicsTableFilterComposer,
          $$SponsorTopicsTableOrderingComposer,
          $$SponsorTopicsTableAnnotationComposer,
          $$SponsorTopicsTableCreateCompanionBuilder,
          $$SponsorTopicsTableUpdateCompanionBuilder,
          (SponsorTopic, $$SponsorTopicsTableReferences),
          SponsorTopic,
          PrefetchHooks Function({bool discussedPeriodId})
        > {
  $$SponsorTopicsTableTableManager(
    _$HajnalDatabase db,
    $SponsorTopicsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SponsorTopicsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SponsorTopicsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SponsorTopicsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> takeaway = const Value.absent(),
                Value<String?> takeawayDocument = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<DateTime> updatedAtUtc = const Value.absent(),
                Value<DateTime?> discussedAtUtc = const Value.absent(),
                Value<int?> discussedPeriodId = const Value.absent(),
              }) => SponsorTopicsCompanion(
                id: id,
                title: title,
                takeaway: takeaway,
                takeawayDocument: takeawayDocument,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                discussedAtUtc: discussedAtUtc,
                discussedPeriodId: discussedPeriodId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String title,
                Value<String> takeaway = const Value.absent(),
                Value<String?> takeawayDocument = const Value.absent(),
                required DateTime createdAtUtc,
                required DateTime updatedAtUtc,
                Value<DateTime?> discussedAtUtc = const Value.absent(),
                Value<int?> discussedPeriodId = const Value.absent(),
              }) => SponsorTopicsCompanion.insert(
                id: id,
                title: title,
                takeaway: takeaway,
                takeawayDocument: takeawayDocument,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                discussedAtUtc: discussedAtUtc,
                discussedPeriodId: discussedPeriodId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SponsorTopicsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({discussedPeriodId = false}) {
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
                    if (discussedPeriodId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.discussedPeriodId,
                                referencedTable: $$SponsorTopicsTableReferences
                                    ._discussedPeriodIdTable(db),
                                referencedColumn: $$SponsorTopicsTableReferences
                                    ._discussedPeriodIdTable(db)
                                    .id,
                              )
                              as T;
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

typedef $$SponsorTopicsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SponsorTopicsTable,
      SponsorTopic,
      $$SponsorTopicsTableFilterComposer,
      $$SponsorTopicsTableOrderingComposer,
      $$SponsorTopicsTableAnnotationComposer,
      $$SponsorTopicsTableCreateCompanionBuilder,
      $$SponsorTopicsTableUpdateCompanionBuilder,
      (SponsorTopic, $$SponsorTopicsTableReferences),
      SponsorTopic,
      PrefetchHooks Function({bool discussedPeriodId})
    >;
typedef $$OnboardingDraftsTableCreateCompanionBuilder =
    OnboardingDraftsCompanion Function({
      Value<int> id,
      required String payload,
    });
typedef $$OnboardingDraftsTableUpdateCompanionBuilder =
    OnboardingDraftsCompanion Function({Value<int> id, Value<String> payload});

class $$OnboardingDraftsTableFilterComposer
    extends Composer<_$HajnalDatabase, $OnboardingDraftsTable> {
  $$OnboardingDraftsTableFilterComposer({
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

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OnboardingDraftsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $OnboardingDraftsTable> {
  $$OnboardingDraftsTableOrderingComposer({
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

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OnboardingDraftsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $OnboardingDraftsTable> {
  $$OnboardingDraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$OnboardingDraftsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $OnboardingDraftsTable,
          OnboardingDraft,
          $$OnboardingDraftsTableFilterComposer,
          $$OnboardingDraftsTableOrderingComposer,
          $$OnboardingDraftsTableAnnotationComposer,
          $$OnboardingDraftsTableCreateCompanionBuilder,
          $$OnboardingDraftsTableUpdateCompanionBuilder,
          (
            OnboardingDraft,
            BaseReferences<
              _$HajnalDatabase,
              $OnboardingDraftsTable,
              OnboardingDraft
            >,
          ),
          OnboardingDraft,
          PrefetchHooks Function()
        > {
  $$OnboardingDraftsTableTableManager(
    _$HajnalDatabase db,
    $OnboardingDraftsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OnboardingDraftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OnboardingDraftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OnboardingDraftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> payload = const Value.absent(),
              }) => OnboardingDraftsCompanion(id: id, payload: payload),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String payload,
              }) => OnboardingDraftsCompanion.insert(id: id, payload: payload),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OnboardingDraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $OnboardingDraftsTable,
      OnboardingDraft,
      $$OnboardingDraftsTableFilterComposer,
      $$OnboardingDraftsTableOrderingComposer,
      $$OnboardingDraftsTableAnnotationComposer,
      $$OnboardingDraftsTableCreateCompanionBuilder,
      $$OnboardingDraftsTableUpdateCompanionBuilder,
      (
        OnboardingDraft,
        BaseReferences<
          _$HajnalDatabase,
          $OnboardingDraftsTable,
          OnboardingDraft
        >,
      ),
      OnboardingDraft,
      PrefetchHooks Function()
    >;
typedef $$StyleSettingsTableCreateCompanionBuilder =
    StyleSettingsCompanion Function({
      Value<int> id,
      required int revision,
      required String payload,
    });
typedef $$StyleSettingsTableUpdateCompanionBuilder =
    StyleSettingsCompanion Function({
      Value<int> id,
      Value<int> revision,
      Value<String> payload,
    });

class $$StyleSettingsTableFilterComposer
    extends Composer<_$HajnalDatabase, $StyleSettingsTable> {
  $$StyleSettingsTableFilterComposer({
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

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StyleSettingsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $StyleSettingsTable> {
  $$StyleSettingsTableOrderingComposer({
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

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StyleSettingsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $StyleSettingsTable> {
  $$StyleSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$StyleSettingsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $StyleSettingsTable,
          StyleSetting,
          $$StyleSettingsTableFilterComposer,
          $$StyleSettingsTableOrderingComposer,
          $$StyleSettingsTableAnnotationComposer,
          $$StyleSettingsTableCreateCompanionBuilder,
          $$StyleSettingsTableUpdateCompanionBuilder,
          (
            StyleSetting,
            BaseReferences<_$HajnalDatabase, $StyleSettingsTable, StyleSetting>,
          ),
          StyleSetting,
          PrefetchHooks Function()
        > {
  $$StyleSettingsTableTableManager(
    _$HajnalDatabase db,
    $StyleSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StyleSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StyleSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StyleSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<String> payload = const Value.absent(),
              }) => StyleSettingsCompanion(
                id: id,
                revision: revision,
                payload: payload,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int revision,
                required String payload,
              }) => StyleSettingsCompanion.insert(
                id: id,
                revision: revision,
                payload: payload,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StyleSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $StyleSettingsTable,
      StyleSetting,
      $$StyleSettingsTableFilterComposer,
      $$StyleSettingsTableOrderingComposer,
      $$StyleSettingsTableAnnotationComposer,
      $$StyleSettingsTableCreateCompanionBuilder,
      $$StyleSettingsTableUpdateCompanionBuilder,
      (
        StyleSetting,
        BaseReferences<_$HajnalDatabase, $StyleSettingsTable, StyleSetting>,
      ),
      StyleSetting,
      PrefetchHooks Function()
    >;
typedef $$SurvivalSessionsTableCreateCompanionBuilder =
    SurvivalSessionsCompanion Function({
      Value<int> id,
      required String payload,
    });
typedef $$SurvivalSessionsTableUpdateCompanionBuilder =
    SurvivalSessionsCompanion Function({Value<int> id, Value<String> payload});

class $$SurvivalSessionsTableFilterComposer
    extends Composer<_$HajnalDatabase, $SurvivalSessionsTable> {
  $$SurvivalSessionsTableFilterComposer({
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

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SurvivalSessionsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SurvivalSessionsTable> {
  $$SurvivalSessionsTableOrderingComposer({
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

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SurvivalSessionsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SurvivalSessionsTable> {
  $$SurvivalSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$SurvivalSessionsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SurvivalSessionsTable,
          SurvivalSession,
          $$SurvivalSessionsTableFilterComposer,
          $$SurvivalSessionsTableOrderingComposer,
          $$SurvivalSessionsTableAnnotationComposer,
          $$SurvivalSessionsTableCreateCompanionBuilder,
          $$SurvivalSessionsTableUpdateCompanionBuilder,
          (
            SurvivalSession,
            BaseReferences<
              _$HajnalDatabase,
              $SurvivalSessionsTable,
              SurvivalSession
            >,
          ),
          SurvivalSession,
          PrefetchHooks Function()
        > {
  $$SurvivalSessionsTableTableManager(
    _$HajnalDatabase db,
    $SurvivalSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SurvivalSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SurvivalSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SurvivalSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> payload = const Value.absent(),
              }) => SurvivalSessionsCompanion(id: id, payload: payload),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String payload,
              }) => SurvivalSessionsCompanion.insert(id: id, payload: payload),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SurvivalSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SurvivalSessionsTable,
      SurvivalSession,
      $$SurvivalSessionsTableFilterComposer,
      $$SurvivalSessionsTableOrderingComposer,
      $$SurvivalSessionsTableAnnotationComposer,
      $$SurvivalSessionsTableCreateCompanionBuilder,
      $$SurvivalSessionsTableUpdateCompanionBuilder,
      (
        SurvivalSession,
        BaseReferences<
          _$HajnalDatabase,
          $SurvivalSessionsTable,
          SurvivalSession
        >,
      ),
      SurvivalSession,
      PrefetchHooks Function()
    >;
typedef $$SurvivalNotesTableCreateCompanionBuilder =
    SurvivalNotesCompanion Function({
      Value<int> id,
      required String body,
      Value<String?> bodyDocument,
      required DateTime createdAtUtc,
      Value<int?> periodId,
      Value<String?> title,
      Value<bool> published,
      Value<String?> localDate,
      Value<int> revision,
    });
typedef $$SurvivalNotesTableUpdateCompanionBuilder =
    SurvivalNotesCompanion Function({
      Value<int> id,
      Value<String> body,
      Value<String?> bodyDocument,
      Value<DateTime> createdAtUtc,
      Value<int?> periodId,
      Value<String?> title,
      Value<bool> published,
      Value<String?> localDate,
      Value<int> revision,
    });

final class $$SurvivalNotesTableReferences
    extends
        BaseReferences<_$HajnalDatabase, $SurvivalNotesTable, SurvivalNote> {
  $$SurvivalNotesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecoveryPeriodsTable _periodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(db.survivalNotes.periodId, db.recoveryPeriods.id),
      );

  $$RecoveryPeriodsTableProcessedTableManager? get periodId {
    final $_column = $_itemColumn<int>('period_id');
    if ($_column == null) return null;
    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_periodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$VoiceMemosTable, List<VoiceMemo>>
  _voiceMemosRefsTable(_$HajnalDatabase db) => MultiTypedResultKey.fromTable(
    db.voiceMemos,
    aliasName: $_aliasNameGenerator(
      db.survivalNotes.id,
      db.voiceMemos.survivalNoteId,
    ),
  );

  $$VoiceMemosTableProcessedTableManager get voiceMemosRefs {
    final manager = $$VoiceMemosTableTableManager(
      $_db,
      $_db.voiceMemos,
    ).filter((f) => f.survivalNoteId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_voiceMemosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SurvivalNotesTableFilterComposer
    extends Composer<_$HajnalDatabase, $SurvivalNotesTable> {
  $$SurvivalNotesTableFilterComposer({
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

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get published => $composableBuilder(
    column: $table.published,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  $$RecoveryPeriodsTableFilterComposer get periodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> voiceMemosRefs(
    Expression<bool> Function($$VoiceMemosTableFilterComposer f) f,
  ) {
    final $$VoiceMemosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.survivalNoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableFilterComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SurvivalNotesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $SurvivalNotesTable> {
  $$SurvivalNotesTableOrderingComposer({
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

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get published => $composableBuilder(
    column: $table.published,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecoveryPeriodsTableOrderingComposer get periodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SurvivalNotesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $SurvivalNotesTable> {
  $$SurvivalNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAtUtc =>
      $composableBuilder(
        column: $table.createdAtUtc,
        builder: (column) => column,
      );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get published =>
      $composableBuilder(column: $table.published, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  $$RecoveryPeriodsTableAnnotationComposer get periodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> voiceMemosRefs<T extends Object>(
    Expression<T> Function($$VoiceMemosTableAnnotationComposer a) f,
  ) {
    final $$VoiceMemosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.survivalNoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableAnnotationComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SurvivalNotesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $SurvivalNotesTable,
          SurvivalNote,
          $$SurvivalNotesTableFilterComposer,
          $$SurvivalNotesTableOrderingComposer,
          $$SurvivalNotesTableAnnotationComposer,
          $$SurvivalNotesTableCreateCompanionBuilder,
          $$SurvivalNotesTableUpdateCompanionBuilder,
          (SurvivalNote, $$SurvivalNotesTableReferences),
          SurvivalNote,
          PrefetchHooks Function({bool periodId, bool voiceMemosRefs})
        > {
  $$SurvivalNotesTableTableManager(
    _$HajnalDatabase db,
    $SurvivalNotesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SurvivalNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SurvivalNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SurvivalNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> bodyDocument = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<int?> periodId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<bool> published = const Value.absent(),
                Value<String?> localDate = const Value.absent(),
                Value<int> revision = const Value.absent(),
              }) => SurvivalNotesCompanion(
                id: id,
                body: body,
                bodyDocument: bodyDocument,
                createdAtUtc: createdAtUtc,
                periodId: periodId,
                title: title,
                published: published,
                localDate: localDate,
                revision: revision,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String body,
                Value<String?> bodyDocument = const Value.absent(),
                required DateTime createdAtUtc,
                Value<int?> periodId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<bool> published = const Value.absent(),
                Value<String?> localDate = const Value.absent(),
                Value<int> revision = const Value.absent(),
              }) => SurvivalNotesCompanion.insert(
                id: id,
                body: body,
                bodyDocument: bodyDocument,
                createdAtUtc: createdAtUtc,
                periodId: periodId,
                title: title,
                published: published,
                localDate: localDate,
                revision: revision,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SurvivalNotesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({periodId = false, voiceMemosRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (voiceMemosRefs) db.voiceMemos],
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
                    if (periodId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.periodId,
                                referencedTable: $$SurvivalNotesTableReferences
                                    ._periodIdTable(db),
                                referencedColumn: $$SurvivalNotesTableReferences
                                    ._periodIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (voiceMemosRefs)
                    await $_getPrefetchedData<
                      SurvivalNote,
                      $SurvivalNotesTable,
                      VoiceMemo
                    >(
                      currentTable: table,
                      referencedTable: $$SurvivalNotesTableReferences
                          ._voiceMemosRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SurvivalNotesTableReferences(
                            db,
                            table,
                            p0,
                          ).voiceMemosRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.survivalNoteId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SurvivalNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $SurvivalNotesTable,
      SurvivalNote,
      $$SurvivalNotesTableFilterComposer,
      $$SurvivalNotesTableOrderingComposer,
      $$SurvivalNotesTableAnnotationComposer,
      $$SurvivalNotesTableCreateCompanionBuilder,
      $$SurvivalNotesTableUpdateCompanionBuilder,
      (SurvivalNote, $$SurvivalNotesTableReferences),
      SurvivalNote,
      PrefetchHooks Function({bool periodId, bool voiceMemosRefs})
    >;
typedef $$PracticeCardsTableCreateCompanionBuilder =
    PracticeCardsCompanion Function({
      Value<int> id,
      required String cardText,
      Value<String?> title,
      Value<String?> promptKind,
      required String status,
      Value<String?> sourceReference,
      Value<String?> sourceName,
      Value<String?> sourceText,
      required DateTime createdAtUtc,
      required DateTime updatedAtUtc,
      Value<DateTime?> activatedAtUtc,
    });
typedef $$PracticeCardsTableUpdateCompanionBuilder =
    PracticeCardsCompanion Function({
      Value<int> id,
      Value<String> cardText,
      Value<String?> title,
      Value<String?> promptKind,
      Value<String> status,
      Value<String?> sourceReference,
      Value<String?> sourceName,
      Value<String?> sourceText,
      Value<DateTime> createdAtUtc,
      Value<DateTime> updatedAtUtc,
      Value<DateTime?> activatedAtUtc,
    });

class $$PracticeCardsTableFilterComposer
    extends Composer<_$HajnalDatabase, $PracticeCardsTable> {
  $$PracticeCardsTableFilterComposer({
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

  ColumnFilters<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get promptKind => $composableBuilder(
    column: $table.promptKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceReference => $composableBuilder(
    column: $table.sourceReference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceText => $composableBuilder(
    column: $table.sourceText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime>
  get activatedAtUtc => $composableBuilder(
    column: $table.activatedAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );
}

class $$PracticeCardsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $PracticeCardsTable> {
  $$PracticeCardsTableOrderingComposer({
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

  ColumnOrderings<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get promptKind => $composableBuilder(
    column: $table.promptKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceReference => $composableBuilder(
    column: $table.sourceReference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceText => $composableBuilder(
    column: $table.sourceText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get activatedAtUtc => $composableBuilder(
    column: $table.activatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PracticeCardsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $PracticeCardsTable> {
  $$PracticeCardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get cardText =>
      $composableBuilder(column: $table.cardText, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get promptKind => $composableBuilder(
    column: $table.promptKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get sourceReference => $composableBuilder(
    column: $table.sourceReference,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceText => $composableBuilder(
    column: $table.sourceText,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAtUtc =>
      $composableBuilder(
        column: $table.createdAtUtc,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAtUtc =>
      $composableBuilder(
        column: $table.updatedAtUtc,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get activatedAtUtc =>
      $composableBuilder(
        column: $table.activatedAtUtc,
        builder: (column) => column,
      );
}

class $$PracticeCardsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $PracticeCardsTable,
          PracticeCardData,
          $$PracticeCardsTableFilterComposer,
          $$PracticeCardsTableOrderingComposer,
          $$PracticeCardsTableAnnotationComposer,
          $$PracticeCardsTableCreateCompanionBuilder,
          $$PracticeCardsTableUpdateCompanionBuilder,
          (
            PracticeCardData,
            BaseReferences<
              _$HajnalDatabase,
              $PracticeCardsTable,
              PracticeCardData
            >,
          ),
          PracticeCardData,
          PrefetchHooks Function()
        > {
  $$PracticeCardsTableTableManager(
    _$HajnalDatabase db,
    $PracticeCardsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PracticeCardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PracticeCardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PracticeCardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> cardText = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> promptKind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> sourceReference = const Value.absent(),
                Value<String?> sourceName = const Value.absent(),
                Value<String?> sourceText = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<DateTime> updatedAtUtc = const Value.absent(),
                Value<DateTime?> activatedAtUtc = const Value.absent(),
              }) => PracticeCardsCompanion(
                id: id,
                cardText: cardText,
                title: title,
                promptKind: promptKind,
                status: status,
                sourceReference: sourceReference,
                sourceName: sourceName,
                sourceText: sourceText,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                activatedAtUtc: activatedAtUtc,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String cardText,
                Value<String?> title = const Value.absent(),
                Value<String?> promptKind = const Value.absent(),
                required String status,
                Value<String?> sourceReference = const Value.absent(),
                Value<String?> sourceName = const Value.absent(),
                Value<String?> sourceText = const Value.absent(),
                required DateTime createdAtUtc,
                required DateTime updatedAtUtc,
                Value<DateTime?> activatedAtUtc = const Value.absent(),
              }) => PracticeCardsCompanion.insert(
                id: id,
                cardText: cardText,
                title: title,
                promptKind: promptKind,
                status: status,
                sourceReference: sourceReference,
                sourceName: sourceName,
                sourceText: sourceText,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                activatedAtUtc: activatedAtUtc,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PracticeCardsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $PracticeCardsTable,
      PracticeCardData,
      $$PracticeCardsTableFilterComposer,
      $$PracticeCardsTableOrderingComposer,
      $$PracticeCardsTableAnnotationComposer,
      $$PracticeCardsTableCreateCompanionBuilder,
      $$PracticeCardsTableUpdateCompanionBuilder,
      (
        PracticeCardData,
        BaseReferences<_$HajnalDatabase, $PracticeCardsTable, PracticeCardData>,
      ),
      PracticeCardData,
      PrefetchHooks Function()
    >;
typedef $$DailyReflectionsTableCreateCompanionBuilder =
    DailyReflectionsCompanion Function({
      Value<int> id,
      required int periodId,
      required String localDate,
      Value<int?> mood,
      Value<String> prompt,
      Value<String> body,
      Value<String?> bodyDocument,
      Value<String?> noteDocument,
      Value<String?> practiceSnapshot,
      Value<String?> observation,
      Value<String> note,
      Value<bool> completed,
      Value<String?> title,
      Value<int?> practiceSelectedCardId,
    });
typedef $$DailyReflectionsTableUpdateCompanionBuilder =
    DailyReflectionsCompanion Function({
      Value<int> id,
      Value<int> periodId,
      Value<String> localDate,
      Value<int?> mood,
      Value<String> prompt,
      Value<String> body,
      Value<String?> bodyDocument,
      Value<String?> noteDocument,
      Value<String?> practiceSnapshot,
      Value<String?> observation,
      Value<String> note,
      Value<bool> completed,
      Value<String?> title,
      Value<int?> practiceSelectedCardId,
    });

final class $$DailyReflectionsTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $DailyReflectionsTable,
          DailyReflection
        > {
  $$DailyReflectionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecoveryPeriodsTable _periodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(
          db.dailyReflections.periodId,
          db.recoveryPeriods.id,
        ),
      );

  $$RecoveryPeriodsTableProcessedTableManager get periodId {
    final $_column = $_itemColumn<int>('period_id')!;

    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_periodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $ReflectionPracticeAnswersTable,
    List<ReflectionPracticeAnswerData>
  >
  _reflectionPracticeAnswersRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.reflectionPracticeAnswers,
        aliasName: $_aliasNameGenerator(
          db.dailyReflections.id,
          db.reflectionPracticeAnswers.reflectionId,
        ),
      );

  $$ReflectionPracticeAnswersTableProcessedTableManager
  get reflectionPracticeAnswersRefs {
    final manager = $$ReflectionPracticeAnswersTableTableManager(
      $_db,
      $_db.reflectionPracticeAnswers,
    ).filter((f) => f.reflectionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _reflectionPracticeAnswersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$VoiceMemosTable, List<VoiceMemo>>
  _voiceMemosRefsTable(_$HajnalDatabase db) => MultiTypedResultKey.fromTable(
    db.voiceMemos,
    aliasName: $_aliasNameGenerator(
      db.dailyReflections.id,
      db.voiceMemos.reflectionId,
    ),
  );

  $$VoiceMemosTableProcessedTableManager get voiceMemosRefs {
    final manager = $$VoiceMemosTableTableManager(
      $_db,
      $_db.voiceMemos,
    ).filter((f) => f.reflectionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_voiceMemosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DailyReflectionsTableFilterComposer
    extends Composer<_$HajnalDatabase, $DailyReflectionsTable> {
  $$DailyReflectionsTableFilterComposer({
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

  ColumnFilters<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get practiceSnapshot => $composableBuilder(
    column: $table.practiceSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get practiceSelectedCardId => $composableBuilder(
    column: $table.practiceSelectedCardId,
    builder: (column) => ColumnFilters(column),
  );

  $$RecoveryPeriodsTableFilterComposer get periodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> reflectionPracticeAnswersRefs(
    Expression<bool> Function($$ReflectionPracticeAnswersTableFilterComposer f)
    f,
  ) {
    final $$ReflectionPracticeAnswersTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.reflectionPracticeAnswers,
          getReferencedColumn: (t) => t.reflectionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReflectionPracticeAnswersTableFilterComposer(
                $db: $db,
                $table: $db.reflectionPracticeAnswers,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> voiceMemosRefs(
    Expression<bool> Function($$VoiceMemosTableFilterComposer f) f,
  ) {
    final $$VoiceMemosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.reflectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableFilterComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DailyReflectionsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $DailyReflectionsTable> {
  $$DailyReflectionsTableOrderingComposer({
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

  ColumnOrderings<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prompt => $composableBuilder(
    column: $table.prompt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get practiceSnapshot => $composableBuilder(
    column: $table.practiceSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get practiceSelectedCardId => $composableBuilder(
    column: $table.practiceSelectedCardId,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecoveryPeriodsTableOrderingComposer get periodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DailyReflectionsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $DailyReflectionsTable> {
  $$DailyReflectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<int> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<String> get prompt =>
      $composableBuilder(column: $table.prompt, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => column,
  );

  GeneratedColumn<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => column,
  );

  GeneratedColumn<String> get practiceSnapshot => $composableBuilder(
    column: $table.practiceSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get practiceSelectedCardId => $composableBuilder(
    column: $table.practiceSelectedCardId,
    builder: (column) => column,
  );

  $$RecoveryPeriodsTableAnnotationComposer get periodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> reflectionPracticeAnswersRefs<T extends Object>(
    Expression<T> Function($$ReflectionPracticeAnswersTableAnnotationComposer a)
    f,
  ) {
    final $$ReflectionPracticeAnswersTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.reflectionPracticeAnswers,
          getReferencedColumn: (t) => t.reflectionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReflectionPracticeAnswersTableAnnotationComposer(
                $db: $db,
                $table: $db.reflectionPracticeAnswers,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> voiceMemosRefs<T extends Object>(
    Expression<T> Function($$VoiceMemosTableAnnotationComposer a) f,
  ) {
    final $$VoiceMemosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.reflectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableAnnotationComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DailyReflectionsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $DailyReflectionsTable,
          DailyReflection,
          $$DailyReflectionsTableFilterComposer,
          $$DailyReflectionsTableOrderingComposer,
          $$DailyReflectionsTableAnnotationComposer,
          $$DailyReflectionsTableCreateCompanionBuilder,
          $$DailyReflectionsTableUpdateCompanionBuilder,
          (DailyReflection, $$DailyReflectionsTableReferences),
          DailyReflection,
          PrefetchHooks Function({
            bool periodId,
            bool reflectionPracticeAnswersRefs,
            bool voiceMemosRefs,
          })
        > {
  $$DailyReflectionsTableTableManager(
    _$HajnalDatabase db,
    $DailyReflectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyReflectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyReflectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyReflectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> periodId = const Value.absent(),
                Value<String> localDate = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<String> prompt = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> bodyDocument = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<String?> practiceSnapshot = const Value.absent(),
                Value<String?> observation = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int?> practiceSelectedCardId = const Value.absent(),
              }) => DailyReflectionsCompanion(
                id: id,
                periodId: periodId,
                localDate: localDate,
                mood: mood,
                prompt: prompt,
                body: body,
                bodyDocument: bodyDocument,
                noteDocument: noteDocument,
                practiceSnapshot: practiceSnapshot,
                observation: observation,
                note: note,
                completed: completed,
                title: title,
                practiceSelectedCardId: practiceSelectedCardId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int periodId,
                required String localDate,
                Value<int?> mood = const Value.absent(),
                Value<String> prompt = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> bodyDocument = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<String?> practiceSnapshot = const Value.absent(),
                Value<String?> observation = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<int?> practiceSelectedCardId = const Value.absent(),
              }) => DailyReflectionsCompanion.insert(
                id: id,
                periodId: periodId,
                localDate: localDate,
                mood: mood,
                prompt: prompt,
                body: body,
                bodyDocument: bodyDocument,
                noteDocument: noteDocument,
                practiceSnapshot: practiceSnapshot,
                observation: observation,
                note: note,
                completed: completed,
                title: title,
                practiceSelectedCardId: practiceSelectedCardId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DailyReflectionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                periodId = false,
                reflectionPracticeAnswersRefs = false,
                voiceMemosRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (reflectionPracticeAnswersRefs)
                      db.reflectionPracticeAnswers,
                    if (voiceMemosRefs) db.voiceMemos,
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
                        if (periodId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.periodId,
                                    referencedTable:
                                        $$DailyReflectionsTableReferences
                                            ._periodIdTable(db),
                                    referencedColumn:
                                        $$DailyReflectionsTableReferences
                                            ._periodIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (reflectionPracticeAnswersRefs)
                        await $_getPrefetchedData<
                          DailyReflection,
                          $DailyReflectionsTable,
                          ReflectionPracticeAnswerData
                        >(
                          currentTable: table,
                          referencedTable: $$DailyReflectionsTableReferences
                              ._reflectionPracticeAnswersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DailyReflectionsTableReferences(
                                db,
                                table,
                                p0,
                              ).reflectionPracticeAnswersRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.reflectionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (voiceMemosRefs)
                        await $_getPrefetchedData<
                          DailyReflection,
                          $DailyReflectionsTable,
                          VoiceMemo
                        >(
                          currentTable: table,
                          referencedTable: $$DailyReflectionsTableReferences
                              ._voiceMemosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DailyReflectionsTableReferences(
                                db,
                                table,
                                p0,
                              ).voiceMemosRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.reflectionId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$DailyReflectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $DailyReflectionsTable,
      DailyReflection,
      $$DailyReflectionsTableFilterComposer,
      $$DailyReflectionsTableOrderingComposer,
      $$DailyReflectionsTableAnnotationComposer,
      $$DailyReflectionsTableCreateCompanionBuilder,
      $$DailyReflectionsTableUpdateCompanionBuilder,
      (DailyReflection, $$DailyReflectionsTableReferences),
      DailyReflection,
      PrefetchHooks Function({
        bool periodId,
        bool reflectionPracticeAnswersRefs,
        bool voiceMemosRefs,
      })
    >;
typedef $$ReflectionPracticeAnswersTableCreateCompanionBuilder =
    ReflectionPracticeAnswersCompanion Function({
      required int reflectionId,
      required int cardId,
      Value<String?> title,
      required String cardText,
      Value<String?> observation,
      Value<String> note,
      Value<String?> noteDocument,
      Value<int> rowid,
    });
typedef $$ReflectionPracticeAnswersTableUpdateCompanionBuilder =
    ReflectionPracticeAnswersCompanion Function({
      Value<int> reflectionId,
      Value<int> cardId,
      Value<String?> title,
      Value<String> cardText,
      Value<String?> observation,
      Value<String> note,
      Value<String?> noteDocument,
      Value<int> rowid,
    });

final class $$ReflectionPracticeAnswersTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $ReflectionPracticeAnswersTable,
          ReflectionPracticeAnswerData
        > {
  $$ReflectionPracticeAnswersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $DailyReflectionsTable _reflectionIdTable(_$HajnalDatabase db) =>
      db.dailyReflections.createAlias(
        $_aliasNameGenerator(
          db.reflectionPracticeAnswers.reflectionId,
          db.dailyReflections.id,
        ),
      );

  $$DailyReflectionsTableProcessedTableManager get reflectionId {
    final $_column = $_itemColumn<int>('reflection_id')!;

    final manager = $$DailyReflectionsTableTableManager(
      $_db,
      $_db.dailyReflections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_reflectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReflectionPracticeAnswersTableFilterComposer
    extends Composer<_$HajnalDatabase, $ReflectionPracticeAnswersTable> {
  $$ReflectionPracticeAnswersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnFilters(column),
  );

  $$DailyReflectionsTableFilterComposer get reflectionId {
    final $$DailyReflectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableFilterComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReflectionPracticeAnswersTableOrderingComposer
    extends Composer<_$HajnalDatabase, $ReflectionPracticeAnswersTable> {
  $$ReflectionPracticeAnswersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnOrderings(column),
  );

  $$DailyReflectionsTableOrderingComposer get reflectionId {
    final $$DailyReflectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableOrderingComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReflectionPracticeAnswersTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $ReflectionPracticeAnswersTable> {
  $$ReflectionPracticeAnswersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get cardText =>
      $composableBuilder(column: $table.cardText, builder: (column) => column);

  GeneratedColumn<String> get observation => $composableBuilder(
    column: $table.observation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => column,
  );

  $$DailyReflectionsTableAnnotationComposer get reflectionId {
    final $$DailyReflectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReflectionPracticeAnswersTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $ReflectionPracticeAnswersTable,
          ReflectionPracticeAnswerData,
          $$ReflectionPracticeAnswersTableFilterComposer,
          $$ReflectionPracticeAnswersTableOrderingComposer,
          $$ReflectionPracticeAnswersTableAnnotationComposer,
          $$ReflectionPracticeAnswersTableCreateCompanionBuilder,
          $$ReflectionPracticeAnswersTableUpdateCompanionBuilder,
          (
            ReflectionPracticeAnswerData,
            $$ReflectionPracticeAnswersTableReferences,
          ),
          ReflectionPracticeAnswerData,
          PrefetchHooks Function({bool reflectionId})
        > {
  $$ReflectionPracticeAnswersTableTableManager(
    _$HajnalDatabase db,
    $ReflectionPracticeAnswersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReflectionPracticeAnswersTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ReflectionPracticeAnswersTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReflectionPracticeAnswersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> reflectionId = const Value.absent(),
                Value<int> cardId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String> cardText = const Value.absent(),
                Value<String?> observation = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReflectionPracticeAnswersCompanion(
                reflectionId: reflectionId,
                cardId: cardId,
                title: title,
                cardText: cardText,
                observation: observation,
                note: note,
                noteDocument: noteDocument,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int reflectionId,
                required int cardId,
                Value<String?> title = const Value.absent(),
                required String cardText,
                Value<String?> observation = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReflectionPracticeAnswersCompanion.insert(
                reflectionId: reflectionId,
                cardId: cardId,
                title: title,
                cardText: cardText,
                observation: observation,
                note: note,
                noteDocument: noteDocument,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ReflectionPracticeAnswersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({reflectionId = false}) {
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
                    if (reflectionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.reflectionId,
                                referencedTable:
                                    $$ReflectionPracticeAnswersTableReferences
                                        ._reflectionIdTable(db),
                                referencedColumn:
                                    $$ReflectionPracticeAnswersTableReferences
                                        ._reflectionIdTable(db)
                                        .id,
                              )
                              as T;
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

typedef $$ReflectionPracticeAnswersTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $ReflectionPracticeAnswersTable,
      ReflectionPracticeAnswerData,
      $$ReflectionPracticeAnswersTableFilterComposer,
      $$ReflectionPracticeAnswersTableOrderingComposer,
      $$ReflectionPracticeAnswersTableAnnotationComposer,
      $$ReflectionPracticeAnswersTableCreateCompanionBuilder,
      $$ReflectionPracticeAnswersTableUpdateCompanionBuilder,
      (
        ReflectionPracticeAnswerData,
        $$ReflectionPracticeAnswersTableReferences,
      ),
      ReflectionPracticeAnswerData,
      PrefetchHooks Function({bool reflectionId})
    >;
typedef $$PracticeEntriesTableCreateCompanionBuilder =
    PracticeEntriesCompanion Function({
      Value<int> id,
      required int periodId,
      required String localDate,
      Value<int?> cardId,
      Value<String?> cardTitle,
      required String cardText,
      Value<String?> answer,
      Value<String> note,
      Value<String?> noteDocument,
      Value<String?> title,
      Value<bool> completed,
    });
typedef $$PracticeEntriesTableUpdateCompanionBuilder =
    PracticeEntriesCompanion Function({
      Value<int> id,
      Value<int> periodId,
      Value<String> localDate,
      Value<int?> cardId,
      Value<String?> cardTitle,
      Value<String> cardText,
      Value<String?> answer,
      Value<String> note,
      Value<String?> noteDocument,
      Value<String?> title,
      Value<bool> completed,
    });

final class $$PracticeEntriesTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $PracticeEntriesTable,
          PracticeEntryData
        > {
  $$PracticeEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RecoveryPeriodsTable _periodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(
          db.practiceEntries.periodId,
          db.recoveryPeriods.id,
        ),
      );

  $$RecoveryPeriodsTableProcessedTableManager get periodId {
    final $_column = $_itemColumn<int>('period_id')!;

    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_periodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PracticeEntriesTableFilterComposer
    extends Composer<_$HajnalDatabase, $PracticeEntriesTable> {
  $$PracticeEntriesTableFilterComposer({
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

  ColumnFilters<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardTitle => $composableBuilder(
    column: $table.cardTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get answer => $composableBuilder(
    column: $table.answer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  $$RecoveryPeriodsTableFilterComposer get periodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PracticeEntriesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $PracticeEntriesTable> {
  $$PracticeEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cardId => $composableBuilder(
    column: $table.cardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardTitle => $composableBuilder(
    column: $table.cardTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardText => $composableBuilder(
    column: $table.cardText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get answer => $composableBuilder(
    column: $table.answer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecoveryPeriodsTableOrderingComposer get periodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PracticeEntriesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $PracticeEntriesTable> {
  $$PracticeEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<int> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<String> get cardTitle =>
      $composableBuilder(column: $table.cardTitle, builder: (column) => column);

  GeneratedColumn<String> get cardText =>
      $composableBuilder(column: $table.cardText, builder: (column) => column);

  GeneratedColumn<String> get answer =>
      $composableBuilder(column: $table.answer, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get noteDocument => $composableBuilder(
    column: $table.noteDocument,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  $$RecoveryPeriodsTableAnnotationComposer get periodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PracticeEntriesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $PracticeEntriesTable,
          PracticeEntryData,
          $$PracticeEntriesTableFilterComposer,
          $$PracticeEntriesTableOrderingComposer,
          $$PracticeEntriesTableAnnotationComposer,
          $$PracticeEntriesTableCreateCompanionBuilder,
          $$PracticeEntriesTableUpdateCompanionBuilder,
          (PracticeEntryData, $$PracticeEntriesTableReferences),
          PracticeEntryData,
          PrefetchHooks Function({bool periodId})
        > {
  $$PracticeEntriesTableTableManager(
    _$HajnalDatabase db,
    $PracticeEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PracticeEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PracticeEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PracticeEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> periodId = const Value.absent(),
                Value<String> localDate = const Value.absent(),
                Value<int?> cardId = const Value.absent(),
                Value<String?> cardTitle = const Value.absent(),
                Value<String> cardText = const Value.absent(),
                Value<String?> answer = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<bool> completed = const Value.absent(),
              }) => PracticeEntriesCompanion(
                id: id,
                periodId: periodId,
                localDate: localDate,
                cardId: cardId,
                cardTitle: cardTitle,
                cardText: cardText,
                answer: answer,
                note: note,
                noteDocument: noteDocument,
                title: title,
                completed: completed,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int periodId,
                required String localDate,
                Value<int?> cardId = const Value.absent(),
                Value<String?> cardTitle = const Value.absent(),
                required String cardText,
                Value<String?> answer = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String?> noteDocument = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<bool> completed = const Value.absent(),
              }) => PracticeEntriesCompanion.insert(
                id: id,
                periodId: periodId,
                localDate: localDate,
                cardId: cardId,
                cardTitle: cardTitle,
                cardText: cardText,
                answer: answer,
                note: note,
                noteDocument: noteDocument,
                title: title,
                completed: completed,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PracticeEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({periodId = false}) {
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
                    if (periodId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.periodId,
                                referencedTable:
                                    $$PracticeEntriesTableReferences
                                        ._periodIdTable(db),
                                referencedColumn:
                                    $$PracticeEntriesTableReferences
                                        ._periodIdTable(db)
                                        .id,
                              )
                              as T;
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

typedef $$PracticeEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $PracticeEntriesTable,
      PracticeEntryData,
      $$PracticeEntriesTableFilterComposer,
      $$PracticeEntriesTableOrderingComposer,
      $$PracticeEntriesTableAnnotationComposer,
      $$PracticeEntriesTableCreateCompanionBuilder,
      $$PracticeEntriesTableUpdateCompanionBuilder,
      (PracticeEntryData, $$PracticeEntriesTableReferences),
      PracticeEntryData,
      PrefetchHooks Function({bool periodId})
    >;
typedef $$MeetingsTableCreateCompanionBuilder =
    MeetingsCompanion Function({
      Value<int> id,
      required String name,
      required String startLocalDate,
      required int startMinute,
      required int endMinute,
      Value<String> weekdays,
      Value<bool> online,
      Value<String> location,
      Value<String> address,
      Value<String> link,
      Value<bool> closed,
    });
typedef $$MeetingsTableUpdateCompanionBuilder =
    MeetingsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String> startLocalDate,
      Value<int> startMinute,
      Value<int> endMinute,
      Value<String> weekdays,
      Value<bool> online,
      Value<String> location,
      Value<String> address,
      Value<String> link,
      Value<bool> closed,
    });

final class $$MeetingsTableReferences
    extends BaseReferences<_$HajnalDatabase, $MeetingsTable, Meeting> {
  $$MeetingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MeetingOccurrencesTable, List<MeetingOccurrence>>
  _meetingOccurrencesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.meetingOccurrences,
        aliasName: $_aliasNameGenerator(
          db.meetings.id,
          db.meetingOccurrences.meetingId,
        ),
      );

  $$MeetingOccurrencesTableProcessedTableManager get meetingOccurrencesRefs {
    final manager = $$MeetingOccurrencesTableTableManager(
      $_db,
      $_db.meetingOccurrences,
    ).filter((f) => f.meetingId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _meetingOccurrencesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MeetingsTableFilterComposer
    extends Composer<_$HajnalDatabase, $MeetingsTable> {
  $$MeetingsTableFilterComposer({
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

  ColumnFilters<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get online => $composableBuilder(
    column: $table.online,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get closed => $composableBuilder(
    column: $table.closed,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> meetingOccurrencesRefs(
    Expression<bool> Function($$MeetingOccurrencesTableFilterComposer f) f,
  ) {
    final $$MeetingOccurrencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingOccurrences,
      getReferencedColumn: (t) => t.meetingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingOccurrencesTableFilterComposer(
            $db: $db,
            $table: $db.meetingOccurrences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MeetingsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $MeetingsTable> {
  $$MeetingsTableOrderingComposer({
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

  ColumnOrderings<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get online => $composableBuilder(
    column: $table.online,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get closed => $composableBuilder(
    column: $table.closed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MeetingsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $MeetingsTable> {
  $$MeetingsTableAnnotationComposer({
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

  GeneratedColumn<String> get startLocalDate => $composableBuilder(
    column: $table.startLocalDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endMinute =>
      $composableBuilder(column: $table.endMinute, builder: (column) => column);

  GeneratedColumn<String> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<bool> get online =>
      $composableBuilder(column: $table.online, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<bool> get closed =>
      $composableBuilder(column: $table.closed, builder: (column) => column);

  Expression<T> meetingOccurrencesRefs<T extends Object>(
    Expression<T> Function($$MeetingOccurrencesTableAnnotationComposer a) f,
  ) {
    final $$MeetingOccurrencesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.meetingOccurrences,
          getReferencedColumn: (t) => t.meetingId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MeetingOccurrencesTableAnnotationComposer(
                $db: $db,
                $table: $db.meetingOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$MeetingsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $MeetingsTable,
          Meeting,
          $$MeetingsTableFilterComposer,
          $$MeetingsTableOrderingComposer,
          $$MeetingsTableAnnotationComposer,
          $$MeetingsTableCreateCompanionBuilder,
          $$MeetingsTableUpdateCompanionBuilder,
          (Meeting, $$MeetingsTableReferences),
          Meeting,
          PrefetchHooks Function({bool meetingOccurrencesRefs})
        > {
  $$MeetingsTableTableManager(_$HajnalDatabase db, $MeetingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MeetingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MeetingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MeetingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> startLocalDate = const Value.absent(),
                Value<int> startMinute = const Value.absent(),
                Value<int> endMinute = const Value.absent(),
                Value<String> weekdays = const Value.absent(),
                Value<bool> online = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<bool> closed = const Value.absent(),
              }) => MeetingsCompanion(
                id: id,
                name: name,
                startLocalDate: startLocalDate,
                startMinute: startMinute,
                endMinute: endMinute,
                weekdays: weekdays,
                online: online,
                location: location,
                address: address,
                link: link,
                closed: closed,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String startLocalDate,
                required int startMinute,
                required int endMinute,
                Value<String> weekdays = const Value.absent(),
                Value<bool> online = const Value.absent(),
                Value<String> location = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<bool> closed = const Value.absent(),
              }) => MeetingsCompanion.insert(
                id: id,
                name: name,
                startLocalDate: startLocalDate,
                startMinute: startMinute,
                endMinute: endMinute,
                weekdays: weekdays,
                online: online,
                location: location,
                address: address,
                link: link,
                closed: closed,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$MeetingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({meetingOccurrencesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (meetingOccurrencesRefs) db.meetingOccurrences,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (meetingOccurrencesRefs)
                    await $_getPrefetchedData<
                      Meeting,
                      $MeetingsTable,
                      MeetingOccurrence
                    >(
                      currentTable: table,
                      referencedTable: $$MeetingsTableReferences
                          ._meetingOccurrencesRefsTable(db),
                      managerFromTypedResult: (p0) => $$MeetingsTableReferences(
                        db,
                        table,
                        p0,
                      ).meetingOccurrencesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.meetingId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$MeetingsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $MeetingsTable,
      Meeting,
      $$MeetingsTableFilterComposer,
      $$MeetingsTableOrderingComposer,
      $$MeetingsTableAnnotationComposer,
      $$MeetingsTableCreateCompanionBuilder,
      $$MeetingsTableUpdateCompanionBuilder,
      (Meeting, $$MeetingsTableReferences),
      Meeting,
      PrefetchHooks Function({bool meetingOccurrencesRefs})
    >;
typedef $$MeetingOccurrencesTableCreateCompanionBuilder =
    MeetingOccurrencesCompanion Function({
      Value<int> id,
      required int meetingId,
      required String localDate,
      required int startMinute,
      required int endMinute,
    });
typedef $$MeetingOccurrencesTableUpdateCompanionBuilder =
    MeetingOccurrencesCompanion Function({
      Value<int> id,
      Value<int> meetingId,
      Value<String> localDate,
      Value<int> startMinute,
      Value<int> endMinute,
    });

final class $$MeetingOccurrencesTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $MeetingOccurrencesTable,
          MeetingOccurrence
        > {
  $$MeetingOccurrencesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $MeetingsTable _meetingIdTable(_$HajnalDatabase db) =>
      db.meetings.createAlias(
        $_aliasNameGenerator(db.meetingOccurrences.meetingId, db.meetings.id),
      );

  $$MeetingsTableProcessedTableManager get meetingId {
    final $_column = $_itemColumn<int>('meeting_id')!;

    final manager = $$MeetingsTableTableManager(
      $_db,
      $_db.meetings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_meetingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$MeetingAttendancesTable, List<MeetingAttendance>>
  _meetingAttendancesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.meetingAttendances,
        aliasName: $_aliasNameGenerator(
          db.meetingOccurrences.id,
          db.meetingAttendances.occurrenceId,
        ),
      );

  $$MeetingAttendancesTableProcessedTableManager get meetingAttendancesRefs {
    final manager = $$MeetingAttendancesTableTableManager(
      $_db,
      $_db.meetingAttendances,
    ).filter((f) => f.occurrenceId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _meetingAttendancesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MeetingMemoriesTable, List<MeetingMemory>>
  _meetingMemoriesRefsTable(_$HajnalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.meetingMemories,
        aliasName: $_aliasNameGenerator(
          db.meetingOccurrences.id,
          db.meetingMemories.occurrenceId,
        ),
      );

  $$MeetingMemoriesTableProcessedTableManager get meetingMemoriesRefs {
    final manager = $$MeetingMemoriesTableTableManager(
      $_db,
      $_db.meetingMemories,
    ).filter((f) => f.occurrenceId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _meetingMemoriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MeetingOccurrencesTableFilterComposer
    extends Composer<_$HajnalDatabase, $MeetingOccurrencesTable> {
  $$MeetingOccurrencesTableFilterComposer({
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

  ColumnFilters<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnFilters(column),
  );

  $$MeetingsTableFilterComposer get meetingId {
    final $$MeetingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingId,
      referencedTable: $db.meetings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingsTableFilterComposer(
            $db: $db,
            $table: $db.meetings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> meetingAttendancesRefs(
    Expression<bool> Function($$MeetingAttendancesTableFilterComposer f) f,
  ) {
    final $$MeetingAttendancesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingAttendances,
      getReferencedColumn: (t) => t.occurrenceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingAttendancesTableFilterComposer(
            $db: $db,
            $table: $db.meetingAttendances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> meetingMemoriesRefs(
    Expression<bool> Function($$MeetingMemoriesTableFilterComposer f) f,
  ) {
    final $$MeetingMemoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.occurrenceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableFilterComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MeetingOccurrencesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $MeetingOccurrencesTable> {
  $$MeetingOccurrencesTableOrderingComposer({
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

  ColumnOrderings<String> get localDate => $composableBuilder(
    column: $table.localDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMinute => $composableBuilder(
    column: $table.endMinute,
    builder: (column) => ColumnOrderings(column),
  );

  $$MeetingsTableOrderingComposer get meetingId {
    final $$MeetingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingId,
      referencedTable: $db.meetings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingsTableOrderingComposer(
            $db: $db,
            $table: $db.meetings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MeetingOccurrencesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $MeetingOccurrencesTable> {
  $$MeetingOccurrencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endMinute =>
      $composableBuilder(column: $table.endMinute, builder: (column) => column);

  $$MeetingsTableAnnotationComposer get meetingId {
    final $$MeetingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingId,
      referencedTable: $db.meetings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingsTableAnnotationComposer(
            $db: $db,
            $table: $db.meetings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> meetingAttendancesRefs<T extends Object>(
    Expression<T> Function($$MeetingAttendancesTableAnnotationComposer a) f,
  ) {
    final $$MeetingAttendancesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.meetingAttendances,
          getReferencedColumn: (t) => t.occurrenceId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MeetingAttendancesTableAnnotationComposer(
                $db: $db,
                $table: $db.meetingAttendances,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> meetingMemoriesRefs<T extends Object>(
    Expression<T> Function($$MeetingMemoriesTableAnnotationComposer a) f,
  ) {
    final $$MeetingMemoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.occurrenceId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MeetingOccurrencesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $MeetingOccurrencesTable,
          MeetingOccurrence,
          $$MeetingOccurrencesTableFilterComposer,
          $$MeetingOccurrencesTableOrderingComposer,
          $$MeetingOccurrencesTableAnnotationComposer,
          $$MeetingOccurrencesTableCreateCompanionBuilder,
          $$MeetingOccurrencesTableUpdateCompanionBuilder,
          (MeetingOccurrence, $$MeetingOccurrencesTableReferences),
          MeetingOccurrence,
          PrefetchHooks Function({
            bool meetingId,
            bool meetingAttendancesRefs,
            bool meetingMemoriesRefs,
          })
        > {
  $$MeetingOccurrencesTableTableManager(
    _$HajnalDatabase db,
    $MeetingOccurrencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MeetingOccurrencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MeetingOccurrencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MeetingOccurrencesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> meetingId = const Value.absent(),
                Value<String> localDate = const Value.absent(),
                Value<int> startMinute = const Value.absent(),
                Value<int> endMinute = const Value.absent(),
              }) => MeetingOccurrencesCompanion(
                id: id,
                meetingId: meetingId,
                localDate: localDate,
                startMinute: startMinute,
                endMinute: endMinute,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int meetingId,
                required String localDate,
                required int startMinute,
                required int endMinute,
              }) => MeetingOccurrencesCompanion.insert(
                id: id,
                meetingId: meetingId,
                localDate: localDate,
                startMinute: startMinute,
                endMinute: endMinute,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$MeetingOccurrencesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                meetingId = false,
                meetingAttendancesRefs = false,
                meetingMemoriesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (meetingAttendancesRefs) db.meetingAttendances,
                    if (meetingMemoriesRefs) db.meetingMemories,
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
                        if (meetingId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.meetingId,
                                    referencedTable:
                                        $$MeetingOccurrencesTableReferences
                                            ._meetingIdTable(db),
                                    referencedColumn:
                                        $$MeetingOccurrencesTableReferences
                                            ._meetingIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (meetingAttendancesRefs)
                        await $_getPrefetchedData<
                          MeetingOccurrence,
                          $MeetingOccurrencesTable,
                          MeetingAttendance
                        >(
                          currentTable: table,
                          referencedTable: $$MeetingOccurrencesTableReferences
                              ._meetingAttendancesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MeetingOccurrencesTableReferences(
                                db,
                                table,
                                p0,
                              ).meetingAttendancesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.occurrenceId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (meetingMemoriesRefs)
                        await $_getPrefetchedData<
                          MeetingOccurrence,
                          $MeetingOccurrencesTable,
                          MeetingMemory
                        >(
                          currentTable: table,
                          referencedTable: $$MeetingOccurrencesTableReferences
                              ._meetingMemoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MeetingOccurrencesTableReferences(
                                db,
                                table,
                                p0,
                              ).meetingMemoriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.occurrenceId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$MeetingOccurrencesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $MeetingOccurrencesTable,
      MeetingOccurrence,
      $$MeetingOccurrencesTableFilterComposer,
      $$MeetingOccurrencesTableOrderingComposer,
      $$MeetingOccurrencesTableAnnotationComposer,
      $$MeetingOccurrencesTableCreateCompanionBuilder,
      $$MeetingOccurrencesTableUpdateCompanionBuilder,
      (MeetingOccurrence, $$MeetingOccurrencesTableReferences),
      MeetingOccurrence,
      PrefetchHooks Function({
        bool meetingId,
        bool meetingAttendancesRefs,
        bool meetingMemoriesRefs,
      })
    >;
typedef $$MeetingAttendancesTableCreateCompanionBuilder =
    MeetingAttendancesCompanion Function({
      Value<int> occurrenceId,
      Value<int?> periodId,
    });
typedef $$MeetingAttendancesTableUpdateCompanionBuilder =
    MeetingAttendancesCompanion Function({
      Value<int> occurrenceId,
      Value<int?> periodId,
    });

final class $$MeetingAttendancesTableReferences
    extends
        BaseReferences<
          _$HajnalDatabase,
          $MeetingAttendancesTable,
          MeetingAttendance
        > {
  $$MeetingAttendancesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $MeetingOccurrencesTable _occurrenceIdTable(_$HajnalDatabase db) =>
      db.meetingOccurrences.createAlias(
        $_aliasNameGenerator(
          db.meetingAttendances.occurrenceId,
          db.meetingOccurrences.id,
        ),
      );

  $$MeetingOccurrencesTableProcessedTableManager get occurrenceId {
    final $_column = $_itemColumn<int>('occurrence_id')!;

    final manager = $$MeetingOccurrencesTableTableManager(
      $_db,
      $_db.meetingOccurrences,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_occurrenceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $RecoveryPeriodsTable _periodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(
          db.meetingAttendances.periodId,
          db.recoveryPeriods.id,
        ),
      );

  $$RecoveryPeriodsTableProcessedTableManager? get periodId {
    final $_column = $_itemColumn<int>('period_id');
    if ($_column == null) return null;
    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_periodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MeetingAttendancesTableFilterComposer
    extends Composer<_$HajnalDatabase, $MeetingAttendancesTable> {
  $$MeetingAttendancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MeetingOccurrencesTableFilterComposer get occurrenceId {
    final $$MeetingOccurrencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.occurrenceId,
      referencedTable: $db.meetingOccurrences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingOccurrencesTableFilterComposer(
            $db: $db,
            $table: $db.meetingOccurrences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecoveryPeriodsTableFilterComposer get periodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MeetingAttendancesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $MeetingAttendancesTable> {
  $$MeetingAttendancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MeetingOccurrencesTableOrderingComposer get occurrenceId {
    final $$MeetingOccurrencesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.occurrenceId,
      referencedTable: $db.meetingOccurrences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingOccurrencesTableOrderingComposer(
            $db: $db,
            $table: $db.meetingOccurrences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecoveryPeriodsTableOrderingComposer get periodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MeetingAttendancesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $MeetingAttendancesTable> {
  $$MeetingAttendancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MeetingOccurrencesTableAnnotationComposer get occurrenceId {
    final $$MeetingOccurrencesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.occurrenceId,
          referencedTable: $db.meetingOccurrences,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MeetingOccurrencesTableAnnotationComposer(
                $db: $db,
                $table: $db.meetingOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$RecoveryPeriodsTableAnnotationComposer get periodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MeetingAttendancesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $MeetingAttendancesTable,
          MeetingAttendance,
          $$MeetingAttendancesTableFilterComposer,
          $$MeetingAttendancesTableOrderingComposer,
          $$MeetingAttendancesTableAnnotationComposer,
          $$MeetingAttendancesTableCreateCompanionBuilder,
          $$MeetingAttendancesTableUpdateCompanionBuilder,
          (MeetingAttendance, $$MeetingAttendancesTableReferences),
          MeetingAttendance,
          PrefetchHooks Function({bool occurrenceId, bool periodId})
        > {
  $$MeetingAttendancesTableTableManager(
    _$HajnalDatabase db,
    $MeetingAttendancesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MeetingAttendancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MeetingAttendancesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MeetingAttendancesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> occurrenceId = const Value.absent(),
                Value<int?> periodId = const Value.absent(),
              }) => MeetingAttendancesCompanion(
                occurrenceId: occurrenceId,
                periodId: periodId,
              ),
          createCompanionCallback:
              ({
                Value<int> occurrenceId = const Value.absent(),
                Value<int?> periodId = const Value.absent(),
              }) => MeetingAttendancesCompanion.insert(
                occurrenceId: occurrenceId,
                periodId: periodId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$MeetingAttendancesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({occurrenceId = false, periodId = false}) {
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
                    if (occurrenceId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.occurrenceId,
                                referencedTable:
                                    $$MeetingAttendancesTableReferences
                                        ._occurrenceIdTable(db),
                                referencedColumn:
                                    $$MeetingAttendancesTableReferences
                                        ._occurrenceIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (periodId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.periodId,
                                referencedTable:
                                    $$MeetingAttendancesTableReferences
                                        ._periodIdTable(db),
                                referencedColumn:
                                    $$MeetingAttendancesTableReferences
                                        ._periodIdTable(db)
                                        .id,
                              )
                              as T;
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

typedef $$MeetingAttendancesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $MeetingAttendancesTable,
      MeetingAttendance,
      $$MeetingAttendancesTableFilterComposer,
      $$MeetingAttendancesTableOrderingComposer,
      $$MeetingAttendancesTableAnnotationComposer,
      $$MeetingAttendancesTableCreateCompanionBuilder,
      $$MeetingAttendancesTableUpdateCompanionBuilder,
      (MeetingAttendance, $$MeetingAttendancesTableReferences),
      MeetingAttendance,
      PrefetchHooks Function({bool occurrenceId, bool periodId})
    >;
typedef $$MeetingMemoriesTableCreateCompanionBuilder =
    MeetingMemoriesCompanion Function({
      Value<int> id,
      required int occurrenceId,
      Value<int?> periodId,
      Value<bool> periodResolved,
      Value<String> body,
      Value<String?> bodyDocument,
    });
typedef $$MeetingMemoriesTableUpdateCompanionBuilder =
    MeetingMemoriesCompanion Function({
      Value<int> id,
      Value<int> occurrenceId,
      Value<int?> periodId,
      Value<bool> periodResolved,
      Value<String> body,
      Value<String?> bodyDocument,
    });

final class $$MeetingMemoriesTableReferences
    extends
        BaseReferences<_$HajnalDatabase, $MeetingMemoriesTable, MeetingMemory> {
  $$MeetingMemoriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $MeetingOccurrencesTable _occurrenceIdTable(_$HajnalDatabase db) =>
      db.meetingOccurrences.createAlias(
        $_aliasNameGenerator(
          db.meetingMemories.occurrenceId,
          db.meetingOccurrences.id,
        ),
      );

  $$MeetingOccurrencesTableProcessedTableManager get occurrenceId {
    final $_column = $_itemColumn<int>('occurrence_id')!;

    final manager = $$MeetingOccurrencesTableTableManager(
      $_db,
      $_db.meetingOccurrences,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_occurrenceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $RecoveryPeriodsTable _periodIdTable(_$HajnalDatabase db) =>
      db.recoveryPeriods.createAlias(
        $_aliasNameGenerator(
          db.meetingMemories.periodId,
          db.recoveryPeriods.id,
        ),
      );

  $$RecoveryPeriodsTableProcessedTableManager? get periodId {
    final $_column = $_itemColumn<int>('period_id');
    if ($_column == null) return null;
    final manager = $$RecoveryPeriodsTableTableManager(
      $_db,
      $_db.recoveryPeriods,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_periodIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$VoiceMemosTable, List<VoiceMemo>>
  _voiceMemosRefsTable(_$HajnalDatabase db) => MultiTypedResultKey.fromTable(
    db.voiceMemos,
    aliasName: $_aliasNameGenerator(
      db.meetingMemories.id,
      db.voiceMemos.meetingMemoryId,
    ),
  );

  $$VoiceMemosTableProcessedTableManager get voiceMemosRefs {
    final manager = $$VoiceMemosTableTableManager(
      $_db,
      $_db.voiceMemos,
    ).filter((f) => f.meetingMemoryId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_voiceMemosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MeetingMemoriesTableFilterComposer
    extends Composer<_$HajnalDatabase, $MeetingMemoriesTable> {
  $$MeetingMemoriesTableFilterComposer({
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

  ColumnFilters<bool> get periodResolved => $composableBuilder(
    column: $table.periodResolved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnFilters(column),
  );

  $$MeetingOccurrencesTableFilterComposer get occurrenceId {
    final $$MeetingOccurrencesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.occurrenceId,
      referencedTable: $db.meetingOccurrences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingOccurrencesTableFilterComposer(
            $db: $db,
            $table: $db.meetingOccurrences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecoveryPeriodsTableFilterComposer get periodId {
    final $$RecoveryPeriodsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableFilterComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> voiceMemosRefs(
    Expression<bool> Function($$VoiceMemosTableFilterComposer f) f,
  ) {
    final $$VoiceMemosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.meetingMemoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableFilterComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MeetingMemoriesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $MeetingMemoriesTable> {
  $$MeetingMemoriesTableOrderingComposer({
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

  ColumnOrderings<bool> get periodResolved => $composableBuilder(
    column: $table.periodResolved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => ColumnOrderings(column),
  );

  $$MeetingOccurrencesTableOrderingComposer get occurrenceId {
    final $$MeetingOccurrencesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.occurrenceId,
      referencedTable: $db.meetingOccurrences,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingOccurrencesTableOrderingComposer(
            $db: $db,
            $table: $db.meetingOccurrences,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecoveryPeriodsTableOrderingComposer get periodId {
    final $$RecoveryPeriodsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableOrderingComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MeetingMemoriesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $MeetingMemoriesTable> {
  $$MeetingMemoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get periodResolved => $composableBuilder(
    column: $table.periodResolved,
    builder: (column) => column,
  );

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get bodyDocument => $composableBuilder(
    column: $table.bodyDocument,
    builder: (column) => column,
  );

  $$MeetingOccurrencesTableAnnotationComposer get occurrenceId {
    final $$MeetingOccurrencesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.occurrenceId,
          referencedTable: $db.meetingOccurrences,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MeetingOccurrencesTableAnnotationComposer(
                $db: $db,
                $table: $db.meetingOccurrences,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$RecoveryPeriodsTableAnnotationComposer get periodId {
    final $$RecoveryPeriodsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.periodId,
      referencedTable: $db.recoveryPeriods,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecoveryPeriodsTableAnnotationComposer(
            $db: $db,
            $table: $db.recoveryPeriods,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> voiceMemosRefs<T extends Object>(
    Expression<T> Function($$VoiceMemosTableAnnotationComposer a) f,
  ) {
    final $$VoiceMemosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.voiceMemos,
      getReferencedColumn: (t) => t.meetingMemoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VoiceMemosTableAnnotationComposer(
            $db: $db,
            $table: $db.voiceMemos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MeetingMemoriesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $MeetingMemoriesTable,
          MeetingMemory,
          $$MeetingMemoriesTableFilterComposer,
          $$MeetingMemoriesTableOrderingComposer,
          $$MeetingMemoriesTableAnnotationComposer,
          $$MeetingMemoriesTableCreateCompanionBuilder,
          $$MeetingMemoriesTableUpdateCompanionBuilder,
          (MeetingMemory, $$MeetingMemoriesTableReferences),
          MeetingMemory,
          PrefetchHooks Function({
            bool occurrenceId,
            bool periodId,
            bool voiceMemosRefs,
          })
        > {
  $$MeetingMemoriesTableTableManager(
    _$HajnalDatabase db,
    $MeetingMemoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MeetingMemoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MeetingMemoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MeetingMemoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> occurrenceId = const Value.absent(),
                Value<int?> periodId = const Value.absent(),
                Value<bool> periodResolved = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> bodyDocument = const Value.absent(),
              }) => MeetingMemoriesCompanion(
                id: id,
                occurrenceId: occurrenceId,
                periodId: periodId,
                periodResolved: periodResolved,
                body: body,
                bodyDocument: bodyDocument,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int occurrenceId,
                Value<int?> periodId = const Value.absent(),
                Value<bool> periodResolved = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> bodyDocument = const Value.absent(),
              }) => MeetingMemoriesCompanion.insert(
                id: id,
                occurrenceId: occurrenceId,
                periodId: periodId,
                periodResolved: periodResolved,
                body: body,
                bodyDocument: bodyDocument,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$MeetingMemoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                occurrenceId = false,
                periodId = false,
                voiceMemosRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [if (voiceMemosRefs) db.voiceMemos],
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
                        if (occurrenceId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.occurrenceId,
                                    referencedTable:
                                        $$MeetingMemoriesTableReferences
                                            ._occurrenceIdTable(db),
                                    referencedColumn:
                                        $$MeetingMemoriesTableReferences
                                            ._occurrenceIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (periodId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.periodId,
                                    referencedTable:
                                        $$MeetingMemoriesTableReferences
                                            ._periodIdTable(db),
                                    referencedColumn:
                                        $$MeetingMemoriesTableReferences
                                            ._periodIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (voiceMemosRefs)
                        await $_getPrefetchedData<
                          MeetingMemory,
                          $MeetingMemoriesTable,
                          VoiceMemo
                        >(
                          currentTable: table,
                          referencedTable: $$MeetingMemoriesTableReferences
                              ._voiceMemosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MeetingMemoriesTableReferences(
                                db,
                                table,
                                p0,
                              ).voiceMemosRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.meetingMemoryId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$MeetingMemoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $MeetingMemoriesTable,
      MeetingMemory,
      $$MeetingMemoriesTableFilterComposer,
      $$MeetingMemoriesTableOrderingComposer,
      $$MeetingMemoriesTableAnnotationComposer,
      $$MeetingMemoriesTableCreateCompanionBuilder,
      $$MeetingMemoriesTableUpdateCompanionBuilder,
      (MeetingMemory, $$MeetingMemoriesTableReferences),
      MeetingMemory,
      PrefetchHooks Function({
        bool occurrenceId,
        bool periodId,
        bool voiceMemosRefs,
      })
    >;
typedef $$VoiceMemosTableCreateCompanionBuilder =
    VoiceMemosCompanion Function({
      required String memoId,
      Value<int?> reflectionId,
      Value<int?> meetingMemoryId,
      required DateTime createdAtUtc,
      Value<int> durationMs,
      Value<int> byteLength,
      Value<String> state,
      Value<String?> displayTitle,
      Value<int?> survivalNoteId,
      Value<int> rowid,
    });
typedef $$VoiceMemosTableUpdateCompanionBuilder =
    VoiceMemosCompanion Function({
      Value<String> memoId,
      Value<int?> reflectionId,
      Value<int?> meetingMemoryId,
      Value<DateTime> createdAtUtc,
      Value<int> durationMs,
      Value<int> byteLength,
      Value<String> state,
      Value<String?> displayTitle,
      Value<int?> survivalNoteId,
      Value<int> rowid,
    });

final class $$VoiceMemosTableReferences
    extends BaseReferences<_$HajnalDatabase, $VoiceMemosTable, VoiceMemo> {
  $$VoiceMemosTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DailyReflectionsTable _reflectionIdTable(_$HajnalDatabase db) =>
      db.dailyReflections.createAlias(
        $_aliasNameGenerator(
          db.voiceMemos.reflectionId,
          db.dailyReflections.id,
        ),
      );

  $$DailyReflectionsTableProcessedTableManager? get reflectionId {
    final $_column = $_itemColumn<int>('reflection_id');
    if ($_column == null) return null;
    final manager = $$DailyReflectionsTableTableManager(
      $_db,
      $_db.dailyReflections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_reflectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $MeetingMemoriesTable _meetingMemoryIdTable(_$HajnalDatabase db) =>
      db.meetingMemories.createAlias(
        $_aliasNameGenerator(
          db.voiceMemos.meetingMemoryId,
          db.meetingMemories.id,
        ),
      );

  $$MeetingMemoriesTableProcessedTableManager? get meetingMemoryId {
    final $_column = $_itemColumn<int>('meeting_memory_id');
    if ($_column == null) return null;
    final manager = $$MeetingMemoriesTableTableManager(
      $_db,
      $_db.meetingMemories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_meetingMemoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SurvivalNotesTable _survivalNoteIdTable(_$HajnalDatabase db) =>
      db.survivalNotes.createAlias(
        $_aliasNameGenerator(db.voiceMemos.survivalNoteId, db.survivalNotes.id),
      );

  $$SurvivalNotesTableProcessedTableManager? get survivalNoteId {
    final $_column = $_itemColumn<int>('survival_note_id');
    if ($_column == null) return null;
    final manager = $$SurvivalNotesTableTableManager(
      $_db,
      $_db.survivalNotes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_survivalNoteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$VoiceMemosTableFilterComposer
    extends Composer<_$HajnalDatabase, $VoiceMemosTable> {
  $$VoiceMemosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get memoId => $composableBuilder(
    column: $table.memoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime>
  get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayTitle => $composableBuilder(
    column: $table.displayTitle,
    builder: (column) => ColumnFilters(column),
  );

  $$DailyReflectionsTableFilterComposer get reflectionId {
    final $$DailyReflectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableFilterComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MeetingMemoriesTableFilterComposer get meetingMemoryId {
    final $$MeetingMemoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingMemoryId,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableFilterComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SurvivalNotesTableFilterComposer get survivalNoteId {
    final $$SurvivalNotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.survivalNoteId,
      referencedTable: $db.survivalNotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurvivalNotesTableFilterComposer(
            $db: $db,
            $table: $db.survivalNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VoiceMemosTableOrderingComposer
    extends Composer<_$HajnalDatabase, $VoiceMemosTable> {
  $$VoiceMemosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get memoId => $composableBuilder(
    column: $table.memoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayTitle => $composableBuilder(
    column: $table.displayTitle,
    builder: (column) => ColumnOrderings(column),
  );

  $$DailyReflectionsTableOrderingComposer get reflectionId {
    final $$DailyReflectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableOrderingComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MeetingMemoriesTableOrderingComposer get meetingMemoryId {
    final $$MeetingMemoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingMemoryId,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableOrderingComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SurvivalNotesTableOrderingComposer get survivalNoteId {
    final $$SurvivalNotesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.survivalNoteId,
      referencedTable: $db.survivalNotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurvivalNotesTableOrderingComposer(
            $db: $db,
            $table: $db.survivalNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VoiceMemosTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $VoiceMemosTable> {
  $$VoiceMemosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get memoId =>
      $composableBuilder(column: $table.memoId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAtUtc =>
      $composableBuilder(
        column: $table.createdAtUtc,
        builder: (column) => column,
      );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get byteLength => $composableBuilder(
    column: $table.byteLength,
    builder: (column) => column,
  );

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get displayTitle => $composableBuilder(
    column: $table.displayTitle,
    builder: (column) => column,
  );

  $$DailyReflectionsTableAnnotationComposer get reflectionId {
    final $$DailyReflectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reflectionId,
      referencedTable: $db.dailyReflections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyReflectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.dailyReflections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MeetingMemoriesTableAnnotationComposer get meetingMemoryId {
    final $$MeetingMemoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.meetingMemoryId,
      referencedTable: $db.meetingMemories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MeetingMemoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.meetingMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SurvivalNotesTableAnnotationComposer get survivalNoteId {
    final $$SurvivalNotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.survivalNoteId,
      referencedTable: $db.survivalNotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SurvivalNotesTableAnnotationComposer(
            $db: $db,
            $table: $db.survivalNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VoiceMemosTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $VoiceMemosTable,
          VoiceMemo,
          $$VoiceMemosTableFilterComposer,
          $$VoiceMemosTableOrderingComposer,
          $$VoiceMemosTableAnnotationComposer,
          $$VoiceMemosTableCreateCompanionBuilder,
          $$VoiceMemosTableUpdateCompanionBuilder,
          (VoiceMemo, $$VoiceMemosTableReferences),
          VoiceMemo,
          PrefetchHooks Function({
            bool reflectionId,
            bool meetingMemoryId,
            bool survivalNoteId,
          })
        > {
  $$VoiceMemosTableTableManager(_$HajnalDatabase db, $VoiceMemosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VoiceMemosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VoiceMemosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VoiceMemosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> memoId = const Value.absent(),
                Value<int?> reflectionId = const Value.absent(),
                Value<int?> meetingMemoryId = const Value.absent(),
                Value<DateTime> createdAtUtc = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> byteLength = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String?> displayTitle = const Value.absent(),
                Value<int?> survivalNoteId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoiceMemosCompanion(
                memoId: memoId,
                reflectionId: reflectionId,
                meetingMemoryId: meetingMemoryId,
                createdAtUtc: createdAtUtc,
                durationMs: durationMs,
                byteLength: byteLength,
                state: state,
                displayTitle: displayTitle,
                survivalNoteId: survivalNoteId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String memoId,
                Value<int?> reflectionId = const Value.absent(),
                Value<int?> meetingMemoryId = const Value.absent(),
                required DateTime createdAtUtc,
                Value<int> durationMs = const Value.absent(),
                Value<int> byteLength = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String?> displayTitle = const Value.absent(),
                Value<int?> survivalNoteId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoiceMemosCompanion.insert(
                memoId: memoId,
                reflectionId: reflectionId,
                meetingMemoryId: meetingMemoryId,
                createdAtUtc: createdAtUtc,
                durationMs: durationMs,
                byteLength: byteLength,
                state: state,
                displayTitle: displayTitle,
                survivalNoteId: survivalNoteId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$VoiceMemosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                reflectionId = false,
                meetingMemoryId = false,
                survivalNoteId = false,
              }) {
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
                        if (reflectionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.reflectionId,
                                    referencedTable: $$VoiceMemosTableReferences
                                        ._reflectionIdTable(db),
                                    referencedColumn:
                                        $$VoiceMemosTableReferences
                                            ._reflectionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (meetingMemoryId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.meetingMemoryId,
                                    referencedTable: $$VoiceMemosTableReferences
                                        ._meetingMemoryIdTable(db),
                                    referencedColumn:
                                        $$VoiceMemosTableReferences
                                            ._meetingMemoryIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (survivalNoteId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.survivalNoteId,
                                    referencedTable: $$VoiceMemosTableReferences
                                        ._survivalNoteIdTable(db),
                                    referencedColumn:
                                        $$VoiceMemosTableReferences
                                            ._survivalNoteIdTable(db)
                                            .id,
                                  )
                                  as T;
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

typedef $$VoiceMemosTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $VoiceMemosTable,
      VoiceMemo,
      $$VoiceMemosTableFilterComposer,
      $$VoiceMemosTableOrderingComposer,
      $$VoiceMemosTableAnnotationComposer,
      $$VoiceMemosTableCreateCompanionBuilder,
      $$VoiceMemosTableUpdateCompanionBuilder,
      (VoiceMemo, $$VoiceMemosTableReferences),
      VoiceMemo,
      PrefetchHooks Function({
        bool reflectionId,
        bool meetingMemoryId,
        bool survivalNoteId,
      })
    >;
typedef $$VoiceCleanupTableCreateCompanionBuilder =
    VoiceCleanupCompanion Function({required String memoId, Value<int> rowid});
typedef $$VoiceCleanupTableUpdateCompanionBuilder =
    VoiceCleanupCompanion Function({Value<String> memoId, Value<int> rowid});

class $$VoiceCleanupTableFilterComposer
    extends Composer<_$HajnalDatabase, $VoiceCleanupTable> {
  $$VoiceCleanupTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get memoId => $composableBuilder(
    column: $table.memoId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VoiceCleanupTableOrderingComposer
    extends Composer<_$HajnalDatabase, $VoiceCleanupTable> {
  $$VoiceCleanupTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get memoId => $composableBuilder(
    column: $table.memoId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VoiceCleanupTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $VoiceCleanupTable> {
  $$VoiceCleanupTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get memoId =>
      $composableBuilder(column: $table.memoId, builder: (column) => column);
}

class $$VoiceCleanupTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $VoiceCleanupTable,
          VoiceCleanupData,
          $$VoiceCleanupTableFilterComposer,
          $$VoiceCleanupTableOrderingComposer,
          $$VoiceCleanupTableAnnotationComposer,
          $$VoiceCleanupTableCreateCompanionBuilder,
          $$VoiceCleanupTableUpdateCompanionBuilder,
          (
            VoiceCleanupData,
            BaseReferences<
              _$HajnalDatabase,
              $VoiceCleanupTable,
              VoiceCleanupData
            >,
          ),
          VoiceCleanupData,
          PrefetchHooks Function()
        > {
  $$VoiceCleanupTableTableManager(_$HajnalDatabase db, $VoiceCleanupTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VoiceCleanupTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VoiceCleanupTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VoiceCleanupTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> memoId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoiceCleanupCompanion(memoId: memoId, rowid: rowid),
          createCompanionCallback:
              ({
                required String memoId,
                Value<int> rowid = const Value.absent(),
              }) => VoiceCleanupCompanion.insert(memoId: memoId, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VoiceCleanupTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $VoiceCleanupTable,
      VoiceCleanupData,
      $$VoiceCleanupTableFilterComposer,
      $$VoiceCleanupTableOrderingComposer,
      $$VoiceCleanupTableAnnotationComposer,
      $$VoiceCleanupTableCreateCompanionBuilder,
      $$VoiceCleanupTableUpdateCompanionBuilder,
      (
        VoiceCleanupData,
        BaseReferences<_$HajnalDatabase, $VoiceCleanupTable, VoiceCleanupData>,
      ),
      VoiceCleanupData,
      PrefetchHooks Function()
    >;
typedef $$WaterInventoryTableCreateCompanionBuilder =
    WaterInventoryCompanion Function({
      required String type,
      Value<int> count,
      Value<int> rowid,
    });
typedef $$WaterInventoryTableUpdateCompanionBuilder =
    WaterInventoryCompanion Function({
      Value<String> type,
      Value<int> count,
      Value<int> rowid,
    });

class $$WaterInventoryTableFilterComposer
    extends Composer<_$HajnalDatabase, $WaterInventoryTable> {
  $$WaterInventoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WaterInventoryTableOrderingComposer
    extends Composer<_$HajnalDatabase, $WaterInventoryTable> {
  $$WaterInventoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WaterInventoryTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $WaterInventoryTable> {
  $$WaterInventoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);
}

class $$WaterInventoryTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $WaterInventoryTable,
          WaterInventoryData,
          $$WaterInventoryTableFilterComposer,
          $$WaterInventoryTableOrderingComposer,
          $$WaterInventoryTableAnnotationComposer,
          $$WaterInventoryTableCreateCompanionBuilder,
          $$WaterInventoryTableUpdateCompanionBuilder,
          (
            WaterInventoryData,
            BaseReferences<
              _$HajnalDatabase,
              $WaterInventoryTable,
              WaterInventoryData
            >,
          ),
          WaterInventoryData,
          PrefetchHooks Function()
        > {
  $$WaterInventoryTableTableManager(
    _$HajnalDatabase db,
    $WaterInventoryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WaterInventoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WaterInventoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WaterInventoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> type = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterInventoryCompanion(
                type: type,
                count: count,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String type,
                Value<int> count = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterInventoryCompanion.insert(
                type: type,
                count: count,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WaterInventoryTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $WaterInventoryTable,
      WaterInventoryData,
      $$WaterInventoryTableFilterComposer,
      $$WaterInventoryTableOrderingComposer,
      $$WaterInventoryTableAnnotationComposer,
      $$WaterInventoryTableCreateCompanionBuilder,
      $$WaterInventoryTableUpdateCompanionBuilder,
      (
        WaterInventoryData,
        BaseReferences<
          _$HajnalDatabase,
          $WaterInventoryTable,
          WaterInventoryData
        >,
      ),
      WaterInventoryData,
      PrefetchHooks Function()
    >;
typedef $$WaterTilesTableCreateCompanionBuilder =
    WaterTilesCompanion Function({
      required int column,
      required int row,
      required String type,
      required int turns,
      required String variantId,
      required int visualSeed,
      Value<int> artVersion,
      Value<int> rowid,
    });
typedef $$WaterTilesTableUpdateCompanionBuilder =
    WaterTilesCompanion Function({
      Value<int> column,
      Value<int> row,
      Value<String> type,
      Value<int> turns,
      Value<String> variantId,
      Value<int> visualSeed,
      Value<int> artVersion,
      Value<int> rowid,
    });

class $$WaterTilesTableFilterComposer
    extends Composer<_$HajnalDatabase, $WaterTilesTable> {
  $$WaterTilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get column => $composableBuilder(
    column: $table.column,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get row => $composableBuilder(
    column: $table.row,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get turns => $composableBuilder(
    column: $table.turns,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variantId => $composableBuilder(
    column: $table.variantId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get visualSeed => $composableBuilder(
    column: $table.visualSeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get artVersion => $composableBuilder(
    column: $table.artVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WaterTilesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $WaterTilesTable> {
  $$WaterTilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get column => $composableBuilder(
    column: $table.column,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get row => $composableBuilder(
    column: $table.row,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get turns => $composableBuilder(
    column: $table.turns,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variantId => $composableBuilder(
    column: $table.variantId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get visualSeed => $composableBuilder(
    column: $table.visualSeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get artVersion => $composableBuilder(
    column: $table.artVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WaterTilesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $WaterTilesTable> {
  $$WaterTilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get column =>
      $composableBuilder(column: $table.column, builder: (column) => column);

  GeneratedColumn<int> get row =>
      $composableBuilder(column: $table.row, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get turns =>
      $composableBuilder(column: $table.turns, builder: (column) => column);

  GeneratedColumn<String> get variantId =>
      $composableBuilder(column: $table.variantId, builder: (column) => column);

  GeneratedColumn<int> get visualSeed => $composableBuilder(
    column: $table.visualSeed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get artVersion => $composableBuilder(
    column: $table.artVersion,
    builder: (column) => column,
  );
}

class $$WaterTilesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $WaterTilesTable,
          WaterTile,
          $$WaterTilesTableFilterComposer,
          $$WaterTilesTableOrderingComposer,
          $$WaterTilesTableAnnotationComposer,
          $$WaterTilesTableCreateCompanionBuilder,
          $$WaterTilesTableUpdateCompanionBuilder,
          (
            WaterTile,
            BaseReferences<_$HajnalDatabase, $WaterTilesTable, WaterTile>,
          ),
          WaterTile,
          PrefetchHooks Function()
        > {
  $$WaterTilesTableTableManager(_$HajnalDatabase db, $WaterTilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WaterTilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WaterTilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WaterTilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> column = const Value.absent(),
                Value<int> row = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int> turns = const Value.absent(),
                Value<String> variantId = const Value.absent(),
                Value<int> visualSeed = const Value.absent(),
                Value<int> artVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterTilesCompanion(
                column: column,
                row: row,
                type: type,
                turns: turns,
                variantId: variantId,
                visualSeed: visualSeed,
                artVersion: artVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int column,
                required int row,
                required String type,
                required int turns,
                required String variantId,
                required int visualSeed,
                Value<int> artVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterTilesCompanion.insert(
                column: column,
                row: row,
                type: type,
                turns: turns,
                variantId: variantId,
                visualSeed: visualSeed,
                artVersion: artVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WaterTilesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $WaterTilesTable,
      WaterTile,
      $$WaterTilesTableFilterComposer,
      $$WaterTilesTableOrderingComposer,
      $$WaterTilesTableAnnotationComposer,
      $$WaterTilesTableCreateCompanionBuilder,
      $$WaterTilesTableUpdateCompanionBuilder,
      (
        WaterTile,
        BaseReferences<_$HajnalDatabase, $WaterTilesTable, WaterTile>,
      ),
      WaterTile,
      PrefetchHooks Function()
    >;
typedef $$WaterGameTableCreateCompanionBuilder =
    WaterGameCompanion Function({
      Value<int> id,
      Value<int> revision,
      Value<bool> perspective,
      Value<int> boardSeed,
      Value<int> placementSerial,
      Value<bool> showStationCards,
      Value<bool> legacyRecoveryRequired,
      Value<String> tileEngine,
    });
typedef $$WaterGameTableUpdateCompanionBuilder =
    WaterGameCompanion Function({
      Value<int> id,
      Value<int> revision,
      Value<bool> perspective,
      Value<int> boardSeed,
      Value<int> placementSerial,
      Value<bool> showStationCards,
      Value<bool> legacyRecoveryRequired,
      Value<String> tileEngine,
    });

class $$WaterGameTableFilterComposer
    extends Composer<_$HajnalDatabase, $WaterGameTable> {
  $$WaterGameTableFilterComposer({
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

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get perspective => $composableBuilder(
    column: $table.perspective,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get boardSeed => $composableBuilder(
    column: $table.boardSeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get placementSerial => $composableBuilder(
    column: $table.placementSerial,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showStationCards => $composableBuilder(
    column: $table.showStationCards,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get legacyRecoveryRequired => $composableBuilder(
    column: $table.legacyRecoveryRequired,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tileEngine => $composableBuilder(
    column: $table.tileEngine,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WaterGameTableOrderingComposer
    extends Composer<_$HajnalDatabase, $WaterGameTable> {
  $$WaterGameTableOrderingComposer({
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

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get perspective => $composableBuilder(
    column: $table.perspective,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get boardSeed => $composableBuilder(
    column: $table.boardSeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get placementSerial => $composableBuilder(
    column: $table.placementSerial,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showStationCards => $composableBuilder(
    column: $table.showStationCards,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get legacyRecoveryRequired => $composableBuilder(
    column: $table.legacyRecoveryRequired,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tileEngine => $composableBuilder(
    column: $table.tileEngine,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WaterGameTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $WaterGameTable> {
  $$WaterGameTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  GeneratedColumn<bool> get perspective => $composableBuilder(
    column: $table.perspective,
    builder: (column) => column,
  );

  GeneratedColumn<int> get boardSeed =>
      $composableBuilder(column: $table.boardSeed, builder: (column) => column);

  GeneratedColumn<int> get placementSerial => $composableBuilder(
    column: $table.placementSerial,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showStationCards => $composableBuilder(
    column: $table.showStationCards,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get legacyRecoveryRequired => $composableBuilder(
    column: $table.legacyRecoveryRequired,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tileEngine => $composableBuilder(
    column: $table.tileEngine,
    builder: (column) => column,
  );
}

class $$WaterGameTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $WaterGameTable,
          WaterGameData,
          $$WaterGameTableFilterComposer,
          $$WaterGameTableOrderingComposer,
          $$WaterGameTableAnnotationComposer,
          $$WaterGameTableCreateCompanionBuilder,
          $$WaterGameTableUpdateCompanionBuilder,
          (
            WaterGameData,
            BaseReferences<_$HajnalDatabase, $WaterGameTable, WaterGameData>,
          ),
          WaterGameData,
          PrefetchHooks Function()
        > {
  $$WaterGameTableTableManager(_$HajnalDatabase db, $WaterGameTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WaterGameTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WaterGameTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WaterGameTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<bool> perspective = const Value.absent(),
                Value<int> boardSeed = const Value.absent(),
                Value<int> placementSerial = const Value.absent(),
                Value<bool> showStationCards = const Value.absent(),
                Value<bool> legacyRecoveryRequired = const Value.absent(),
                Value<String> tileEngine = const Value.absent(),
              }) => WaterGameCompanion(
                id: id,
                revision: revision,
                perspective: perspective,
                boardSeed: boardSeed,
                placementSerial: placementSerial,
                showStationCards: showStationCards,
                legacyRecoveryRequired: legacyRecoveryRequired,
                tileEngine: tileEngine,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> revision = const Value.absent(),
                Value<bool> perspective = const Value.absent(),
                Value<int> boardSeed = const Value.absent(),
                Value<int> placementSerial = const Value.absent(),
                Value<bool> showStationCards = const Value.absent(),
                Value<bool> legacyRecoveryRequired = const Value.absent(),
                Value<String> tileEngine = const Value.absent(),
              }) => WaterGameCompanion.insert(
                id: id,
                revision: revision,
                perspective: perspective,
                boardSeed: boardSeed,
                placementSerial: placementSerial,
                showStationCards: showStationCards,
                legacyRecoveryRequired: legacyRecoveryRequired,
                tileEngine: tileEngine,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WaterGameTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $WaterGameTable,
      WaterGameData,
      $$WaterGameTableFilterComposer,
      $$WaterGameTableOrderingComposer,
      $$WaterGameTableAnnotationComposer,
      $$WaterGameTableCreateCompanionBuilder,
      $$WaterGameTableUpdateCompanionBuilder,
      (
        WaterGameData,
        BaseReferences<_$HajnalDatabase, $WaterGameTable, WaterGameData>,
      ),
      WaterGameData,
      PrefetchHooks Function()
    >;
typedef $$WaterMilestonesTableCreateCompanionBuilder =
    WaterMilestonesCompanion Function({
      required String key,
      required int column,
      required int row,
      Value<bool> reached,
      Value<int> size,
      Value<int> rowid,
    });
typedef $$WaterMilestonesTableUpdateCompanionBuilder =
    WaterMilestonesCompanion Function({
      Value<String> key,
      Value<int> column,
      Value<int> row,
      Value<bool> reached,
      Value<int> size,
      Value<int> rowid,
    });

class $$WaterMilestonesTableFilterComposer
    extends Composer<_$HajnalDatabase, $WaterMilestonesTable> {
  $$WaterMilestonesTableFilterComposer({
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

  ColumnFilters<int> get column => $composableBuilder(
    column: $table.column,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get row => $composableBuilder(
    column: $table.row,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reached => $composableBuilder(
    column: $table.reached,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WaterMilestonesTableOrderingComposer
    extends Composer<_$HajnalDatabase, $WaterMilestonesTable> {
  $$WaterMilestonesTableOrderingComposer({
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

  ColumnOrderings<int> get column => $composableBuilder(
    column: $table.column,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get row => $composableBuilder(
    column: $table.row,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reached => $composableBuilder(
    column: $table.reached,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WaterMilestonesTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $WaterMilestonesTable> {
  $$WaterMilestonesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<int> get column =>
      $composableBuilder(column: $table.column, builder: (column) => column);

  GeneratedColumn<int> get row =>
      $composableBuilder(column: $table.row, builder: (column) => column);

  GeneratedColumn<bool> get reached =>
      $composableBuilder(column: $table.reached, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);
}

class $$WaterMilestonesTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $WaterMilestonesTable,
          WaterMilestone,
          $$WaterMilestonesTableFilterComposer,
          $$WaterMilestonesTableOrderingComposer,
          $$WaterMilestonesTableAnnotationComposer,
          $$WaterMilestonesTableCreateCompanionBuilder,
          $$WaterMilestonesTableUpdateCompanionBuilder,
          (
            WaterMilestone,
            BaseReferences<
              _$HajnalDatabase,
              $WaterMilestonesTable,
              WaterMilestone
            >,
          ),
          WaterMilestone,
          PrefetchHooks Function()
        > {
  $$WaterMilestonesTableTableManager(
    _$HajnalDatabase db,
    $WaterMilestonesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WaterMilestonesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WaterMilestonesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WaterMilestonesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<int> column = const Value.absent(),
                Value<int> row = const Value.absent(),
                Value<bool> reached = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterMilestonesCompanion(
                key: key,
                column: column,
                row: row,
                reached: reached,
                size: size,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required int column,
                required int row,
                Value<bool> reached = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterMilestonesCompanion.insert(
                key: key,
                column: column,
                row: row,
                reached: reached,
                size: size,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WaterMilestonesTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $WaterMilestonesTable,
      WaterMilestone,
      $$WaterMilestonesTableFilterComposer,
      $$WaterMilestonesTableOrderingComposer,
      $$WaterMilestonesTableAnnotationComposer,
      $$WaterMilestonesTableCreateCompanionBuilder,
      $$WaterMilestonesTableUpdateCompanionBuilder,
      (
        WaterMilestone,
        BaseReferences<_$HajnalDatabase, $WaterMilestonesTable, WaterMilestone>,
      ),
      WaterMilestone,
      PrefetchHooks Function()
    >;
typedef $$WaterRewardsTableCreateCompanionBuilder =
    WaterRewardsCompanion Function({
      required String key,
      Value<bool> shown,
      Value<int> rowid,
    });
typedef $$WaterRewardsTableUpdateCompanionBuilder =
    WaterRewardsCompanion Function({
      Value<String> key,
      Value<bool> shown,
      Value<int> rowid,
    });

class $$WaterRewardsTableFilterComposer
    extends Composer<_$HajnalDatabase, $WaterRewardsTable> {
  $$WaterRewardsTableFilterComposer({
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

  ColumnFilters<bool> get shown => $composableBuilder(
    column: $table.shown,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WaterRewardsTableOrderingComposer
    extends Composer<_$HajnalDatabase, $WaterRewardsTable> {
  $$WaterRewardsTableOrderingComposer({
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

  ColumnOrderings<bool> get shown => $composableBuilder(
    column: $table.shown,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WaterRewardsTableAnnotationComposer
    extends Composer<_$HajnalDatabase, $WaterRewardsTable> {
  $$WaterRewardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<bool> get shown =>
      $composableBuilder(column: $table.shown, builder: (column) => column);
}

class $$WaterRewardsTableTableManager
    extends
        RootTableManager<
          _$HajnalDatabase,
          $WaterRewardsTable,
          WaterReward,
          $$WaterRewardsTableFilterComposer,
          $$WaterRewardsTableOrderingComposer,
          $$WaterRewardsTableAnnotationComposer,
          $$WaterRewardsTableCreateCompanionBuilder,
          $$WaterRewardsTableUpdateCompanionBuilder,
          (
            WaterReward,
            BaseReferences<_$HajnalDatabase, $WaterRewardsTable, WaterReward>,
          ),
          WaterReward,
          PrefetchHooks Function()
        > {
  $$WaterRewardsTableTableManager(_$HajnalDatabase db, $WaterRewardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WaterRewardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WaterRewardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WaterRewardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<bool> shown = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterRewardsCompanion(key: key, shown: shown, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                Value<bool> shown = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WaterRewardsCompanion.insert(
                key: key,
                shown: shown,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WaterRewardsTableProcessedTableManager =
    ProcessedTableManager<
      _$HajnalDatabase,
      $WaterRewardsTable,
      WaterReward,
      $$WaterRewardsTableFilterComposer,
      $$WaterRewardsTableOrderingComposer,
      $$WaterRewardsTableAnnotationComposer,
      $$WaterRewardsTableCreateCompanionBuilder,
      $$WaterRewardsTableUpdateCompanionBuilder,
      (
        WaterReward,
        BaseReferences<_$HajnalDatabase, $WaterRewardsTable, WaterReward>,
      ),
      WaterReward,
      PrefetchHooks Function()
    >;

class $HajnalDatabaseManager {
  final _$HajnalDatabase _db;
  $HajnalDatabaseManager(this._db);
  $$RecoveryPeriodsTableTableManager get recoveryPeriods =>
      $$RecoveryPeriodsTableTableManager(_db, _db.recoveryPeriods);
  $$ArtworkOverridesTableTableManager get artworkOverrides =>
      $$ArtworkOverridesTableTableManager(_db, _db.artworkOverrides);
  $$LockSettingsTableTableManager get lockSettings =>
      $$LockSettingsTableTableManager(_db, _db.lockSettings);
  $$OnboardingProfilesTableTableManager get onboardingProfiles =>
      $$OnboardingProfilesTableTableManager(_db, _db.onboardingProfiles);
  $$SponsorContactsTableTableManager get sponsorContacts =>
      $$SponsorContactsTableTableManager(_db, _db.sponsorContacts);
  $$SponsorAvailabilityTableTableManager get sponsorAvailability =>
      $$SponsorAvailabilityTableTableManager(_db, _db.sponsorAvailability);
  $$SponsorBackupContactsTableTableManager get sponsorBackupContacts =>
      $$SponsorBackupContactsTableTableManager(_db, _db.sponsorBackupContacts);
  $$SponsorAppointmentsTableTableManager get sponsorAppointments =>
      $$SponsorAppointmentsTableTableManager(_db, _db.sponsorAppointments);
  $$SponsorTopicsTableTableManager get sponsorTopics =>
      $$SponsorTopicsTableTableManager(_db, _db.sponsorTopics);
  $$OnboardingDraftsTableTableManager get onboardingDrafts =>
      $$OnboardingDraftsTableTableManager(_db, _db.onboardingDrafts);
  $$StyleSettingsTableTableManager get styleSettings =>
      $$StyleSettingsTableTableManager(_db, _db.styleSettings);
  $$SurvivalSessionsTableTableManager get survivalSessions =>
      $$SurvivalSessionsTableTableManager(_db, _db.survivalSessions);
  $$SurvivalNotesTableTableManager get survivalNotes =>
      $$SurvivalNotesTableTableManager(_db, _db.survivalNotes);
  $$PracticeCardsTableTableManager get practiceCards =>
      $$PracticeCardsTableTableManager(_db, _db.practiceCards);
  $$DailyReflectionsTableTableManager get dailyReflections =>
      $$DailyReflectionsTableTableManager(_db, _db.dailyReflections);
  $$ReflectionPracticeAnswersTableTableManager get reflectionPracticeAnswers =>
      $$ReflectionPracticeAnswersTableTableManager(
        _db,
        _db.reflectionPracticeAnswers,
      );
  $$PracticeEntriesTableTableManager get practiceEntries =>
      $$PracticeEntriesTableTableManager(_db, _db.practiceEntries);
  $$MeetingsTableTableManager get meetings =>
      $$MeetingsTableTableManager(_db, _db.meetings);
  $$MeetingOccurrencesTableTableManager get meetingOccurrences =>
      $$MeetingOccurrencesTableTableManager(_db, _db.meetingOccurrences);
  $$MeetingAttendancesTableTableManager get meetingAttendances =>
      $$MeetingAttendancesTableTableManager(_db, _db.meetingAttendances);
  $$MeetingMemoriesTableTableManager get meetingMemories =>
      $$MeetingMemoriesTableTableManager(_db, _db.meetingMemories);
  $$VoiceMemosTableTableManager get voiceMemos =>
      $$VoiceMemosTableTableManager(_db, _db.voiceMemos);
  $$VoiceCleanupTableTableManager get voiceCleanup =>
      $$VoiceCleanupTableTableManager(_db, _db.voiceCleanup);
  $$WaterInventoryTableTableManager get waterInventory =>
      $$WaterInventoryTableTableManager(_db, _db.waterInventory);
  $$WaterTilesTableTableManager get waterTiles =>
      $$WaterTilesTableTableManager(_db, _db.waterTiles);
  $$WaterGameTableTableManager get waterGame =>
      $$WaterGameTableTableManager(_db, _db.waterGame);
  $$WaterMilestonesTableTableManager get waterMilestones =>
      $$WaterMilestonesTableTableManager(_db, _db.waterMilestones);
  $$WaterRewardsTableTableManager get waterRewards =>
      $$WaterRewardsTableTableManager(_db, _db.waterRewards);
}
