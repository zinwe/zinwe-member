// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'schema.dart';

// ignore_for_file: type=lint
class $KvTable extends Kv with TableInfo<$KvTable, KvRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KvTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'kv';
  @override
  VerificationContext validateIntegrity(
    Insertable<KvRow> instance, {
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
  KvRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KvRow(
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
  $KvTable createAlias(String alias) {
    return $KvTable(attachedDatabase, alias);
  }
}

class KvRow extends DataClass implements Insertable<KvRow> {
  final String key;
  final String value;
  const KvRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  KvCompanion toCompanion(bool nullToAbsent) {
    return KvCompanion(key: Value(key), value: Value(value));
  }

  factory KvRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KvRow(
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

  KvRow copyWith({String? key, String? value}) =>
      KvRow(key: key ?? this.key, value: value ?? this.value);
  KvRow copyWithCompanion(KvCompanion data) {
    return KvRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KvRow(')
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
      (other is KvRow && other.key == this.key && other.value == this.value);
}

class KvCompanion extends UpdateCompanion<KvRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const KvCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KvCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<KvRow> custom({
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

  KvCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return KvCompanion(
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
    return (StringBuffer('KvCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ConversationsTable extends Conversations
    with TableInfo<$ConversationsTable, ConversationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConversationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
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
  static const VerificationMeta _convIdMeta = const VerificationMeta('convId');
  @override
  late final GeneratedColumn<int> convId = GeneratedColumn<int>(
    'conv_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _pictureJsonMeta = const VerificationMeta(
    'pictureJson',
  );
  @override
  late final GeneratedColumn<String> pictureJson = GeneratedColumn<String>(
    'picture_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unreadMeta = const VerificationMeta('unread');
  @override
  late final GeneratedColumn<int> unread = GeneratedColumn<int>(
    'unread',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _mutedMeta = const VerificationMeta('muted');
  @override
  late final GeneratedColumn<bool> muted = GeneratedColumn<bool>(
    'muted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("muted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastJsonMeta = const VerificationMeta(
    'lastJson',
  );
  @override
  late final GeneratedColumn<String> lastJson = GeneratedColumn<String>(
    'last_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heldAtMeta = const VerificationMeta('heldAt');
  @override
  late final GeneratedColumn<int> heldAt = GeneratedColumn<int>(
    'held_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heldEventIdMeta = const VerificationMeta(
    'heldEventId',
  );
  @override
  late final GeneratedColumn<int> heldEventId = GeneratedColumn<int>(
    'held_event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    kind,
    convId,
    title,
    pictureJson,
    unread,
    muted,
    pinned,
    lastJson,
    heldAt,
    heldEventId,
    active,
    json,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'conversations';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConversationRow> instance, {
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('conv_id')) {
      context.handle(
        _convIdMeta,
        convId.isAcceptableOrUnknown(data['conv_id']!, _convIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('picture_json')) {
      context.handle(
        _pictureJsonMeta,
        pictureJson.isAcceptableOrUnknown(
          data['picture_json']!,
          _pictureJsonMeta,
        ),
      );
    }
    if (data.containsKey('unread')) {
      context.handle(
        _unreadMeta,
        unread.isAcceptableOrUnknown(data['unread']!, _unreadMeta),
      );
    }
    if (data.containsKey('muted')) {
      context.handle(
        _mutedMeta,
        muted.isAcceptableOrUnknown(data['muted']!, _mutedMeta),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('last_json')) {
      context.handle(
        _lastJsonMeta,
        lastJson.isAcceptableOrUnknown(data['last_json']!, _lastJsonMeta),
      );
    }
    if (data.containsKey('held_at')) {
      context.handle(
        _heldAtMeta,
        heldAt.isAcceptableOrUnknown(data['held_at']!, _heldAtMeta),
      );
    } else if (isInserting) {
      context.missing(_heldAtMeta);
    }
    if (data.containsKey('held_event_id')) {
      context.handle(
        _heldEventIdMeta,
        heldEventId.isAcceptableOrUnknown(
          data['held_event_id']!,
          _heldEventIdMeta,
        ),
      );
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  ConversationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConversationRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      convId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}conv_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      pictureJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}picture_json'],
      ),
      unread: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unread'],
      )!,
      muted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}muted'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      lastJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_json'],
      ),
      heldAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}held_at'],
      )!,
      heldEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}held_event_id'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
    );
  }

  @override
  $ConversationsTable createAlias(String alias) {
    return $ConversationsTable(attachedDatabase, alias);
  }
}

class ConversationRow extends DataClass implements Insertable<ConversationRow> {
  final String key;

  /// `group`, `direct` or `admin`.
  final String kind;
  final int? convId;
  final String title;
  final String? pictureJson;
  final int unread;
  final bool muted;
  final bool pinned;
  final String? lastJson;

  /// R2: the event `at` this copy came from (or the time of the REST load).
  final int heldAt;

  /// R2 tie-break: the event id this copy came from, 0 for REST.
  final int heldEventId;

  /// False after `chat.conversation.removed` (kept so a late upsert with an
  /// older `at` cannot bring it back).
  final bool active;
  final String json;
  const ConversationRow({
    required this.key,
    required this.kind,
    this.convId,
    required this.title,
    this.pictureJson,
    required this.unread,
    required this.muted,
    required this.pinned,
    this.lastJson,
    required this.heldAt,
    required this.heldEventId,
    required this.active,
    required this.json,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || convId != null) {
      map['conv_id'] = Variable<int>(convId);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || pictureJson != null) {
      map['picture_json'] = Variable<String>(pictureJson);
    }
    map['unread'] = Variable<int>(unread);
    map['muted'] = Variable<bool>(muted);
    map['pinned'] = Variable<bool>(pinned);
    if (!nullToAbsent || lastJson != null) {
      map['last_json'] = Variable<String>(lastJson);
    }
    map['held_at'] = Variable<int>(heldAt);
    map['held_event_id'] = Variable<int>(heldEventId);
    map['active'] = Variable<bool>(active);
    map['json'] = Variable<String>(json);
    return map;
  }

  ConversationsCompanion toCompanion(bool nullToAbsent) {
    return ConversationsCompanion(
      key: Value(key),
      kind: Value(kind),
      convId: convId == null && nullToAbsent
          ? const Value.absent()
          : Value(convId),
      title: Value(title),
      pictureJson: pictureJson == null && nullToAbsent
          ? const Value.absent()
          : Value(pictureJson),
      unread: Value(unread),
      muted: Value(muted),
      pinned: Value(pinned),
      lastJson: lastJson == null && nullToAbsent
          ? const Value.absent()
          : Value(lastJson),
      heldAt: Value(heldAt),
      heldEventId: Value(heldEventId),
      active: Value(active),
      json: Value(json),
    );
  }

  factory ConversationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConversationRow(
      key: serializer.fromJson<String>(json['key']),
      kind: serializer.fromJson<String>(json['kind']),
      convId: serializer.fromJson<int?>(json['convId']),
      title: serializer.fromJson<String>(json['title']),
      pictureJson: serializer.fromJson<String?>(json['pictureJson']),
      unread: serializer.fromJson<int>(json['unread']),
      muted: serializer.fromJson<bool>(json['muted']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      lastJson: serializer.fromJson<String?>(json['lastJson']),
      heldAt: serializer.fromJson<int>(json['heldAt']),
      heldEventId: serializer.fromJson<int>(json['heldEventId']),
      active: serializer.fromJson<bool>(json['active']),
      json: serializer.fromJson<String>(json['json']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'kind': serializer.toJson<String>(kind),
      'convId': serializer.toJson<int?>(convId),
      'title': serializer.toJson<String>(title),
      'pictureJson': serializer.toJson<String?>(pictureJson),
      'unread': serializer.toJson<int>(unread),
      'muted': serializer.toJson<bool>(muted),
      'pinned': serializer.toJson<bool>(pinned),
      'lastJson': serializer.toJson<String?>(lastJson),
      'heldAt': serializer.toJson<int>(heldAt),
      'heldEventId': serializer.toJson<int>(heldEventId),
      'active': serializer.toJson<bool>(active),
      'json': serializer.toJson<String>(json),
    };
  }

  ConversationRow copyWith({
    String? key,
    String? kind,
    Value<int?> convId = const Value.absent(),
    String? title,
    Value<String?> pictureJson = const Value.absent(),
    int? unread,
    bool? muted,
    bool? pinned,
    Value<String?> lastJson = const Value.absent(),
    int? heldAt,
    int? heldEventId,
    bool? active,
    String? json,
  }) => ConversationRow(
    key: key ?? this.key,
    kind: kind ?? this.kind,
    convId: convId.present ? convId.value : this.convId,
    title: title ?? this.title,
    pictureJson: pictureJson.present ? pictureJson.value : this.pictureJson,
    unread: unread ?? this.unread,
    muted: muted ?? this.muted,
    pinned: pinned ?? this.pinned,
    lastJson: lastJson.present ? lastJson.value : this.lastJson,
    heldAt: heldAt ?? this.heldAt,
    heldEventId: heldEventId ?? this.heldEventId,
    active: active ?? this.active,
    json: json ?? this.json,
  );
  ConversationRow copyWithCompanion(ConversationsCompanion data) {
    return ConversationRow(
      key: data.key.present ? data.key.value : this.key,
      kind: data.kind.present ? data.kind.value : this.kind,
      convId: data.convId.present ? data.convId.value : this.convId,
      title: data.title.present ? data.title.value : this.title,
      pictureJson: data.pictureJson.present
          ? data.pictureJson.value
          : this.pictureJson,
      unread: data.unread.present ? data.unread.value : this.unread,
      muted: data.muted.present ? data.muted.value : this.muted,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      lastJson: data.lastJson.present ? data.lastJson.value : this.lastJson,
      heldAt: data.heldAt.present ? data.heldAt.value : this.heldAt,
      heldEventId: data.heldEventId.present
          ? data.heldEventId.value
          : this.heldEventId,
      active: data.active.present ? data.active.value : this.active,
      json: data.json.present ? data.json.value : this.json,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConversationRow(')
          ..write('key: $key, ')
          ..write('kind: $kind, ')
          ..write('convId: $convId, ')
          ..write('title: $title, ')
          ..write('pictureJson: $pictureJson, ')
          ..write('unread: $unread, ')
          ..write('muted: $muted, ')
          ..write('pinned: $pinned, ')
          ..write('lastJson: $lastJson, ')
          ..write('heldAt: $heldAt, ')
          ..write('heldEventId: $heldEventId, ')
          ..write('active: $active, ')
          ..write('json: $json')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    key,
    kind,
    convId,
    title,
    pictureJson,
    unread,
    muted,
    pinned,
    lastJson,
    heldAt,
    heldEventId,
    active,
    json,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConversationRow &&
          other.key == this.key &&
          other.kind == this.kind &&
          other.convId == this.convId &&
          other.title == this.title &&
          other.pictureJson == this.pictureJson &&
          other.unread == this.unread &&
          other.muted == this.muted &&
          other.pinned == this.pinned &&
          other.lastJson == this.lastJson &&
          other.heldAt == this.heldAt &&
          other.heldEventId == this.heldEventId &&
          other.active == this.active &&
          other.json == this.json);
}

class ConversationsCompanion extends UpdateCompanion<ConversationRow> {
  final Value<String> key;
  final Value<String> kind;
  final Value<int?> convId;
  final Value<String> title;
  final Value<String?> pictureJson;
  final Value<int> unread;
  final Value<bool> muted;
  final Value<bool> pinned;
  final Value<String?> lastJson;
  final Value<int> heldAt;
  final Value<int> heldEventId;
  final Value<bool> active;
  final Value<String> json;
  final Value<int> rowid;
  const ConversationsCompanion({
    this.key = const Value.absent(),
    this.kind = const Value.absent(),
    this.convId = const Value.absent(),
    this.title = const Value.absent(),
    this.pictureJson = const Value.absent(),
    this.unread = const Value.absent(),
    this.muted = const Value.absent(),
    this.pinned = const Value.absent(),
    this.lastJson = const Value.absent(),
    this.heldAt = const Value.absent(),
    this.heldEventId = const Value.absent(),
    this.active = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConversationsCompanion.insert({
    required String key,
    required String kind,
    this.convId = const Value.absent(),
    this.title = const Value.absent(),
    this.pictureJson = const Value.absent(),
    this.unread = const Value.absent(),
    this.muted = const Value.absent(),
    this.pinned = const Value.absent(),
    this.lastJson = const Value.absent(),
    required int heldAt,
    this.heldEventId = const Value.absent(),
    this.active = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       kind = Value(kind),
       heldAt = Value(heldAt);
  static Insertable<ConversationRow> custom({
    Expression<String>? key,
    Expression<String>? kind,
    Expression<int>? convId,
    Expression<String>? title,
    Expression<String>? pictureJson,
    Expression<int>? unread,
    Expression<bool>? muted,
    Expression<bool>? pinned,
    Expression<String>? lastJson,
    Expression<int>? heldAt,
    Expression<int>? heldEventId,
    Expression<bool>? active,
    Expression<String>? json,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (kind != null) 'kind': kind,
      if (convId != null) 'conv_id': convId,
      if (title != null) 'title': title,
      if (pictureJson != null) 'picture_json': pictureJson,
      if (unread != null) 'unread': unread,
      if (muted != null) 'muted': muted,
      if (pinned != null) 'pinned': pinned,
      if (lastJson != null) 'last_json': lastJson,
      if (heldAt != null) 'held_at': heldAt,
      if (heldEventId != null) 'held_event_id': heldEventId,
      if (active != null) 'active': active,
      if (json != null) 'json': json,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConversationsCompanion copyWith({
    Value<String>? key,
    Value<String>? kind,
    Value<int?>? convId,
    Value<String>? title,
    Value<String?>? pictureJson,
    Value<int>? unread,
    Value<bool>? muted,
    Value<bool>? pinned,
    Value<String?>? lastJson,
    Value<int>? heldAt,
    Value<int>? heldEventId,
    Value<bool>? active,
    Value<String>? json,
    Value<int>? rowid,
  }) {
    return ConversationsCompanion(
      key: key ?? this.key,
      kind: kind ?? this.kind,
      convId: convId ?? this.convId,
      title: title ?? this.title,
      pictureJson: pictureJson ?? this.pictureJson,
      unread: unread ?? this.unread,
      muted: muted ?? this.muted,
      pinned: pinned ?? this.pinned,
      lastJson: lastJson ?? this.lastJson,
      heldAt: heldAt ?? this.heldAt,
      heldEventId: heldEventId ?? this.heldEventId,
      active: active ?? this.active,
      json: json ?? this.json,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (convId.present) {
      map['conv_id'] = Variable<int>(convId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (pictureJson.present) {
      map['picture_json'] = Variable<String>(pictureJson.value);
    }
    if (unread.present) {
      map['unread'] = Variable<int>(unread.value);
    }
    if (muted.present) {
      map['muted'] = Variable<bool>(muted.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (lastJson.present) {
      map['last_json'] = Variable<String>(lastJson.value);
    }
    if (heldAt.present) {
      map['held_at'] = Variable<int>(heldAt.value);
    }
    if (heldEventId.present) {
      map['held_event_id'] = Variable<int>(heldEventId.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConversationsCompanion(')
          ..write('key: $key, ')
          ..write('kind: $kind, ')
          ..write('convId: $convId, ')
          ..write('title: $title, ')
          ..write('pictureJson: $pictureJson, ')
          ..write('unread: $unread, ')
          ..write('muted: $muted, ')
          ..write('pinned: $pinned, ')
          ..write('lastJson: $lastJson, ')
          ..write('heldAt: $heldAt, ')
          ..write('heldEventId: $heldEventId, ')
          ..write('active: $active, ')
          ..write('json: $json, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LinesTable extends Lines with TableInfo<$LinesTable, LineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _convKeyMeta = const VerificationMeta(
    'convKey',
  );
  @override
  late final GeneratedColumn<String> convKey = GeneratedColumn<String>(
    'conv_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editedAtMeta = const VerificationMeta(
    'editedAt',
  );
  @override
  late final GeneratedColumn<int> editedAt = GeneratedColumn<int>(
    'edited_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heldAtMeta = const VerificationMeta('heldAt');
  @override
  late final GeneratedColumn<int> heldAt = GeneratedColumn<int>(
    'held_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heldEventIdMeta = const VerificationMeta(
    'heldEventId',
  );
  @override
  late final GeneratedColumn<int> heldEventId = GeneratedColumn<int>(
    'held_event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _byJsonMeta = const VerificationMeta('byJson');
  @override
  late final GeneratedColumn<String> byJson = GeneratedColumn<String>(
    'by_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _replyToJsonMeta = const VerificationMeta(
    'replyToJson',
  );
  @override
  late final GeneratedColumn<String> replyToJson = GeneratedColumn<String>(
    'reply_to_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<int> taskId = GeneratedColumn<int>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileJsonMeta = const VerificationMeta(
    'fileJson',
  );
  @override
  late final GeneratedColumn<String> fileJson = GeneratedColumn<String>(
    'file_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _viaMeta = const VerificationMeta('via');
  @override
  late final GeneratedColumn<String> via = GeneratedColumn<String>(
    'via',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _seenByJsonMeta = const VerificationMeta(
    'seenByJson',
  );
  @override
  late final GeneratedColumn<String> seenByJson = GeneratedColumn<String>(
    'seen_by_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    convKey,
    id,
    at,
    editedAt,
    heldAt,
    heldEventId,
    byJson,
    body,
    replyToJson,
    taskId,
    fileJson,
    via,
    deleted,
    seenByJson,
    json,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<LineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('conv_key')) {
      context.handle(
        _convKeyMeta,
        convKey.isAcceptableOrUnknown(data['conv_key']!, _convKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_convKeyMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('edited_at')) {
      context.handle(
        _editedAtMeta,
        editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta),
      );
    }
    if (data.containsKey('held_at')) {
      context.handle(
        _heldAtMeta,
        heldAt.isAcceptableOrUnknown(data['held_at']!, _heldAtMeta),
      );
    } else if (isInserting) {
      context.missing(_heldAtMeta);
    }
    if (data.containsKey('held_event_id')) {
      context.handle(
        _heldEventIdMeta,
        heldEventId.isAcceptableOrUnknown(
          data['held_event_id']!,
          _heldEventIdMeta,
        ),
      );
    }
    if (data.containsKey('by_json')) {
      context.handle(
        _byJsonMeta,
        byJson.isAcceptableOrUnknown(data['by_json']!, _byJsonMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('reply_to_json')) {
      context.handle(
        _replyToJsonMeta,
        replyToJson.isAcceptableOrUnknown(
          data['reply_to_json']!,
          _replyToJsonMeta,
        ),
      );
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('file_json')) {
      context.handle(
        _fileJsonMeta,
        fileJson.isAcceptableOrUnknown(data['file_json']!, _fileJsonMeta),
      );
    }
    if (data.containsKey('via')) {
      context.handle(
        _viaMeta,
        via.isAcceptableOrUnknown(data['via']!, _viaMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('seen_by_json')) {
      context.handle(
        _seenByJsonMeta,
        seenByJson.isAcceptableOrUnknown(
          data['seen_by_json']!,
          _seenByJsonMeta,
        ),
      );
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {convKey, id};
  @override
  LineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LineRow(
      convKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conv_key'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
      editedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edited_at'],
      ),
      heldAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}held_at'],
      )!,
      heldEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}held_event_id'],
      )!,
      byJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}by_json'],
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      replyToJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reply_to_json'],
      ),
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}task_id'],
      ),
      fileJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_json'],
      ),
      via: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}via'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      seenByJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}seen_by_json'],
      ),
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
    );
  }

  @override
  $LinesTable createAlias(String alias) {
    return $LinesTable(attachedDatabase, alias);
  }
}

class LineRow extends DataClass implements Insertable<LineRow> {
  final String convKey;
  final int id;
  final int at;
  final int? editedAt;

  /// R2: `max(at, edited_at)` for a REST copy, or the event `at` (§3.8).
  final int heldAt;
  final int heldEventId;
  final String? byJson;
  final String body;
  final String? replyToJson;
  final int? taskId;
  final String? fileJson;
  final String via;
  final bool deleted;
  final String? seenByJson;
  final String json;
  const LineRow({
    required this.convKey,
    required this.id,
    required this.at,
    this.editedAt,
    required this.heldAt,
    required this.heldEventId,
    this.byJson,
    required this.body,
    this.replyToJson,
    this.taskId,
    this.fileJson,
    required this.via,
    required this.deleted,
    this.seenByJson,
    required this.json,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['conv_key'] = Variable<String>(convKey);
    map['id'] = Variable<int>(id);
    map['at'] = Variable<int>(at);
    if (!nullToAbsent || editedAt != null) {
      map['edited_at'] = Variable<int>(editedAt);
    }
    map['held_at'] = Variable<int>(heldAt);
    map['held_event_id'] = Variable<int>(heldEventId);
    if (!nullToAbsent || byJson != null) {
      map['by_json'] = Variable<String>(byJson);
    }
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || replyToJson != null) {
      map['reply_to_json'] = Variable<String>(replyToJson);
    }
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<int>(taskId);
    }
    if (!nullToAbsent || fileJson != null) {
      map['file_json'] = Variable<String>(fileJson);
    }
    map['via'] = Variable<String>(via);
    map['deleted'] = Variable<bool>(deleted);
    if (!nullToAbsent || seenByJson != null) {
      map['seen_by_json'] = Variable<String>(seenByJson);
    }
    map['json'] = Variable<String>(json);
    return map;
  }

  LinesCompanion toCompanion(bool nullToAbsent) {
    return LinesCompanion(
      convKey: Value(convKey),
      id: Value(id),
      at: Value(at),
      editedAt: editedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(editedAt),
      heldAt: Value(heldAt),
      heldEventId: Value(heldEventId),
      byJson: byJson == null && nullToAbsent
          ? const Value.absent()
          : Value(byJson),
      body: Value(body),
      replyToJson: replyToJson == null && nullToAbsent
          ? const Value.absent()
          : Value(replyToJson),
      taskId: taskId == null && nullToAbsent
          ? const Value.absent()
          : Value(taskId),
      fileJson: fileJson == null && nullToAbsent
          ? const Value.absent()
          : Value(fileJson),
      via: Value(via),
      deleted: Value(deleted),
      seenByJson: seenByJson == null && nullToAbsent
          ? const Value.absent()
          : Value(seenByJson),
      json: Value(json),
    );
  }

  factory LineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LineRow(
      convKey: serializer.fromJson<String>(json['convKey']),
      id: serializer.fromJson<int>(json['id']),
      at: serializer.fromJson<int>(json['at']),
      editedAt: serializer.fromJson<int?>(json['editedAt']),
      heldAt: serializer.fromJson<int>(json['heldAt']),
      heldEventId: serializer.fromJson<int>(json['heldEventId']),
      byJson: serializer.fromJson<String?>(json['byJson']),
      body: serializer.fromJson<String>(json['body']),
      replyToJson: serializer.fromJson<String?>(json['replyToJson']),
      taskId: serializer.fromJson<int?>(json['taskId']),
      fileJson: serializer.fromJson<String?>(json['fileJson']),
      via: serializer.fromJson<String>(json['via']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      seenByJson: serializer.fromJson<String?>(json['seenByJson']),
      json: serializer.fromJson<String>(json['json']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'convKey': serializer.toJson<String>(convKey),
      'id': serializer.toJson<int>(id),
      'at': serializer.toJson<int>(at),
      'editedAt': serializer.toJson<int?>(editedAt),
      'heldAt': serializer.toJson<int>(heldAt),
      'heldEventId': serializer.toJson<int>(heldEventId),
      'byJson': serializer.toJson<String?>(byJson),
      'body': serializer.toJson<String>(body),
      'replyToJson': serializer.toJson<String?>(replyToJson),
      'taskId': serializer.toJson<int?>(taskId),
      'fileJson': serializer.toJson<String?>(fileJson),
      'via': serializer.toJson<String>(via),
      'deleted': serializer.toJson<bool>(deleted),
      'seenByJson': serializer.toJson<String?>(seenByJson),
      'json': serializer.toJson<String>(json),
    };
  }

  LineRow copyWith({
    String? convKey,
    int? id,
    int? at,
    Value<int?> editedAt = const Value.absent(),
    int? heldAt,
    int? heldEventId,
    Value<String?> byJson = const Value.absent(),
    String? body,
    Value<String?> replyToJson = const Value.absent(),
    Value<int?> taskId = const Value.absent(),
    Value<String?> fileJson = const Value.absent(),
    String? via,
    bool? deleted,
    Value<String?> seenByJson = const Value.absent(),
    String? json,
  }) => LineRow(
    convKey: convKey ?? this.convKey,
    id: id ?? this.id,
    at: at ?? this.at,
    editedAt: editedAt.present ? editedAt.value : this.editedAt,
    heldAt: heldAt ?? this.heldAt,
    heldEventId: heldEventId ?? this.heldEventId,
    byJson: byJson.present ? byJson.value : this.byJson,
    body: body ?? this.body,
    replyToJson: replyToJson.present ? replyToJson.value : this.replyToJson,
    taskId: taskId.present ? taskId.value : this.taskId,
    fileJson: fileJson.present ? fileJson.value : this.fileJson,
    via: via ?? this.via,
    deleted: deleted ?? this.deleted,
    seenByJson: seenByJson.present ? seenByJson.value : this.seenByJson,
    json: json ?? this.json,
  );
  LineRow copyWithCompanion(LinesCompanion data) {
    return LineRow(
      convKey: data.convKey.present ? data.convKey.value : this.convKey,
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
      heldAt: data.heldAt.present ? data.heldAt.value : this.heldAt,
      heldEventId: data.heldEventId.present
          ? data.heldEventId.value
          : this.heldEventId,
      byJson: data.byJson.present ? data.byJson.value : this.byJson,
      body: data.body.present ? data.body.value : this.body,
      replyToJson: data.replyToJson.present
          ? data.replyToJson.value
          : this.replyToJson,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      fileJson: data.fileJson.present ? data.fileJson.value : this.fileJson,
      via: data.via.present ? data.via.value : this.via,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      seenByJson: data.seenByJson.present
          ? data.seenByJson.value
          : this.seenByJson,
      json: data.json.present ? data.json.value : this.json,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LineRow(')
          ..write('convKey: $convKey, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('editedAt: $editedAt, ')
          ..write('heldAt: $heldAt, ')
          ..write('heldEventId: $heldEventId, ')
          ..write('byJson: $byJson, ')
          ..write('body: $body, ')
          ..write('replyToJson: $replyToJson, ')
          ..write('taskId: $taskId, ')
          ..write('fileJson: $fileJson, ')
          ..write('via: $via, ')
          ..write('deleted: $deleted, ')
          ..write('seenByJson: $seenByJson, ')
          ..write('json: $json')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    convKey,
    id,
    at,
    editedAt,
    heldAt,
    heldEventId,
    byJson,
    body,
    replyToJson,
    taskId,
    fileJson,
    via,
    deleted,
    seenByJson,
    json,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LineRow &&
          other.convKey == this.convKey &&
          other.id == this.id &&
          other.at == this.at &&
          other.editedAt == this.editedAt &&
          other.heldAt == this.heldAt &&
          other.heldEventId == this.heldEventId &&
          other.byJson == this.byJson &&
          other.body == this.body &&
          other.replyToJson == this.replyToJson &&
          other.taskId == this.taskId &&
          other.fileJson == this.fileJson &&
          other.via == this.via &&
          other.deleted == this.deleted &&
          other.seenByJson == this.seenByJson &&
          other.json == this.json);
}

class LinesCompanion extends UpdateCompanion<LineRow> {
  final Value<String> convKey;
  final Value<int> id;
  final Value<int> at;
  final Value<int?> editedAt;
  final Value<int> heldAt;
  final Value<int> heldEventId;
  final Value<String?> byJson;
  final Value<String> body;
  final Value<String?> replyToJson;
  final Value<int?> taskId;
  final Value<String?> fileJson;
  final Value<String> via;
  final Value<bool> deleted;
  final Value<String?> seenByJson;
  final Value<String> json;
  final Value<int> rowid;
  const LinesCompanion({
    this.convKey = const Value.absent(),
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.heldAt = const Value.absent(),
    this.heldEventId = const Value.absent(),
    this.byJson = const Value.absent(),
    this.body = const Value.absent(),
    this.replyToJson = const Value.absent(),
    this.taskId = const Value.absent(),
    this.fileJson = const Value.absent(),
    this.via = const Value.absent(),
    this.deleted = const Value.absent(),
    this.seenByJson = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LinesCompanion.insert({
    required String convKey,
    required int id,
    required int at,
    this.editedAt = const Value.absent(),
    required int heldAt,
    this.heldEventId = const Value.absent(),
    this.byJson = const Value.absent(),
    this.body = const Value.absent(),
    this.replyToJson = const Value.absent(),
    this.taskId = const Value.absent(),
    this.fileJson = const Value.absent(),
    this.via = const Value.absent(),
    this.deleted = const Value.absent(),
    this.seenByJson = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : convKey = Value(convKey),
       id = Value(id),
       at = Value(at),
       heldAt = Value(heldAt);
  static Insertable<LineRow> custom({
    Expression<String>? convKey,
    Expression<int>? id,
    Expression<int>? at,
    Expression<int>? editedAt,
    Expression<int>? heldAt,
    Expression<int>? heldEventId,
    Expression<String>? byJson,
    Expression<String>? body,
    Expression<String>? replyToJson,
    Expression<int>? taskId,
    Expression<String>? fileJson,
    Expression<String>? via,
    Expression<bool>? deleted,
    Expression<String>? seenByJson,
    Expression<String>? json,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (convKey != null) 'conv_key': convKey,
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (editedAt != null) 'edited_at': editedAt,
      if (heldAt != null) 'held_at': heldAt,
      if (heldEventId != null) 'held_event_id': heldEventId,
      if (byJson != null) 'by_json': byJson,
      if (body != null) 'body': body,
      if (replyToJson != null) 'reply_to_json': replyToJson,
      if (taskId != null) 'task_id': taskId,
      if (fileJson != null) 'file_json': fileJson,
      if (via != null) 'via': via,
      if (deleted != null) 'deleted': deleted,
      if (seenByJson != null) 'seen_by_json': seenByJson,
      if (json != null) 'json': json,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LinesCompanion copyWith({
    Value<String>? convKey,
    Value<int>? id,
    Value<int>? at,
    Value<int?>? editedAt,
    Value<int>? heldAt,
    Value<int>? heldEventId,
    Value<String?>? byJson,
    Value<String>? body,
    Value<String?>? replyToJson,
    Value<int?>? taskId,
    Value<String?>? fileJson,
    Value<String>? via,
    Value<bool>? deleted,
    Value<String?>? seenByJson,
    Value<String>? json,
    Value<int>? rowid,
  }) {
    return LinesCompanion(
      convKey: convKey ?? this.convKey,
      id: id ?? this.id,
      at: at ?? this.at,
      editedAt: editedAt ?? this.editedAt,
      heldAt: heldAt ?? this.heldAt,
      heldEventId: heldEventId ?? this.heldEventId,
      byJson: byJson ?? this.byJson,
      body: body ?? this.body,
      replyToJson: replyToJson ?? this.replyToJson,
      taskId: taskId ?? this.taskId,
      fileJson: fileJson ?? this.fileJson,
      via: via ?? this.via,
      deleted: deleted ?? this.deleted,
      seenByJson: seenByJson ?? this.seenByJson,
      json: json ?? this.json,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (convKey.present) {
      map['conv_key'] = Variable<String>(convKey.value);
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<int>(editedAt.value);
    }
    if (heldAt.present) {
      map['held_at'] = Variable<int>(heldAt.value);
    }
    if (heldEventId.present) {
      map['held_event_id'] = Variable<int>(heldEventId.value);
    }
    if (byJson.present) {
      map['by_json'] = Variable<String>(byJson.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (replyToJson.present) {
      map['reply_to_json'] = Variable<String>(replyToJson.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<int>(taskId.value);
    }
    if (fileJson.present) {
      map['file_json'] = Variable<String>(fileJson.value);
    }
    if (via.present) {
      map['via'] = Variable<String>(via.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (seenByJson.present) {
      map['seen_by_json'] = Variable<String>(seenByJson.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LinesCompanion(')
          ..write('convKey: $convKey, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('editedAt: $editedAt, ')
          ..write('heldAt: $heldAt, ')
          ..write('heldEventId: $heldEventId, ')
          ..write('byJson: $byJson, ')
          ..write('body: $body, ')
          ..write('replyToJson: $replyToJson, ')
          ..write('taskId: $taskId, ')
          ..write('fileJson: $fileJson, ')
          ..write('via: $via, ')
          ..write('deleted: $deleted, ')
          ..write('seenByJson: $seenByJson, ')
          ..write('json: $json, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingLinesTable extends PendingLines
    with TableInfo<$PendingLinesTable, PendingLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _clientRefMeta = const VerificationMeta(
    'clientRef',
  );
  @override
  late final GeneratedColumn<String> clientRef = GeneratedColumn<String>(
    'client_ref',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _convKeyMeta = const VerificationMeta(
    'convKey',
  );
  @override
  late final GeneratedColumn<String> convKey = GeneratedColumn<String>(
    'conv_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _replyToMeta = const VerificationMeta(
    'replyTo',
  );
  @override
  late final GeneratedColumn<int> replyTo = GeneratedColumn<int>(
    'reply_to',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _viaMeta = const VerificationMeta('via');
  @override
  late final GeneratedColumn<String> via = GeneratedColumn<String>(
    'via',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _fileRefMeta = const VerificationMeta(
    'fileRef',
  );
  @override
  late final GeneratedColumn<String> fileRef = GeneratedColumn<String>(
    'file_ref',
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
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('sending'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    clientRef,
    convKey,
    body,
    replyTo,
    via,
    fileRef,
    createdAt,
    state,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('client_ref')) {
      context.handle(
        _clientRefMeta,
        clientRef.isAcceptableOrUnknown(data['client_ref']!, _clientRefMeta),
      );
    } else if (isInserting) {
      context.missing(_clientRefMeta);
    }
    if (data.containsKey('conv_key')) {
      context.handle(
        _convKeyMeta,
        convKey.isAcceptableOrUnknown(data['conv_key']!, _convKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_convKeyMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('reply_to')) {
      context.handle(
        _replyToMeta,
        replyTo.isAcceptableOrUnknown(data['reply_to']!, _replyToMeta),
      );
    }
    if (data.containsKey('via')) {
      context.handle(
        _viaMeta,
        via.isAcceptableOrUnknown(data['via']!, _viaMeta),
      );
    }
    if (data.containsKey('file_ref')) {
      context.handle(
        _fileRefMeta,
        fileRef.isAcceptableOrUnknown(data['file_ref']!, _fileRefMeta),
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
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {clientRef};
  @override
  PendingLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingLineRow(
      clientRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_ref'],
      )!,
      convKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conv_key'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      replyTo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reply_to'],
      ),
      via: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}via'],
      )!,
      fileRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_ref'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
    );
  }

  @override
  $PendingLinesTable createAlias(String alias) {
    return $PendingLinesTable(attachedDatabase, alias);
  }
}

class PendingLineRow extends DataClass implements Insertable<PendingLineRow> {
  final String clientRef;
  final String convKey;
  final String body;
  final int? replyTo;
  final String via;
  final String? fileRef;
  final int createdAt;

  /// `sending` or `failed`.
  final String state;
  const PendingLineRow({
    required this.clientRef,
    required this.convKey,
    required this.body,
    this.replyTo,
    required this.via,
    this.fileRef,
    required this.createdAt,
    required this.state,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['client_ref'] = Variable<String>(clientRef);
    map['conv_key'] = Variable<String>(convKey);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || replyTo != null) {
      map['reply_to'] = Variable<int>(replyTo);
    }
    map['via'] = Variable<String>(via);
    if (!nullToAbsent || fileRef != null) {
      map['file_ref'] = Variable<String>(fileRef);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['state'] = Variable<String>(state);
    return map;
  }

  PendingLinesCompanion toCompanion(bool nullToAbsent) {
    return PendingLinesCompanion(
      clientRef: Value(clientRef),
      convKey: Value(convKey),
      body: Value(body),
      replyTo: replyTo == null && nullToAbsent
          ? const Value.absent()
          : Value(replyTo),
      via: Value(via),
      fileRef: fileRef == null && nullToAbsent
          ? const Value.absent()
          : Value(fileRef),
      createdAt: Value(createdAt),
      state: Value(state),
    );
  }

  factory PendingLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingLineRow(
      clientRef: serializer.fromJson<String>(json['clientRef']),
      convKey: serializer.fromJson<String>(json['convKey']),
      body: serializer.fromJson<String>(json['body']),
      replyTo: serializer.fromJson<int?>(json['replyTo']),
      via: serializer.fromJson<String>(json['via']),
      fileRef: serializer.fromJson<String?>(json['fileRef']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      state: serializer.fromJson<String>(json['state']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'clientRef': serializer.toJson<String>(clientRef),
      'convKey': serializer.toJson<String>(convKey),
      'body': serializer.toJson<String>(body),
      'replyTo': serializer.toJson<int?>(replyTo),
      'via': serializer.toJson<String>(via),
      'fileRef': serializer.toJson<String?>(fileRef),
      'createdAt': serializer.toJson<int>(createdAt),
      'state': serializer.toJson<String>(state),
    };
  }

  PendingLineRow copyWith({
    String? clientRef,
    String? convKey,
    String? body,
    Value<int?> replyTo = const Value.absent(),
    String? via,
    Value<String?> fileRef = const Value.absent(),
    int? createdAt,
    String? state,
  }) => PendingLineRow(
    clientRef: clientRef ?? this.clientRef,
    convKey: convKey ?? this.convKey,
    body: body ?? this.body,
    replyTo: replyTo.present ? replyTo.value : this.replyTo,
    via: via ?? this.via,
    fileRef: fileRef.present ? fileRef.value : this.fileRef,
    createdAt: createdAt ?? this.createdAt,
    state: state ?? this.state,
  );
  PendingLineRow copyWithCompanion(PendingLinesCompanion data) {
    return PendingLineRow(
      clientRef: data.clientRef.present ? data.clientRef.value : this.clientRef,
      convKey: data.convKey.present ? data.convKey.value : this.convKey,
      body: data.body.present ? data.body.value : this.body,
      replyTo: data.replyTo.present ? data.replyTo.value : this.replyTo,
      via: data.via.present ? data.via.value : this.via,
      fileRef: data.fileRef.present ? data.fileRef.value : this.fileRef,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      state: data.state.present ? data.state.value : this.state,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingLineRow(')
          ..write('clientRef: $clientRef, ')
          ..write('convKey: $convKey, ')
          ..write('body: $body, ')
          ..write('replyTo: $replyTo, ')
          ..write('via: $via, ')
          ..write('fileRef: $fileRef, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    clientRef,
    convKey,
    body,
    replyTo,
    via,
    fileRef,
    createdAt,
    state,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingLineRow &&
          other.clientRef == this.clientRef &&
          other.convKey == this.convKey &&
          other.body == this.body &&
          other.replyTo == this.replyTo &&
          other.via == this.via &&
          other.fileRef == this.fileRef &&
          other.createdAt == this.createdAt &&
          other.state == this.state);
}

class PendingLinesCompanion extends UpdateCompanion<PendingLineRow> {
  final Value<String> clientRef;
  final Value<String> convKey;
  final Value<String> body;
  final Value<int?> replyTo;
  final Value<String> via;
  final Value<String?> fileRef;
  final Value<int> createdAt;
  final Value<String> state;
  final Value<int> rowid;
  const PendingLinesCompanion({
    this.clientRef = const Value.absent(),
    this.convKey = const Value.absent(),
    this.body = const Value.absent(),
    this.replyTo = const Value.absent(),
    this.via = const Value.absent(),
    this.fileRef = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingLinesCompanion.insert({
    required String clientRef,
    required String convKey,
    this.body = const Value.absent(),
    this.replyTo = const Value.absent(),
    this.via = const Value.absent(),
    this.fileRef = const Value.absent(),
    required int createdAt,
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : clientRef = Value(clientRef),
       convKey = Value(convKey),
       createdAt = Value(createdAt);
  static Insertable<PendingLineRow> custom({
    Expression<String>? clientRef,
    Expression<String>? convKey,
    Expression<String>? body,
    Expression<int>? replyTo,
    Expression<String>? via,
    Expression<String>? fileRef,
    Expression<int>? createdAt,
    Expression<String>? state,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (clientRef != null) 'client_ref': clientRef,
      if (convKey != null) 'conv_key': convKey,
      if (body != null) 'body': body,
      if (replyTo != null) 'reply_to': replyTo,
      if (via != null) 'via': via,
      if (fileRef != null) 'file_ref': fileRef,
      if (createdAt != null) 'created_at': createdAt,
      if (state != null) 'state': state,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingLinesCompanion copyWith({
    Value<String>? clientRef,
    Value<String>? convKey,
    Value<String>? body,
    Value<int?>? replyTo,
    Value<String>? via,
    Value<String?>? fileRef,
    Value<int>? createdAt,
    Value<String>? state,
    Value<int>? rowid,
  }) {
    return PendingLinesCompanion(
      clientRef: clientRef ?? this.clientRef,
      convKey: convKey ?? this.convKey,
      body: body ?? this.body,
      replyTo: replyTo ?? this.replyTo,
      via: via ?? this.via,
      fileRef: fileRef ?? this.fileRef,
      createdAt: createdAt ?? this.createdAt,
      state: state ?? this.state,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (clientRef.present) {
      map['client_ref'] = Variable<String>(clientRef.value);
    }
    if (convKey.present) {
      map['conv_key'] = Variable<String>(convKey.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (replyTo.present) {
      map['reply_to'] = Variable<int>(replyTo.value);
    }
    if (via.present) {
      map['via'] = Variable<String>(via.value);
    }
    if (fileRef.present) {
      map['file_ref'] = Variable<String>(fileRef.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingLinesCompanion(')
          ..write('clientRef: $clientRef, ')
          ..write('convKey: $convKey, ')
          ..write('body: $body, ')
          ..write('replyTo: $replyTo, ')
          ..write('via: $via, ')
          ..write('fileRef: $fileRef, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, TaskRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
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
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<String> dueDate = GeneratedColumn<String>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueTimeMeta = const VerificationMeta(
    'dueTime',
  );
  @override
  late final GeneratedColumn<String> dueTime = GeneratedColumn<String>(
    'due_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('normal'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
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
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tombstoneMeta = const VerificationMeta(
    'tombstone',
  );
  @override
  late final GeneratedColumn<bool> tombstone = GeneratedColumn<bool>(
    'tombstone',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tombstone" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _removedReasonMeta = const VerificationMeta(
    'removedReason',
  );
  @override
  late final GeneratedColumn<String> removedReason = GeneratedColumn<String>(
    'removed_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _storedAtMeta = const VerificationMeta(
    'storedAt',
  );
  @override
  late final GeneratedColumn<int> storedAt = GeneratedColumn<int>(
    'stored_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    rev,
    kind,
    status,
    title,
    dueDate,
    dueTime,
    priority,
    updatedAt,
    createdAt,
    json,
    tombstone,
    removedReason,
    storedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(
        _revMeta,
        rev.isAcceptableOrUnknown(data['rev']!, _revMeta),
      );
    } else if (isInserting) {
      context.missing(_revMeta);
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
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    }
    if (data.containsKey('due_time')) {
      context.handle(
        _dueTimeMeta,
        dueTime.isAcceptableOrUnknown(data['due_time']!, _dueTimeMeta),
      );
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    }
    if (data.containsKey('tombstone')) {
      context.handle(
        _tombstoneMeta,
        tombstone.isAcceptableOrUnknown(data['tombstone']!, _tombstoneMeta),
      );
    }
    if (data.containsKey('removed_reason')) {
      context.handle(
        _removedReasonMeta,
        removedReason.isAcceptableOrUnknown(
          data['removed_reason']!,
          _removedReasonMeta,
        ),
      );
    }
    if (data.containsKey('stored_at')) {
      context.handle(
        _storedAtMeta,
        storedAt.isAcceptableOrUnknown(data['stored_at']!, _storedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_storedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TaskRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      rev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rev'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_date'],
      ),
      dueTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_time'],
      ),
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}priority'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      ),
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      ),
      tombstone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tombstone'],
      )!,
      removedReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}removed_reason'],
      ),
      storedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stored_at'],
      )!,
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class TaskRow extends DataClass implements Insertable<TaskRow> {
  final int id;
  final int rev;
  final String kind;
  final String status;
  final String title;
  final String? dueDate;
  final String? dueTime;
  final String priority;
  final int? updatedAt;
  final int? createdAt;

  /// Null on a tombstone.
  final String? json;

  /// Removed, deleted or taken away: kept only for its `rev`.
  final bool tombstone;
  final String? removedReason;

  /// When this copy was written here (prunes old tombstones).
  final int storedAt;
  const TaskRow({
    required this.id,
    required this.rev,
    required this.kind,
    required this.status,
    required this.title,
    this.dueDate,
    this.dueTime,
    required this.priority,
    this.updatedAt,
    this.createdAt,
    this.json,
    required this.tombstone,
    this.removedReason,
    required this.storedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['rev'] = Variable<int>(rev);
    map['kind'] = Variable<String>(kind);
    map['status'] = Variable<String>(status);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<String>(dueDate);
    }
    if (!nullToAbsent || dueTime != null) {
      map['due_time'] = Variable<String>(dueTime);
    }
    map['priority'] = Variable<String>(priority);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<int>(updatedAt);
    }
    if (!nullToAbsent || createdAt != null) {
      map['created_at'] = Variable<int>(createdAt);
    }
    if (!nullToAbsent || json != null) {
      map['json'] = Variable<String>(json);
    }
    map['tombstone'] = Variable<bool>(tombstone);
    if (!nullToAbsent || removedReason != null) {
      map['removed_reason'] = Variable<String>(removedReason);
    }
    map['stored_at'] = Variable<int>(storedAt);
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      rev: Value(rev),
      kind: Value(kind),
      status: Value(status),
      title: Value(title),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      dueTime: dueTime == null && nullToAbsent
          ? const Value.absent()
          : Value(dueTime),
      priority: Value(priority),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      createdAt: createdAt == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAt),
      json: json == null && nullToAbsent ? const Value.absent() : Value(json),
      tombstone: Value(tombstone),
      removedReason: removedReason == null && nullToAbsent
          ? const Value.absent()
          : Value(removedReason),
      storedAt: Value(storedAt),
    );
  }

  factory TaskRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskRow(
      id: serializer.fromJson<int>(json['id']),
      rev: serializer.fromJson<int>(json['rev']),
      kind: serializer.fromJson<String>(json['kind']),
      status: serializer.fromJson<String>(json['status']),
      title: serializer.fromJson<String>(json['title']),
      dueDate: serializer.fromJson<String?>(json['dueDate']),
      dueTime: serializer.fromJson<String?>(json['dueTime']),
      priority: serializer.fromJson<String>(json['priority']),
      updatedAt: serializer.fromJson<int?>(json['updatedAt']),
      createdAt: serializer.fromJson<int?>(json['createdAt']),
      json: serializer.fromJson<String?>(json['json']),
      tombstone: serializer.fromJson<bool>(json['tombstone']),
      removedReason: serializer.fromJson<String?>(json['removedReason']),
      storedAt: serializer.fromJson<int>(json['storedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'rev': serializer.toJson<int>(rev),
      'kind': serializer.toJson<String>(kind),
      'status': serializer.toJson<String>(status),
      'title': serializer.toJson<String>(title),
      'dueDate': serializer.toJson<String?>(dueDate),
      'dueTime': serializer.toJson<String?>(dueTime),
      'priority': serializer.toJson<String>(priority),
      'updatedAt': serializer.toJson<int?>(updatedAt),
      'createdAt': serializer.toJson<int?>(createdAt),
      'json': serializer.toJson<String?>(json),
      'tombstone': serializer.toJson<bool>(tombstone),
      'removedReason': serializer.toJson<String?>(removedReason),
      'storedAt': serializer.toJson<int>(storedAt),
    };
  }

  TaskRow copyWith({
    int? id,
    int? rev,
    String? kind,
    String? status,
    String? title,
    Value<String?> dueDate = const Value.absent(),
    Value<String?> dueTime = const Value.absent(),
    String? priority,
    Value<int?> updatedAt = const Value.absent(),
    Value<int?> createdAt = const Value.absent(),
    Value<String?> json = const Value.absent(),
    bool? tombstone,
    Value<String?> removedReason = const Value.absent(),
    int? storedAt,
  }) => TaskRow(
    id: id ?? this.id,
    rev: rev ?? this.rev,
    kind: kind ?? this.kind,
    status: status ?? this.status,
    title: title ?? this.title,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    dueTime: dueTime.present ? dueTime.value : this.dueTime,
    priority: priority ?? this.priority,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    createdAt: createdAt.present ? createdAt.value : this.createdAt,
    json: json.present ? json.value : this.json,
    tombstone: tombstone ?? this.tombstone,
    removedReason: removedReason.present
        ? removedReason.value
        : this.removedReason,
    storedAt: storedAt ?? this.storedAt,
  );
  TaskRow copyWithCompanion(TasksCompanion data) {
    return TaskRow(
      id: data.id.present ? data.id.value : this.id,
      rev: data.rev.present ? data.rev.value : this.rev,
      kind: data.kind.present ? data.kind.value : this.kind,
      status: data.status.present ? data.status.value : this.status,
      title: data.title.present ? data.title.value : this.title,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      dueTime: data.dueTime.present ? data.dueTime.value : this.dueTime,
      priority: data.priority.present ? data.priority.value : this.priority,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      json: data.json.present ? data.json.value : this.json,
      tombstone: data.tombstone.present ? data.tombstone.value : this.tombstone,
      removedReason: data.removedReason.present
          ? data.removedReason.value
          : this.removedReason,
      storedAt: data.storedAt.present ? data.storedAt.value : this.storedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskRow(')
          ..write('id: $id, ')
          ..write('rev: $rev, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueTime: $dueTime, ')
          ..write('priority: $priority, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('json: $json, ')
          ..write('tombstone: $tombstone, ')
          ..write('removedReason: $removedReason, ')
          ..write('storedAt: $storedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    rev,
    kind,
    status,
    title,
    dueDate,
    dueTime,
    priority,
    updatedAt,
    createdAt,
    json,
    tombstone,
    removedReason,
    storedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskRow &&
          other.id == this.id &&
          other.rev == this.rev &&
          other.kind == this.kind &&
          other.status == this.status &&
          other.title == this.title &&
          other.dueDate == this.dueDate &&
          other.dueTime == this.dueTime &&
          other.priority == this.priority &&
          other.updatedAt == this.updatedAt &&
          other.createdAt == this.createdAt &&
          other.json == this.json &&
          other.tombstone == this.tombstone &&
          other.removedReason == this.removedReason &&
          other.storedAt == this.storedAt);
}

class TasksCompanion extends UpdateCompanion<TaskRow> {
  final Value<int> id;
  final Value<int> rev;
  final Value<String> kind;
  final Value<String> status;
  final Value<String> title;
  final Value<String?> dueDate;
  final Value<String?> dueTime;
  final Value<String> priority;
  final Value<int?> updatedAt;
  final Value<int?> createdAt;
  final Value<String?> json;
  final Value<bool> tombstone;
  final Value<String?> removedReason;
  final Value<int> storedAt;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.rev = const Value.absent(),
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.title = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueTime = const Value.absent(),
    this.priority = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.json = const Value.absent(),
    this.tombstone = const Value.absent(),
    this.removedReason = const Value.absent(),
    this.storedAt = const Value.absent(),
  });
  TasksCompanion.insert({
    this.id = const Value.absent(),
    required int rev,
    this.kind = const Value.absent(),
    this.status = const Value.absent(),
    this.title = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueTime = const Value.absent(),
    this.priority = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.json = const Value.absent(),
    this.tombstone = const Value.absent(),
    this.removedReason = const Value.absent(),
    required int storedAt,
  }) : rev = Value(rev),
       storedAt = Value(storedAt);
  static Insertable<TaskRow> custom({
    Expression<int>? id,
    Expression<int>? rev,
    Expression<String>? kind,
    Expression<String>? status,
    Expression<String>? title,
    Expression<String>? dueDate,
    Expression<String>? dueTime,
    Expression<String>? priority,
    Expression<int>? updatedAt,
    Expression<int>? createdAt,
    Expression<String>? json,
    Expression<bool>? tombstone,
    Expression<String>? removedReason,
    Expression<int>? storedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rev != null) 'rev': rev,
      if (kind != null) 'kind': kind,
      if (status != null) 'status': status,
      if (title != null) 'title': title,
      if (dueDate != null) 'due_date': dueDate,
      if (dueTime != null) 'due_time': dueTime,
      if (priority != null) 'priority': priority,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (json != null) 'json': json,
      if (tombstone != null) 'tombstone': tombstone,
      if (removedReason != null) 'removed_reason': removedReason,
      if (storedAt != null) 'stored_at': storedAt,
    });
  }

  TasksCompanion copyWith({
    Value<int>? id,
    Value<int>? rev,
    Value<String>? kind,
    Value<String>? status,
    Value<String>? title,
    Value<String?>? dueDate,
    Value<String?>? dueTime,
    Value<String>? priority,
    Value<int?>? updatedAt,
    Value<int?>? createdAt,
    Value<String?>? json,
    Value<bool>? tombstone,
    Value<String?>? removedReason,
    Value<int>? storedAt,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      rev: rev ?? this.rev,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      title: title ?? this.title,
      dueDate: dueDate ?? this.dueDate,
      dueTime: dueTime ?? this.dueTime,
      priority: priority ?? this.priority,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
      json: json ?? this.json,
      tombstone: tombstone ?? this.tombstone,
      removedReason: removedReason ?? this.removedReason,
      storedAt: storedAt ?? this.storedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<String>(dueDate.value);
    }
    if (dueTime.present) {
      map['due_time'] = Variable<String>(dueTime.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (tombstone.present) {
      map['tombstone'] = Variable<bool>(tombstone.value);
    }
    if (removedReason.present) {
      map['removed_reason'] = Variable<String>(removedReason.value);
    }
    if (storedAt.present) {
      map['stored_at'] = Variable<int>(storedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('rev: $rev, ')
          ..write('kind: $kind, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueTime: $dueTime, ')
          ..write('priority: $priority, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('json: $json, ')
          ..write('tombstone: $tombstone, ')
          ..write('removedReason: $removedReason, ')
          ..write('storedAt: $storedAt')
          ..write(')'))
        .toString();
  }
}

class $PlacementsTable extends Placements
    with TableInfo<$PlacementsTable, PlacementRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlacementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<int> taskId = GeneratedColumn<int>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _boardMeta = const VerificationMeta('board');
  @override
  late final GeneratedColumn<String> board = GeneratedColumn<String>(
    'board',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rankMeta = const VerificationMeta('rank');
  @override
  late final GeneratedColumn<double> rank = GeneratedColumn<double>(
    'rank',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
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
  List<GeneratedColumn> get $columns => [taskId, board, rank, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'placements';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlacementRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    }
    if (data.containsKey('board')) {
      context.handle(
        _boardMeta,
        board.isAcceptableOrUnknown(data['board']!, _boardMeta),
      );
    } else if (isInserting) {
      context.missing(_boardMeta);
    }
    if (data.containsKey('rank')) {
      context.handle(
        _rankMeta,
        rank.isAcceptableOrUnknown(data['rank']!, _rankMeta),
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
  Set<GeneratedColumn> get $primaryKey => {taskId};
  @override
  PlacementRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlacementRow(
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}task_id'],
      )!,
      board: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}board'],
      )!,
      rank: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rank'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlacementsTable createAlias(String alias) {
    return $PlacementsTable(attachedDatabase, alias);
  }
}

class PlacementRow extends DataClass implements Insertable<PlacementRow> {
  final int taskId;
  final String board;
  final double? rank;
  final int updatedAt;
  const PlacementRow({
    required this.taskId,
    required this.board,
    this.rank,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['task_id'] = Variable<int>(taskId);
    map['board'] = Variable<String>(board);
    if (!nullToAbsent || rank != null) {
      map['rank'] = Variable<double>(rank);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PlacementsCompanion toCompanion(bool nullToAbsent) {
    return PlacementsCompanion(
      taskId: Value(taskId),
      board: Value(board),
      rank: rank == null && nullToAbsent ? const Value.absent() : Value(rank),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlacementRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlacementRow(
      taskId: serializer.fromJson<int>(json['taskId']),
      board: serializer.fromJson<String>(json['board']),
      rank: serializer.fromJson<double?>(json['rank']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'taskId': serializer.toJson<int>(taskId),
      'board': serializer.toJson<String>(board),
      'rank': serializer.toJson<double?>(rank),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PlacementRow copyWith({
    int? taskId,
    String? board,
    Value<double?> rank = const Value.absent(),
    int? updatedAt,
  }) => PlacementRow(
    taskId: taskId ?? this.taskId,
    board: board ?? this.board,
    rank: rank.present ? rank.value : this.rank,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PlacementRow copyWithCompanion(PlacementsCompanion data) {
    return PlacementRow(
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      board: data.board.present ? data.board.value : this.board,
      rank: data.rank.present ? data.rank.value : this.rank,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlacementRow(')
          ..write('taskId: $taskId, ')
          ..write('board: $board, ')
          ..write('rank: $rank, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(taskId, board, rank, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlacementRow &&
          other.taskId == this.taskId &&
          other.board == this.board &&
          other.rank == this.rank &&
          other.updatedAt == this.updatedAt);
}

class PlacementsCompanion extends UpdateCompanion<PlacementRow> {
  final Value<int> taskId;
  final Value<String> board;
  final Value<double?> rank;
  final Value<int> updatedAt;
  const PlacementsCompanion({
    this.taskId = const Value.absent(),
    this.board = const Value.absent(),
    this.rank = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  PlacementsCompanion.insert({
    this.taskId = const Value.absent(),
    required String board,
    this.rank = const Value.absent(),
    required int updatedAt,
  }) : board = Value(board),
       updatedAt = Value(updatedAt);
  static Insertable<PlacementRow> custom({
    Expression<int>? taskId,
    Expression<String>? board,
    Expression<double>? rank,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (taskId != null) 'task_id': taskId,
      if (board != null) 'board': board,
      if (rank != null) 'rank': rank,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  PlacementsCompanion copyWith({
    Value<int>? taskId,
    Value<String>? board,
    Value<double?>? rank,
    Value<int>? updatedAt,
  }) {
    return PlacementsCompanion(
      taskId: taskId ?? this.taskId,
      board: board ?? this.board,
      rank: rank ?? this.rank,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (taskId.present) {
      map['task_id'] = Variable<int>(taskId.value);
    }
    if (board.present) {
      map['board'] = Variable<String>(board.value);
    }
    if (rank.present) {
      map['rank'] = Variable<double>(rank.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlacementsCompanion(')
          ..write('taskId: $taskId, ')
          ..write('board: $board, ')
          ..write('rank: $rank, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $TaskLinesTable extends TaskLines
    with TableInfo<$TaskLinesTable, TaskLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TaskLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<int> taskId = GeneratedColumn<int>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byJsonMeta = const VerificationMeta('byJson');
  @override
  late final GeneratedColumn<String> byJson = GeneratedColumn<String>(
    'by_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  @override
  List<GeneratedColumn> get $columns => [taskId, id, at, byJson, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'task_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('by_json')) {
      context.handle(
        _byJsonMeta,
        byJson.isAcceptableOrUnknown(data['by_json']!, _byJsonMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {taskId, id};
  @override
  TaskLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskLineRow(
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}task_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
      byJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}by_json'],
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
    );
  }

  @override
  $TaskLinesTable createAlias(String alias) {
    return $TaskLinesTable(attachedDatabase, alias);
  }
}

class TaskLineRow extends DataClass implements Insertable<TaskLineRow> {
  final int taskId;
  final int id;
  final int at;
  final String? byJson;
  final String body;
  const TaskLineRow({
    required this.taskId,
    required this.id,
    required this.at,
    this.byJson,
    required this.body,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['task_id'] = Variable<int>(taskId);
    map['id'] = Variable<int>(id);
    map['at'] = Variable<int>(at);
    if (!nullToAbsent || byJson != null) {
      map['by_json'] = Variable<String>(byJson);
    }
    map['body'] = Variable<String>(body);
    return map;
  }

  TaskLinesCompanion toCompanion(bool nullToAbsent) {
    return TaskLinesCompanion(
      taskId: Value(taskId),
      id: Value(id),
      at: Value(at),
      byJson: byJson == null && nullToAbsent
          ? const Value.absent()
          : Value(byJson),
      body: Value(body),
    );
  }

  factory TaskLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskLineRow(
      taskId: serializer.fromJson<int>(json['taskId']),
      id: serializer.fromJson<int>(json['id']),
      at: serializer.fromJson<int>(json['at']),
      byJson: serializer.fromJson<String?>(json['byJson']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'taskId': serializer.toJson<int>(taskId),
      'id': serializer.toJson<int>(id),
      'at': serializer.toJson<int>(at),
      'byJson': serializer.toJson<String?>(byJson),
      'body': serializer.toJson<String>(body),
    };
  }

  TaskLineRow copyWith({
    int? taskId,
    int? id,
    int? at,
    Value<String?> byJson = const Value.absent(),
    String? body,
  }) => TaskLineRow(
    taskId: taskId ?? this.taskId,
    id: id ?? this.id,
    at: at ?? this.at,
    byJson: byJson.present ? byJson.value : this.byJson,
    body: body ?? this.body,
  );
  TaskLineRow copyWithCompanion(TaskLinesCompanion data) {
    return TaskLineRow(
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
      byJson: data.byJson.present ? data.byJson.value : this.byJson,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskLineRow(')
          ..write('taskId: $taskId, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('byJson: $byJson, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(taskId, id, at, byJson, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskLineRow &&
          other.taskId == this.taskId &&
          other.id == this.id &&
          other.at == this.at &&
          other.byJson == this.byJson &&
          other.body == this.body);
}

class TaskLinesCompanion extends UpdateCompanion<TaskLineRow> {
  final Value<int> taskId;
  final Value<int> id;
  final Value<int> at;
  final Value<String?> byJson;
  final Value<String> body;
  final Value<int> rowid;
  const TaskLinesCompanion({
    this.taskId = const Value.absent(),
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.byJson = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TaskLinesCompanion.insert({
    required int taskId,
    required int id,
    required int at,
    this.byJson = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : taskId = Value(taskId),
       id = Value(id),
       at = Value(at);
  static Insertable<TaskLineRow> custom({
    Expression<int>? taskId,
    Expression<int>? id,
    Expression<int>? at,
    Expression<String>? byJson,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (taskId != null) 'task_id': taskId,
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (byJson != null) 'by_json': byJson,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TaskLinesCompanion copyWith({
    Value<int>? taskId,
    Value<int>? id,
    Value<int>? at,
    Value<String?>? byJson,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return TaskLinesCompanion(
      taskId: taskId ?? this.taskId,
      id: id ?? this.id,
      at: at ?? this.at,
      byJson: byJson ?? this.byJson,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (taskId.present) {
      map['task_id'] = Variable<int>(taskId.value);
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (byJson.present) {
      map['by_json'] = Variable<String>(byJson.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TaskLinesCompanion(')
          ..write('taskId: $taskId, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('byJson: $byJson, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReadMarksTable extends ReadMarks
    with TableInfo<$ReadMarksTable, ReadMarkRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadMarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readerKeyMeta = const VerificationMeta(
    'readerKey',
  );
  @override
  late final GeneratedColumn<String> readerKey = GeneratedColumn<String>(
    'reader_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readAtMeta = const VerificationMeta('readAt');
  @override
  late final GeneratedColumn<int> readAt = GeneratedColumn<int>(
    'read_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [scopeKey, readerKey, readAt, state];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'read_marks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadMarkRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('reader_key')) {
      context.handle(
        _readerKeyMeta,
        readerKey.isAcceptableOrUnknown(data['reader_key']!, _readerKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_readerKeyMeta);
    }
    if (data.containsKey('read_at')) {
      context.handle(
        _readAtMeta,
        readAt.isAcceptableOrUnknown(data['read_at']!, _readAtMeta),
      );
    } else if (isInserting) {
      context.missing(_readAtMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scopeKey, readerKey};
  @override
  ReadMarkRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadMarkRow(
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      readerKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reader_key'],
      )!,
      readAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_at'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
    );
  }

  @override
  $ReadMarksTable createAlias(String alias) {
    return $ReadMarksTable(attachedDatabase, alias);
  }
}

class ReadMarkRow extends DataClass implements Insertable<ReadMarkRow> {
  /// `g12`, `admin`, `a34`, `t812`.
  final String scopeKey;

  /// `owner`, `m7`, or `line:<id>` for an admin chat line's own state.
  final String readerKey;
  final int readAt;

  /// `read`, `delivered` (admin chat), or `` for plain read times.
  final String state;
  const ReadMarkRow({
    required this.scopeKey,
    required this.readerKey,
    required this.readAt,
    required this.state,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scope_key'] = Variable<String>(scopeKey);
    map['reader_key'] = Variable<String>(readerKey);
    map['read_at'] = Variable<int>(readAt);
    map['state'] = Variable<String>(state);
    return map;
  }

  ReadMarksCompanion toCompanion(bool nullToAbsent) {
    return ReadMarksCompanion(
      scopeKey: Value(scopeKey),
      readerKey: Value(readerKey),
      readAt: Value(readAt),
      state: Value(state),
    );
  }

  factory ReadMarkRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadMarkRow(
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      readerKey: serializer.fromJson<String>(json['readerKey']),
      readAt: serializer.fromJson<int>(json['readAt']),
      state: serializer.fromJson<String>(json['state']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scopeKey': serializer.toJson<String>(scopeKey),
      'readerKey': serializer.toJson<String>(readerKey),
      'readAt': serializer.toJson<int>(readAt),
      'state': serializer.toJson<String>(state),
    };
  }

  ReadMarkRow copyWith({
    String? scopeKey,
    String? readerKey,
    int? readAt,
    String? state,
  }) => ReadMarkRow(
    scopeKey: scopeKey ?? this.scopeKey,
    readerKey: readerKey ?? this.readerKey,
    readAt: readAt ?? this.readAt,
    state: state ?? this.state,
  );
  ReadMarkRow copyWithCompanion(ReadMarksCompanion data) {
    return ReadMarkRow(
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      readerKey: data.readerKey.present ? data.readerKey.value : this.readerKey,
      readAt: data.readAt.present ? data.readAt.value : this.readAt,
      state: data.state.present ? data.state.value : this.state,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadMarkRow(')
          ..write('scopeKey: $scopeKey, ')
          ..write('readerKey: $readerKey, ')
          ..write('readAt: $readAt, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scopeKey, readerKey, readAt, state);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadMarkRow &&
          other.scopeKey == this.scopeKey &&
          other.readerKey == this.readerKey &&
          other.readAt == this.readAt &&
          other.state == this.state);
}

class ReadMarksCompanion extends UpdateCompanion<ReadMarkRow> {
  final Value<String> scopeKey;
  final Value<String> readerKey;
  final Value<int> readAt;
  final Value<String> state;
  final Value<int> rowid;
  const ReadMarksCompanion({
    this.scopeKey = const Value.absent(),
    this.readerKey = const Value.absent(),
    this.readAt = const Value.absent(),
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadMarksCompanion.insert({
    required String scopeKey,
    required String readerKey,
    required int readAt,
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : scopeKey = Value(scopeKey),
       readerKey = Value(readerKey),
       readAt = Value(readAt);
  static Insertable<ReadMarkRow> custom({
    Expression<String>? scopeKey,
    Expression<String>? readerKey,
    Expression<int>? readAt,
    Expression<String>? state,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scopeKey != null) 'scope_key': scopeKey,
      if (readerKey != null) 'reader_key': readerKey,
      if (readAt != null) 'read_at': readAt,
      if (state != null) 'state': state,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadMarksCompanion copyWith({
    Value<String>? scopeKey,
    Value<String>? readerKey,
    Value<int>? readAt,
    Value<String>? state,
    Value<int>? rowid,
  }) {
    return ReadMarksCompanion(
      scopeKey: scopeKey ?? this.scopeKey,
      readerKey: readerKey ?? this.readerKey,
      readAt: readAt ?? this.readAt,
      state: state ?? this.state,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (readerKey.present) {
      map['reader_key'] = Variable<String>(readerKey.value);
    }
    if (readAt.present) {
      map['read_at'] = Variable<int>(readAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadMarksCompanion(')
          ..write('scopeKey: $scopeKey, ')
          ..write('readerKey: $readerKey, ')
          ..write('readAt: $readAt, ')
          ..write('state: $state, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<String> target = GeneratedColumn<String>(
    'target',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idempotencyMeta = const VerificationMeta(
    'idempotency',
  );
  @override
  late final GeneratedColumn<String> idempotency = GeneratedColumn<String>(
    'idempotency',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextTryAtMeta = const VerificationMeta(
    'nextTryAt',
  );
  @override
  late final GeneratedColumn<int> nextTryAt = GeneratedColumn<int>(
    'next_try_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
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
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('ready'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    seq,
    kind,
    target,
    payloadJson,
    idempotency,
    attempts,
    nextTryAt,
    lastError,
    createdAt,
    state,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('target')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['target']!, _targetMeta),
      );
    } else if (isInserting) {
      context.missing(_targetMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('idempotency')) {
      context.handle(
        _idempotencyMeta,
        idempotency.isAcceptableOrUnknown(
          data['idempotency']!,
          _idempotencyMeta,
        ),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_try_at')) {
      context.handle(
        _nextTryAtMeta,
        nextTryAt.isAcceptableOrUnknown(data['next_try_at']!, _nextTryAtMeta),
      );
    } else if (isInserting) {
      context.missing(_nextTryAtMeta);
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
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
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  OutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRow(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      idempotency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}idempotency'],
      ),
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextTryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_try_at'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxRow extends DataClass implements Insertable<OutboxRow> {
  final String opId;

  /// Order of creation; chat lines go out in this order per conversation.
  final int seq;

  /// `chat_line`, `admin_line`, `task_line`, `task_create`, `task_patch`,
  /// `task_action`.
  final String kind;

  /// `g12`, `admin`, `t812`, `tasks`.
  final String target;
  final String payloadJson;

  /// The `client_ref` / `client_id` / `if_rev` sent with it.
  final String? idempotency;
  final int attempts;
  final int nextTryAt;
  final String? lastError;
  final int createdAt;

  /// `ready`, `unsure` (sent, answer lost: read before retrying) or `failed`.
  final String state;
  const OutboxRow({
    required this.opId,
    required this.seq,
    required this.kind,
    required this.target,
    required this.payloadJson,
    this.idempotency,
    required this.attempts,
    required this.nextTryAt,
    this.lastError,
    required this.createdAt,
    required this.state,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['seq'] = Variable<int>(seq);
    map['kind'] = Variable<String>(kind);
    map['target'] = Variable<String>(target);
    map['payload_json'] = Variable<String>(payloadJson);
    if (!nullToAbsent || idempotency != null) {
      map['idempotency'] = Variable<String>(idempotency);
    }
    map['attempts'] = Variable<int>(attempts);
    map['next_try_at'] = Variable<int>(nextTryAt);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['state'] = Variable<String>(state);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      opId: Value(opId),
      seq: Value(seq),
      kind: Value(kind),
      target: Value(target),
      payloadJson: Value(payloadJson),
      idempotency: idempotency == null && nullToAbsent
          ? const Value.absent()
          : Value(idempotency),
      attempts: Value(attempts),
      nextTryAt: Value(nextTryAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
      state: Value(state),
    );
  }

  factory OutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRow(
      opId: serializer.fromJson<String>(json['opId']),
      seq: serializer.fromJson<int>(json['seq']),
      kind: serializer.fromJson<String>(json['kind']),
      target: serializer.fromJson<String>(json['target']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      idempotency: serializer.fromJson<String?>(json['idempotency']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextTryAt: serializer.fromJson<int>(json['nextTryAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      state: serializer.fromJson<String>(json['state']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'seq': serializer.toJson<int>(seq),
      'kind': serializer.toJson<String>(kind),
      'target': serializer.toJson<String>(target),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'idempotency': serializer.toJson<String?>(idempotency),
      'attempts': serializer.toJson<int>(attempts),
      'nextTryAt': serializer.toJson<int>(nextTryAt),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<int>(createdAt),
      'state': serializer.toJson<String>(state),
    };
  }

  OutboxRow copyWith({
    String? opId,
    int? seq,
    String? kind,
    String? target,
    String? payloadJson,
    Value<String?> idempotency = const Value.absent(),
    int? attempts,
    int? nextTryAt,
    Value<String?> lastError = const Value.absent(),
    int? createdAt,
    String? state,
  }) => OutboxRow(
    opId: opId ?? this.opId,
    seq: seq ?? this.seq,
    kind: kind ?? this.kind,
    target: target ?? this.target,
    payloadJson: payloadJson ?? this.payloadJson,
    idempotency: idempotency.present ? idempotency.value : this.idempotency,
    attempts: attempts ?? this.attempts,
    nextTryAt: nextTryAt ?? this.nextTryAt,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
    state: state ?? this.state,
  );
  OutboxRow copyWithCompanion(OutboxCompanion data) {
    return OutboxRow(
      opId: data.opId.present ? data.opId.value : this.opId,
      seq: data.seq.present ? data.seq.value : this.seq,
      kind: data.kind.present ? data.kind.value : this.kind,
      target: data.target.present ? data.target.value : this.target,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      idempotency: data.idempotency.present
          ? data.idempotency.value
          : this.idempotency,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextTryAt: data.nextTryAt.present ? data.nextTryAt.value : this.nextTryAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      state: data.state.present ? data.state.value : this.state,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRow(')
          ..write('opId: $opId, ')
          ..write('seq: $seq, ')
          ..write('kind: $kind, ')
          ..write('target: $target, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('idempotency: $idempotency, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    seq,
    kind,
    target,
    payloadJson,
    idempotency,
    attempts,
    nextTryAt,
    lastError,
    createdAt,
    state,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRow &&
          other.opId == this.opId &&
          other.seq == this.seq &&
          other.kind == this.kind &&
          other.target == this.target &&
          other.payloadJson == this.payloadJson &&
          other.idempotency == this.idempotency &&
          other.attempts == this.attempts &&
          other.nextTryAt == this.nextTryAt &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt &&
          other.state == this.state);
}

class OutboxCompanion extends UpdateCompanion<OutboxRow> {
  final Value<String> opId;
  final Value<int> seq;
  final Value<String> kind;
  final Value<String> target;
  final Value<String> payloadJson;
  final Value<String?> idempotency;
  final Value<int> attempts;
  final Value<int> nextTryAt;
  final Value<String?> lastError;
  final Value<int> createdAt;
  final Value<String> state;
  final Value<int> rowid;
  const OutboxCompanion({
    this.opId = const Value.absent(),
    this.seq = const Value.absent(),
    this.kind = const Value.absent(),
    this.target = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.idempotency = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OutboxCompanion.insert({
    required String opId,
    required int seq,
    required String kind,
    required String target,
    required String payloadJson,
    this.idempotency = const Value.absent(),
    this.attempts = const Value.absent(),
    required int nextTryAt,
    this.lastError = const Value.absent(),
    required int createdAt,
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       seq = Value(seq),
       kind = Value(kind),
       target = Value(target),
       payloadJson = Value(payloadJson),
       nextTryAt = Value(nextTryAt),
       createdAt = Value(createdAt);
  static Insertable<OutboxRow> custom({
    Expression<String>? opId,
    Expression<int>? seq,
    Expression<String>? kind,
    Expression<String>? target,
    Expression<String>? payloadJson,
    Expression<String>? idempotency,
    Expression<int>? attempts,
    Expression<int>? nextTryAt,
    Expression<String>? lastError,
    Expression<int>? createdAt,
    Expression<String>? state,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (seq != null) 'seq': seq,
      if (kind != null) 'kind': kind,
      if (target != null) 'target': target,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (idempotency != null) 'idempotency': idempotency,
      if (attempts != null) 'attempts': attempts,
      if (nextTryAt != null) 'next_try_at': nextTryAt,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (state != null) 'state': state,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OutboxCompanion copyWith({
    Value<String>? opId,
    Value<int>? seq,
    Value<String>? kind,
    Value<String>? target,
    Value<String>? payloadJson,
    Value<String?>? idempotency,
    Value<int>? attempts,
    Value<int>? nextTryAt,
    Value<String?>? lastError,
    Value<int>? createdAt,
    Value<String>? state,
    Value<int>? rowid,
  }) {
    return OutboxCompanion(
      opId: opId ?? this.opId,
      seq: seq ?? this.seq,
      kind: kind ?? this.kind,
      target: target ?? this.target,
      payloadJson: payloadJson ?? this.payloadJson,
      idempotency: idempotency ?? this.idempotency,
      attempts: attempts ?? this.attempts,
      nextTryAt: nextTryAt ?? this.nextTryAt,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      state: state ?? this.state,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (target.present) {
      map['target'] = Variable<String>(target.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (idempotency.present) {
      map['idempotency'] = Variable<String>(idempotency.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextTryAt.present) {
      map['next_try_at'] = Variable<int>(nextTryAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('opId: $opId, ')
          ..write('seq: $seq, ')
          ..write('kind: $kind, ')
          ..write('target: $target, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('idempotency: $idempotency, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeenEventsTable extends SeenEvents
    with TableInfo<$SeenEventsTable, SeenEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeenEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SeenEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
    );
  }

  @override
  $SeenEventsTable createAlias(String alias) {
    return $SeenEventsTable(attachedDatabase, alias);
  }
}

class SeenEventRow extends DataClass implements Insertable<SeenEventRow> {
  final String id;
  final int at;
  const SeenEventRow({required this.id, required this.at});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['at'] = Variable<int>(at);
    return map;
  }

  SeenEventsCompanion toCompanion(bool nullToAbsent) {
    return SeenEventsCompanion(id: Value(id), at: Value(at));
  }

  factory SeenEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenEventRow(
      id: serializer.fromJson<String>(json['id']),
      at: serializer.fromJson<int>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'at': serializer.toJson<int>(at),
    };
  }

  SeenEventRow copyWith({String? id, int? at}) =>
      SeenEventRow(id: id ?? this.id, at: at ?? this.at);
  SeenEventRow copyWithCompanion(SeenEventsCompanion data) {
    return SeenEventRow(
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenEventRow(')
          ..write('id: $id, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeenEventRow && other.id == this.id && other.at == this.at);
}

class SeenEventsCompanion extends UpdateCompanion<SeenEventRow> {
  final Value<String> id;
  final Value<int> at;
  final Value<int> rowid;
  const SeenEventsCompanion({
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenEventsCompanion.insert({
    required String id,
    required int at,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       at = Value(at);
  static Insertable<SeenEventRow> custom({
    Expression<String>? id,
    Expression<int>? at,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenEventsCompanion copyWith({
    Value<String>? id,
    Value<int>? at,
    Value<int>? rowid,
  }) {
    return SeenEventsCompanion(
      id: id ?? this.id,
      at: at ?? this.at,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenEventsCompanion(')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DraftsTable extends Drafts with TableInfo<$DraftsTable, DraftRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _targetKeyMeta = const VerificationMeta(
    'targetKey',
  );
  @override
  late final GeneratedColumn<String> targetKey = GeneratedColumn<String>(
    'target_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  List<GeneratedColumn> get $columns => [targetKey, body, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<DraftRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('target_key')) {
      context.handle(
        _targetKeyMeta,
        targetKey.isAcceptableOrUnknown(data['target_key']!, _targetKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_targetKeyMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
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
  Set<GeneratedColumn> get $primaryKey => {targetKey};
  @override
  DraftRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DraftRow(
      targetKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_key'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DraftsTable createAlias(String alias) {
    return $DraftsTable(attachedDatabase, alias);
  }
}

class DraftRow extends DataClass implements Insertable<DraftRow> {
  final String targetKey;
  final String body;
  final int updatedAt;
  const DraftRow({
    required this.targetKey,
    required this.body,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['target_key'] = Variable<String>(targetKey);
    map['body'] = Variable<String>(body);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DraftsCompanion toCompanion(bool nullToAbsent) {
    return DraftsCompanion(
      targetKey: Value(targetKey),
      body: Value(body),
      updatedAt: Value(updatedAt),
    );
  }

  factory DraftRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DraftRow(
      targetKey: serializer.fromJson<String>(json['targetKey']),
      body: serializer.fromJson<String>(json['body']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'targetKey': serializer.toJson<String>(targetKey),
      'body': serializer.toJson<String>(body),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  DraftRow copyWith({String? targetKey, String? body, int? updatedAt}) =>
      DraftRow(
        targetKey: targetKey ?? this.targetKey,
        body: body ?? this.body,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DraftRow copyWithCompanion(DraftsCompanion data) {
    return DraftRow(
      targetKey: data.targetKey.present ? data.targetKey.value : this.targetKey,
      body: data.body.present ? data.body.value : this.body,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DraftRow(')
          ..write('targetKey: $targetKey, ')
          ..write('body: $body, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(targetKey, body, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DraftRow &&
          other.targetKey == this.targetKey &&
          other.body == this.body &&
          other.updatedAt == this.updatedAt);
}

class DraftsCompanion extends UpdateCompanion<DraftRow> {
  final Value<String> targetKey;
  final Value<String> body;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const DraftsCompanion({
    this.targetKey = const Value.absent(),
    this.body = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DraftsCompanion.insert({
    required String targetKey,
    required String body,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : targetKey = Value(targetKey),
       body = Value(body),
       updatedAt = Value(updatedAt);
  static Insertable<DraftRow> custom({
    Expression<String>? targetKey,
    Expression<String>? body,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (targetKey != null) 'target_key': targetKey,
      if (body != null) 'body': body,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DraftsCompanion copyWith({
    Value<String>? targetKey,
    Value<String>? body,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return DraftsCompanion(
      targetKey: targetKey ?? this.targetKey,
      body: body ?? this.body,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (targetKey.present) {
      map['target_key'] = Variable<String>(targetKey.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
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
    return (StringBuffer('DraftsCompanion(')
          ..write('targetKey: $targetKey, ')
          ..write('body: $body, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ZinweDatabase extends GeneratedDatabase {
  _$ZinweDatabase(QueryExecutor e) : super(e);
  $ZinweDatabaseManager get managers => $ZinweDatabaseManager(this);
  late final $KvTable kv = $KvTable(this);
  late final $ConversationsTable conversations = $ConversationsTable(this);
  late final $LinesTable lines = $LinesTable(this);
  late final $PendingLinesTable pendingLines = $PendingLinesTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $PlacementsTable placements = $PlacementsTable(this);
  late final $TaskLinesTable taskLines = $TaskLinesTable(this);
  late final $ReadMarksTable readMarks = $ReadMarksTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $SeenEventsTable seenEvents = $SeenEventsTable(this);
  late final $DraftsTable drafts = $DraftsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    kv,
    conversations,
    lines,
    pendingLines,
    tasks,
    placements,
    taskLines,
    readMarks,
    outbox,
    seenEvents,
    drafts,
  ];
}

typedef $$KvTableCreateCompanionBuilder = KvCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$KvTableUpdateCompanionBuilder = KvCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$KvTableFilterComposer extends Composer<_$ZinweDatabase, $KvTable> {
  $$KvTableFilterComposer({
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

class $$KvTableOrderingComposer extends Composer<_$ZinweDatabase, $KvTable> {
  $$KvTableOrderingComposer({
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

class $$KvTableAnnotationComposer extends Composer<_$ZinweDatabase, $KvTable> {
  $$KvTableAnnotationComposer({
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

class $$KvTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $KvTable,
          KvRow,
          $$KvTableFilterComposer,
          $$KvTableOrderingComposer,
          $$KvTableAnnotationComposer,
          $$KvTableCreateCompanionBuilder,
          $$KvTableUpdateCompanionBuilder,
          (KvRow, BaseReferences<_$ZinweDatabase, $KvTable, KvRow>),
          KvRow,
          PrefetchHooks Function()
        > {
  $$KvTableTableManager(_$ZinweDatabase db, $KvTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KvTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KvTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KvTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => KvCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => KvCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KvTable, KvRow>(table),
                  BaseReferences<_$ZinweDatabase, $KvTable, KvRow>(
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

typedef $$KvTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $KvTable,
      KvRow,
      $$KvTableFilterComposer,
      $$KvTableOrderingComposer,
      $$KvTableAnnotationComposer,
      $$KvTableCreateCompanionBuilder,
      $$KvTableUpdateCompanionBuilder,
      (KvRow, BaseReferences<_$ZinweDatabase, $KvTable, KvRow>),
      KvRow,
      PrefetchHooks Function()
    >;
typedef $$ConversationsTableCreateCompanionBuilder =
    ConversationsCompanion Function({
      required String key,
      required String kind,
      Value<int?> convId,
      Value<String> title,
      Value<String?> pictureJson,
      Value<int> unread,
      Value<bool> muted,
      Value<bool> pinned,
      Value<String?> lastJson,
      required int heldAt,
      Value<int> heldEventId,
      Value<bool> active,
      Value<String> json,
      Value<int> rowid,
    });
typedef $$ConversationsTableUpdateCompanionBuilder =
    ConversationsCompanion Function({
      Value<String> key,
      Value<String> kind,
      Value<int?> convId,
      Value<String> title,
      Value<String?> pictureJson,
      Value<int> unread,
      Value<bool> muted,
      Value<bool> pinned,
      Value<String?> lastJson,
      Value<int> heldAt,
      Value<int> heldEventId,
      Value<bool> active,
      Value<String> json,
      Value<int> rowid,
    });

class $$ConversationsTableFilterComposer
    extends Composer<_$ZinweDatabase, $ConversationsTable> {
  $$ConversationsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get convId => $composableBuilder(
    column: $table.convId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pictureJson => $composableBuilder(
    column: $table.pictureJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unread => $composableBuilder(
    column: $table.unread,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastJson => $composableBuilder(
    column: $table.lastJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heldAt => $composableBuilder(
    column: $table.heldAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ConversationsTableOrderingComposer
    extends Composer<_$ZinweDatabase, $ConversationsTable> {
  $$ConversationsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get convId => $composableBuilder(
    column: $table.convId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pictureJson => $composableBuilder(
    column: $table.pictureJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unread => $composableBuilder(
    column: $table.unread,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get muted => $composableBuilder(
    column: $table.muted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastJson => $composableBuilder(
    column: $table.lastJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heldAt => $composableBuilder(
    column: $table.heldAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ConversationsTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $ConversationsTable> {
  $$ConversationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get convId =>
      $composableBuilder(column: $table.convId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get pictureJson => $composableBuilder(
    column: $table.pictureJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unread =>
      $composableBuilder(column: $table.unread, builder: (column) => column);

  GeneratedColumn<bool> get muted =>
      $composableBuilder(column: $table.muted, builder: (column) => column);

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<String> get lastJson =>
      $composableBuilder(column: $table.lastJson, builder: (column) => column);

  GeneratedColumn<int> get heldAt =>
      $composableBuilder(column: $table.heldAt, builder: (column) => column);

  GeneratedColumn<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);
}

class $$ConversationsTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $ConversationsTable,
          ConversationRow,
          $$ConversationsTableFilterComposer,
          $$ConversationsTableOrderingComposer,
          $$ConversationsTableAnnotationComposer,
          $$ConversationsTableCreateCompanionBuilder,
          $$ConversationsTableUpdateCompanionBuilder,
          (
            ConversationRow,
            BaseReferences<
              _$ZinweDatabase,
              $ConversationsTable,
              ConversationRow
            >,
          ),
          ConversationRow,
          PrefetchHooks Function()
        > {
  $$ConversationsTableTableManager(
    _$ZinweDatabase db,
    $ConversationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConversationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConversationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int?> convId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> pictureJson = const Value.absent(),
                Value<int> unread = const Value.absent(),
                Value<bool> muted = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<String?> lastJson = const Value.absent(),
                Value<int> heldAt = const Value.absent(),
                Value<int> heldEventId = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion(
                key: key,
                kind: kind,
                convId: convId,
                title: title,
                pictureJson: pictureJson,
                unread: unread,
                muted: muted,
                pinned: pinned,
                lastJson: lastJson,
                heldAt: heldAt,
                heldEventId: heldEventId,
                active: active,
                json: json,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String kind,
                Value<int?> convId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> pictureJson = const Value.absent(),
                Value<int> unread = const Value.absent(),
                Value<bool> muted = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<String?> lastJson = const Value.absent(),
                required int heldAt,
                Value<int> heldEventId = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion.insert(
                key: key,
                kind: kind,
                convId: convId,
                title: title,
                pictureJson: pictureJson,
                unread: unread,
                muted: muted,
                pinned: pinned,
                lastJson: lastJson,
                heldAt: heldAt,
                heldEventId: heldEventId,
                active: active,
                json: json,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConversationsTable, ConversationRow>(table),
                  BaseReferences<
                    _$ZinweDatabase,
                    $ConversationsTable,
                    ConversationRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ConversationsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $ConversationsTable,
      ConversationRow,
      $$ConversationsTableFilterComposer,
      $$ConversationsTableOrderingComposer,
      $$ConversationsTableAnnotationComposer,
      $$ConversationsTableCreateCompanionBuilder,
      $$ConversationsTableUpdateCompanionBuilder,
      (
        ConversationRow,
        BaseReferences<_$ZinweDatabase, $ConversationsTable, ConversationRow>,
      ),
      ConversationRow,
      PrefetchHooks Function()
    >;
typedef $$LinesTableCreateCompanionBuilder = LinesCompanion Function({
  required String convKey,
  required int id,
  required int at,
  Value<int?> editedAt,
  required int heldAt,
  Value<int> heldEventId,
  Value<String?> byJson,
  Value<String> body,
  Value<String?> replyToJson,
  Value<int?> taskId,
  Value<String?> fileJson,
  Value<String> via,
  Value<bool> deleted,
  Value<String?> seenByJson,
  Value<String> json,
  Value<int> rowid,
});
typedef $$LinesTableUpdateCompanionBuilder = LinesCompanion Function({
  Value<String> convKey,
  Value<int> id,
  Value<int> at,
  Value<int?> editedAt,
  Value<int> heldAt,
  Value<int> heldEventId,
  Value<String?> byJson,
  Value<String> body,
  Value<String?> replyToJson,
  Value<int?> taskId,
  Value<String?> fileJson,
  Value<String> via,
  Value<bool> deleted,
  Value<String?> seenByJson,
  Value<String> json,
  Value<int> rowid,
});

class $$LinesTableFilterComposer
    extends Composer<_$ZinweDatabase, $LinesTable> {
  $$LinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get convKey => $composableBuilder(
    column: $table.convKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heldAt => $composableBuilder(
    column: $table.heldAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get byJson => $composableBuilder(
    column: $table.byJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replyToJson => $composableBuilder(
    column: $table.replyToJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileJson => $composableBuilder(
    column: $table.fileJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get via => $composableBuilder(
    column: $table.via,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get seenByJson => $composableBuilder(
    column: $table.seenByJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LinesTableOrderingComposer
    extends Composer<_$ZinweDatabase, $LinesTable> {
  $$LinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get convKey => $composableBuilder(
    column: $table.convKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heldAt => $composableBuilder(
    column: $table.heldAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get byJson => $composableBuilder(
    column: $table.byJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replyToJson => $composableBuilder(
    column: $table.replyToJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileJson => $composableBuilder(
    column: $table.fileJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get via => $composableBuilder(
    column: $table.via,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get seenByJson => $composableBuilder(
    column: $table.seenByJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LinesTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $LinesTable> {
  $$LinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get convKey =>
      $composableBuilder(column: $table.convKey, builder: (column) => column);

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);

  GeneratedColumn<int> get heldAt =>
      $composableBuilder(column: $table.heldAt, builder: (column) => column);

  GeneratedColumn<int> get heldEventId => $composableBuilder(
    column: $table.heldEventId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get byJson =>
      $composableBuilder(column: $table.byJson, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get replyToJson => $composableBuilder(
    column: $table.replyToJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get fileJson =>
      $composableBuilder(column: $table.fileJson, builder: (column) => column);

  GeneratedColumn<String> get via =>
      $composableBuilder(column: $table.via, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get seenByJson => $composableBuilder(
    column: $table.seenByJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);
}

class $$LinesTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $LinesTable,
          LineRow,
          $$LinesTableFilterComposer,
          $$LinesTableOrderingComposer,
          $$LinesTableAnnotationComposer,
          $$LinesTableCreateCompanionBuilder,
          $$LinesTableUpdateCompanionBuilder,
          (LineRow, BaseReferences<_$ZinweDatabase, $LinesTable, LineRow>),
          LineRow,
          PrefetchHooks Function()
        > {
  $$LinesTableTableManager(_$ZinweDatabase db, $LinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> convKey = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<int?> editedAt = const Value.absent(),
                Value<int> heldAt = const Value.absent(),
                Value<int> heldEventId = const Value.absent(),
                Value<String?> byJson = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> replyToJson = const Value.absent(),
                Value<int?> taskId = const Value.absent(),
                Value<String?> fileJson = const Value.absent(),
                Value<String> via = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> seenByJson = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LinesCompanion(
                convKey: convKey,
                id: id,
                at: at,
                editedAt: editedAt,
                heldAt: heldAt,
                heldEventId: heldEventId,
                byJson: byJson,
                body: body,
                replyToJson: replyToJson,
                taskId: taskId,
                fileJson: fileJson,
                via: via,
                deleted: deleted,
                seenByJson: seenByJson,
                json: json,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String convKey,
                required int id,
                required int at,
                Value<int?> editedAt = const Value.absent(),
                required int heldAt,
                Value<int> heldEventId = const Value.absent(),
                Value<String?> byJson = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> replyToJson = const Value.absent(),
                Value<int?> taskId = const Value.absent(),
                Value<String?> fileJson = const Value.absent(),
                Value<String> via = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String?> seenByJson = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LinesCompanion.insert(
                convKey: convKey,
                id: id,
                at: at,
                editedAt: editedAt,
                heldAt: heldAt,
                heldEventId: heldEventId,
                byJson: byJson,
                body: body,
                replyToJson: replyToJson,
                taskId: taskId,
                fileJson: fileJson,
                via: via,
                deleted: deleted,
                seenByJson: seenByJson,
                json: json,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LinesTable, LineRow>(table),
                  BaseReferences<_$ZinweDatabase, $LinesTable, LineRow>(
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

typedef $$LinesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $LinesTable,
      LineRow,
      $$LinesTableFilterComposer,
      $$LinesTableOrderingComposer,
      $$LinesTableAnnotationComposer,
      $$LinesTableCreateCompanionBuilder,
      $$LinesTableUpdateCompanionBuilder,
      (LineRow, BaseReferences<_$ZinweDatabase, $LinesTable, LineRow>),
      LineRow,
      PrefetchHooks Function()
    >;
typedef $$PendingLinesTableCreateCompanionBuilder =
    PendingLinesCompanion Function({
      required String clientRef,
      required String convKey,
      Value<String> body,
      Value<int?> replyTo,
      Value<String> via,
      Value<String?> fileRef,
      required int createdAt,
      Value<String> state,
      Value<int> rowid,
    });
typedef $$PendingLinesTableUpdateCompanionBuilder =
    PendingLinesCompanion Function({
      Value<String> clientRef,
      Value<String> convKey,
      Value<String> body,
      Value<int?> replyTo,
      Value<String> via,
      Value<String?> fileRef,
      Value<int> createdAt,
      Value<String> state,
      Value<int> rowid,
    });

class $$PendingLinesTableFilterComposer
    extends Composer<_$ZinweDatabase, $PendingLinesTable> {
  $$PendingLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get clientRef => $composableBuilder(
    column: $table.clientRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get convKey => $composableBuilder(
    column: $table.convKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get replyTo => $composableBuilder(
    column: $table.replyTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get via => $composableBuilder(
    column: $table.via,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileRef => $composableBuilder(
    column: $table.fileRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingLinesTableOrderingComposer
    extends Composer<_$ZinweDatabase, $PendingLinesTable> {
  $$PendingLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get clientRef => $composableBuilder(
    column: $table.clientRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get convKey => $composableBuilder(
    column: $table.convKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get replyTo => $composableBuilder(
    column: $table.replyTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get via => $composableBuilder(
    column: $table.via,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileRef => $composableBuilder(
    column: $table.fileRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingLinesTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $PendingLinesTable> {
  $$PendingLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get clientRef =>
      $composableBuilder(column: $table.clientRef, builder: (column) => column);

  GeneratedColumn<String> get convKey =>
      $composableBuilder(column: $table.convKey, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get replyTo =>
      $composableBuilder(column: $table.replyTo, builder: (column) => column);

  GeneratedColumn<String> get via =>
      $composableBuilder(column: $table.via, builder: (column) => column);

  GeneratedColumn<String> get fileRef =>
      $composableBuilder(column: $table.fileRef, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);
}

class $$PendingLinesTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $PendingLinesTable,
          PendingLineRow,
          $$PendingLinesTableFilterComposer,
          $$PendingLinesTableOrderingComposer,
          $$PendingLinesTableAnnotationComposer,
          $$PendingLinesTableCreateCompanionBuilder,
          $$PendingLinesTableUpdateCompanionBuilder,
          (
            PendingLineRow,
            BaseReferences<_$ZinweDatabase, $PendingLinesTable, PendingLineRow>,
          ),
          PendingLineRow,
          PrefetchHooks Function()
        > {
  $$PendingLinesTableTableManager(_$ZinweDatabase db, $PendingLinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> clientRef = const Value.absent(),
                Value<String> convKey = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int?> replyTo = const Value.absent(),
                Value<String> via = const Value.absent(),
                Value<String?> fileRef = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingLinesCompanion(
                clientRef: clientRef,
                convKey: convKey,
                body: body,
                replyTo: replyTo,
                via: via,
                fileRef: fileRef,
                createdAt: createdAt,
                state: state,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String clientRef,
                required String convKey,
                Value<String> body = const Value.absent(),
                Value<int?> replyTo = const Value.absent(),
                Value<String> via = const Value.absent(),
                Value<String?> fileRef = const Value.absent(),
                required int createdAt,
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingLinesCompanion.insert(
                clientRef: clientRef,
                convKey: convKey,
                body: body,
                replyTo: replyTo,
                via: via,
                fileRef: fileRef,
                createdAt: createdAt,
                state: state,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingLinesTable, PendingLineRow>(table),
                  BaseReferences<
                    _$ZinweDatabase,
                    $PendingLinesTable,
                    PendingLineRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $PendingLinesTable,
      PendingLineRow,
      $$PendingLinesTableFilterComposer,
      $$PendingLinesTableOrderingComposer,
      $$PendingLinesTableAnnotationComposer,
      $$PendingLinesTableCreateCompanionBuilder,
      $$PendingLinesTableUpdateCompanionBuilder,
      (
        PendingLineRow,
        BaseReferences<_$ZinweDatabase, $PendingLinesTable, PendingLineRow>,
      ),
      PendingLineRow,
      PrefetchHooks Function()
    >;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  Value<int> id,
  required int rev,
  Value<String> kind,
  Value<String> status,
  Value<String> title,
  Value<String?> dueDate,
  Value<String?> dueTime,
  Value<String> priority,
  Value<int?> updatedAt,
  Value<int?> createdAt,
  Value<String?> json,
  Value<bool> tombstone,
  Value<String?> removedReason,
  required int storedAt,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<int> id,
  Value<int> rev,
  Value<String> kind,
  Value<String> status,
  Value<String> title,
  Value<String?> dueDate,
  Value<String?> dueTime,
  Value<String> priority,
  Value<int?> updatedAt,
  Value<int?> createdAt,
  Value<String?> json,
  Value<bool> tombstone,
  Value<String?> removedReason,
  Value<int> storedAt,
});

class $$TasksTableFilterComposer
    extends Composer<_$ZinweDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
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

  ColumnFilters<int> get rev => $composableBuilder(
    column: $table.rev,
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tombstone => $composableBuilder(
    column: $table.tombstone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get removedReason => $composableBuilder(
    column: $table.removedReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get storedAt => $composableBuilder(
    column: $table.storedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$ZinweDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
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

  ColumnOrderings<int> get rev => $composableBuilder(
    column: $table.rev,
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tombstone => $composableBuilder(
    column: $table.tombstone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get removedReason => $composableBuilder(
    column: $table.removedReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get storedAt => $composableBuilder(
    column: $table.storedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get rev =>
      $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get dueTime =>
      $composableBuilder(column: $table.dueTime, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);

  GeneratedColumn<bool> get tombstone =>
      $composableBuilder(column: $table.tombstone, builder: (column) => column);

  GeneratedColumn<String> get removedReason => $composableBuilder(
    column: $table.removedReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get storedAt =>
      $composableBuilder(column: $table.storedAt, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $TasksTable,
          TaskRow,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (TaskRow, BaseReferences<_$ZinweDatabase, $TasksTable, TaskRow>),
          TaskRow,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$ZinweDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<String?> dueTime = const Value.absent(),
                Value<String> priority = const Value.absent(),
                Value<int?> updatedAt = const Value.absent(),
                Value<int?> createdAt = const Value.absent(),
                Value<String?> json = const Value.absent(),
                Value<bool> tombstone = const Value.absent(),
                Value<String?> removedReason = const Value.absent(),
                Value<int> storedAt = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                rev: rev,
                kind: kind,
                status: status,
                title: title,
                dueDate: dueDate,
                dueTime: dueTime,
                priority: priority,
                updatedAt: updatedAt,
                createdAt: createdAt,
                json: json,
                tombstone: tombstone,
                removedReason: removedReason,
                storedAt: storedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int rev,
                Value<String> kind = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<String?> dueTime = const Value.absent(),
                Value<String> priority = const Value.absent(),
                Value<int?> updatedAt = const Value.absent(),
                Value<int?> createdAt = const Value.absent(),
                Value<String?> json = const Value.absent(),
                Value<bool> tombstone = const Value.absent(),
                Value<String?> removedReason = const Value.absent(),
                required int storedAt,
              }) => TasksCompanion.insert(
                id: id,
                rev: rev,
                kind: kind,
                status: status,
                title: title,
                dueDate: dueDate,
                dueTime: dueTime,
                priority: priority,
                updatedAt: updatedAt,
                createdAt: createdAt,
                json: json,
                tombstone: tombstone,
                removedReason: removedReason,
                storedAt: storedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, TaskRow>(table),
                  BaseReferences<_$ZinweDatabase, $TasksTable, TaskRow>(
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

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $TasksTable,
      TaskRow,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (TaskRow, BaseReferences<_$ZinweDatabase, $TasksTable, TaskRow>),
      TaskRow,
      PrefetchHooks Function()
    >;
typedef $$PlacementsTableCreateCompanionBuilder = PlacementsCompanion Function({
  Value<int> taskId,
  required String board,
  Value<double?> rank,
  required int updatedAt,
});
typedef $$PlacementsTableUpdateCompanionBuilder = PlacementsCompanion Function({
  Value<int> taskId,
  Value<String> board,
  Value<double?> rank,
  Value<int> updatedAt,
});

class $$PlacementsTableFilterComposer
    extends Composer<_$ZinweDatabase, $PlacementsTable> {
  $$PlacementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get board => $composableBuilder(
    column: $table.board,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlacementsTableOrderingComposer
    extends Composer<_$ZinweDatabase, $PlacementsTable> {
  $$PlacementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get board => $composableBuilder(
    column: $table.board,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlacementsTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $PlacementsTable> {
  $$PlacementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get board =>
      $composableBuilder(column: $table.board, builder: (column) => column);

  GeneratedColumn<double> get rank =>
      $composableBuilder(column: $table.rank, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlacementsTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $PlacementsTable,
          PlacementRow,
          $$PlacementsTableFilterComposer,
          $$PlacementsTableOrderingComposer,
          $$PlacementsTableAnnotationComposer,
          $$PlacementsTableCreateCompanionBuilder,
          $$PlacementsTableUpdateCompanionBuilder,
          (
            PlacementRow,
            BaseReferences<_$ZinweDatabase, $PlacementsTable, PlacementRow>,
          ),
          PlacementRow,
          PrefetchHooks Function()
        > {
  $$PlacementsTableTableManager(_$ZinweDatabase db, $PlacementsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlacementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlacementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlacementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> taskId = const Value.absent(),
                Value<String> board = const Value.absent(),
                Value<double?> rank = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
              }) => PlacementsCompanion(
                taskId: taskId,
                board: board,
                rank: rank,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> taskId = const Value.absent(),
                required String board,
                Value<double?> rank = const Value.absent(),
                required int updatedAt,
              }) => PlacementsCompanion.insert(
                taskId: taskId,
                board: board,
                rank: rank,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlacementsTable, PlacementRow>(table),
                  BaseReferences<
                    _$ZinweDatabase,
                    $PlacementsTable,
                    PlacementRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlacementsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $PlacementsTable,
      PlacementRow,
      $$PlacementsTableFilterComposer,
      $$PlacementsTableOrderingComposer,
      $$PlacementsTableAnnotationComposer,
      $$PlacementsTableCreateCompanionBuilder,
      $$PlacementsTableUpdateCompanionBuilder,
      (
        PlacementRow,
        BaseReferences<_$ZinweDatabase, $PlacementsTable, PlacementRow>,
      ),
      PlacementRow,
      PrefetchHooks Function()
    >;
typedef $$TaskLinesTableCreateCompanionBuilder = TaskLinesCompanion Function({
  required int taskId,
  required int id,
  required int at,
  Value<String?> byJson,
  Value<String> body,
  Value<int> rowid,
});
typedef $$TaskLinesTableUpdateCompanionBuilder = TaskLinesCompanion Function({
  Value<int> taskId,
  Value<int> id,
  Value<int> at,
  Value<String?> byJson,
  Value<String> body,
  Value<int> rowid,
});

class $$TaskLinesTableFilterComposer
    extends Composer<_$ZinweDatabase, $TaskLinesTable> {
  $$TaskLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get byJson => $composableBuilder(
    column: $table.byJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TaskLinesTableOrderingComposer
    extends Composer<_$ZinweDatabase, $TaskLinesTable> {
  $$TaskLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get byJson => $composableBuilder(
    column: $table.byJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TaskLinesTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $TaskLinesTable> {
  $$TaskLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<String> get byJson =>
      $composableBuilder(column: $table.byJson, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$TaskLinesTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $TaskLinesTable,
          TaskLineRow,
          $$TaskLinesTableFilterComposer,
          $$TaskLinesTableOrderingComposer,
          $$TaskLinesTableAnnotationComposer,
          $$TaskLinesTableCreateCompanionBuilder,
          $$TaskLinesTableUpdateCompanionBuilder,
          (
            TaskLineRow,
            BaseReferences<_$ZinweDatabase, $TaskLinesTable, TaskLineRow>,
          ),
          TaskLineRow,
          PrefetchHooks Function()
        > {
  $$TaskLinesTableTableManager(_$ZinweDatabase db, $TaskLinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TaskLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TaskLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TaskLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> taskId = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<String?> byJson = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskLinesCompanion(
                taskId: taskId,
                id: id,
                at: at,
                byJson: byJson,
                body: body,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int taskId,
                required int id,
                required int at,
                Value<String?> byJson = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskLinesCompanion.insert(
                taskId: taskId,
                id: id,
                at: at,
                byJson: byJson,
                body: body,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TaskLinesTable, TaskLineRow>(table),
                  BaseReferences<_$ZinweDatabase, $TaskLinesTable, TaskLineRow>(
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

typedef $$TaskLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $TaskLinesTable,
      TaskLineRow,
      $$TaskLinesTableFilterComposer,
      $$TaskLinesTableOrderingComposer,
      $$TaskLinesTableAnnotationComposer,
      $$TaskLinesTableCreateCompanionBuilder,
      $$TaskLinesTableUpdateCompanionBuilder,
      (
        TaskLineRow,
        BaseReferences<_$ZinweDatabase, $TaskLinesTable, TaskLineRow>,
      ),
      TaskLineRow,
      PrefetchHooks Function()
    >;
typedef $$ReadMarksTableCreateCompanionBuilder = ReadMarksCompanion Function({
  required String scopeKey,
  required String readerKey,
  required int readAt,
  Value<String> state,
  Value<int> rowid,
});
typedef $$ReadMarksTableUpdateCompanionBuilder = ReadMarksCompanion Function({
  Value<String> scopeKey,
  Value<String> readerKey,
  Value<int> readAt,
  Value<String> state,
  Value<int> rowid,
});

class $$ReadMarksTableFilterComposer
    extends Composer<_$ZinweDatabase, $ReadMarksTable> {
  $$ReadMarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readerKey => $composableBuilder(
    column: $table.readerKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadMarksTableOrderingComposer
    extends Composer<_$ZinweDatabase, $ReadMarksTable> {
  $$ReadMarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readerKey => $composableBuilder(
    column: $table.readerKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadMarksTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $ReadMarksTable> {
  $$ReadMarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get readerKey =>
      $composableBuilder(column: $table.readerKey, builder: (column) => column);

  GeneratedColumn<int> get readAt =>
      $composableBuilder(column: $table.readAt, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);
}

class $$ReadMarksTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $ReadMarksTable,
          ReadMarkRow,
          $$ReadMarksTableFilterComposer,
          $$ReadMarksTableOrderingComposer,
          $$ReadMarksTableAnnotationComposer,
          $$ReadMarksTableCreateCompanionBuilder,
          $$ReadMarksTableUpdateCompanionBuilder,
          (
            ReadMarkRow,
            BaseReferences<_$ZinweDatabase, $ReadMarksTable, ReadMarkRow>,
          ),
          ReadMarkRow,
          PrefetchHooks Function()
        > {
  $$ReadMarksTableTableManager(_$ZinweDatabase db, $ReadMarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadMarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadMarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadMarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> scopeKey = const Value.absent(),
                Value<String> readerKey = const Value.absent(),
                Value<int> readAt = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadMarksCompanion(
                scopeKey: scopeKey,
                readerKey: readerKey,
                readAt: readAt,
                state: state,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String scopeKey,
                required String readerKey,
                required int readAt,
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadMarksCompanion.insert(
                scopeKey: scopeKey,
                readerKey: readerKey,
                readAt: readAt,
                state: state,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadMarksTable, ReadMarkRow>(table),
                  BaseReferences<_$ZinweDatabase, $ReadMarksTable, ReadMarkRow>(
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

typedef $$ReadMarksTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $ReadMarksTable,
      ReadMarkRow,
      $$ReadMarksTableFilterComposer,
      $$ReadMarksTableOrderingComposer,
      $$ReadMarksTableAnnotationComposer,
      $$ReadMarksTableCreateCompanionBuilder,
      $$ReadMarksTableUpdateCompanionBuilder,
      (
        ReadMarkRow,
        BaseReferences<_$ZinweDatabase, $ReadMarksTable, ReadMarkRow>,
      ),
      ReadMarkRow,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableCreateCompanionBuilder = OutboxCompanion Function({
  required String opId,
  required int seq,
  required String kind,
  required String target,
  required String payloadJson,
  Value<String?> idempotency,
  Value<int> attempts,
  required int nextTryAt,
  Value<String?> lastError,
  required int createdAt,
  Value<String> state,
  Value<int> rowid,
});
typedef $$OutboxTableUpdateCompanionBuilder = OutboxCompanion Function({
  Value<String> opId,
  Value<int> seq,
  Value<String> kind,
  Value<String> target,
  Value<String> payloadJson,
  Value<String?> idempotency,
  Value<int> attempts,
  Value<int> nextTryAt,
  Value<String?> lastError,
  Value<int> createdAt,
  Value<String> state,
  Value<int> rowid,
});

class $$OutboxTableFilterComposer
    extends Composer<_$ZinweDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idempotency => $composableBuilder(
    column: $table.idempotency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$ZinweDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idempotency => $composableBuilder(
    column: $table.idempotency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get idempotency => $composableBuilder(
    column: $table.idempotency,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextTryAt =>
      $composableBuilder(column: $table.nextTryAt, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $OutboxTable,
          OutboxRow,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxRow, BaseReferences<_$ZinweDatabase, $OutboxTable, OutboxRow>),
          OutboxRow,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$ZinweDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> target = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String?> idempotency = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> nextTryAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OutboxCompanion(
                opId: opId,
                seq: seq,
                kind: kind,
                target: target,
                payloadJson: payloadJson,
                idempotency: idempotency,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastError: lastError,
                createdAt: createdAt,
                state: state,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required int seq,
                required String kind,
                required String target,
                required String payloadJson,
                Value<String?> idempotency = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                required int nextTryAt,
                Value<String?> lastError = const Value.absent(),
                required int createdAt,
                Value<String> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OutboxCompanion.insert(
                opId: opId,
                seq: seq,
                kind: kind,
                target: target,
                payloadJson: payloadJson,
                idempotency: idempotency,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastError: lastError,
                createdAt: createdAt,
                state: state,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxRow>(table),
                  BaseReferences<_$ZinweDatabase, $OutboxTable, OutboxRow>(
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

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $OutboxTable,
      OutboxRow,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxRow, BaseReferences<_$ZinweDatabase, $OutboxTable, OutboxRow>),
      OutboxRow,
      PrefetchHooks Function()
    >;
typedef $$SeenEventsTableCreateCompanionBuilder = SeenEventsCompanion Function({
  required String id,
  required int at,
  Value<int> rowid,
});
typedef $$SeenEventsTableUpdateCompanionBuilder = SeenEventsCompanion Function({
  Value<String> id,
  Value<int> at,
  Value<int> rowid,
});

class $$SeenEventsTableFilterComposer
    extends Composer<_$ZinweDatabase, $SeenEventsTable> {
  $$SeenEventsTableFilterComposer({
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

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeenEventsTableOrderingComposer
    extends Composer<_$ZinweDatabase, $SeenEventsTable> {
  $$SeenEventsTableOrderingComposer({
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

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeenEventsTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $SeenEventsTable> {
  $$SeenEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$SeenEventsTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $SeenEventsTable,
          SeenEventRow,
          $$SeenEventsTableFilterComposer,
          $$SeenEventsTableOrderingComposer,
          $$SeenEventsTableAnnotationComposer,
          $$SeenEventsTableCreateCompanionBuilder,
          $$SeenEventsTableUpdateCompanionBuilder,
          (
            SeenEventRow,
            BaseReferences<_$ZinweDatabase, $SeenEventsTable, SeenEventRow>,
          ),
          SeenEventRow,
          PrefetchHooks Function()
        > {
  $$SeenEventsTableTableManager(_$ZinweDatabase db, $SeenEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeenEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeenEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeenEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> at = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SeenEventsCompanion(id: id, at: at, rowid: rowid),
          createCompanionCallback: ({
            required String id,
            required int at,
            Value<int> rowid = const Value.absent(),
          }) => SeenEventsCompanion.insert(id: id, at: at, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeenEventsTable, SeenEventRow>(table),
                  BaseReferences<
                    _$ZinweDatabase,
                    $SeenEventsTable,
                    SeenEventRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $SeenEventsTable,
      SeenEventRow,
      $$SeenEventsTableFilterComposer,
      $$SeenEventsTableOrderingComposer,
      $$SeenEventsTableAnnotationComposer,
      $$SeenEventsTableCreateCompanionBuilder,
      $$SeenEventsTableUpdateCompanionBuilder,
      (
        SeenEventRow,
        BaseReferences<_$ZinweDatabase, $SeenEventsTable, SeenEventRow>,
      ),
      SeenEventRow,
      PrefetchHooks Function()
    >;
typedef $$DraftsTableCreateCompanionBuilder = DraftsCompanion Function({
  required String targetKey,
  required String body,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$DraftsTableUpdateCompanionBuilder = DraftsCompanion Function({
  Value<String> targetKey,
  Value<String> body,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$DraftsTableFilterComposer
    extends Composer<_$ZinweDatabase, $DraftsTable> {
  $$DraftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get targetKey => $composableBuilder(
    column: $table.targetKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DraftsTableOrderingComposer
    extends Composer<_$ZinweDatabase, $DraftsTable> {
  $$DraftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get targetKey => $composableBuilder(
    column: $table.targetKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DraftsTableAnnotationComposer
    extends Composer<_$ZinweDatabase, $DraftsTable> {
  $$DraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get targetKey =>
      $composableBuilder(column: $table.targetKey, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DraftsTableTableManager
    extends
        RootTableManager<
          _$ZinweDatabase,
          $DraftsTable,
          DraftRow,
          $$DraftsTableFilterComposer,
          $$DraftsTableOrderingComposer,
          $$DraftsTableAnnotationComposer,
          $$DraftsTableCreateCompanionBuilder,
          $$DraftsTableUpdateCompanionBuilder,
          (DraftRow, BaseReferences<_$ZinweDatabase, $DraftsTable, DraftRow>),
          DraftRow,
          PrefetchHooks Function()
        > {
  $$DraftsTableTableManager(_$ZinweDatabase db, $DraftsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DraftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DraftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DraftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> targetKey = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DraftsCompanion(
                targetKey: targetKey,
                body: body,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String targetKey,
                required String body,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DraftsCompanion.insert(
                targetKey: targetKey,
                body: body,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DraftsTable, DraftRow>(table),
                  BaseReferences<_$ZinweDatabase, $DraftsTable, DraftRow>(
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

typedef $$DraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZinweDatabase,
      $DraftsTable,
      DraftRow,
      $$DraftsTableFilterComposer,
      $$DraftsTableOrderingComposer,
      $$DraftsTableAnnotationComposer,
      $$DraftsTableCreateCompanionBuilder,
      $$DraftsTableUpdateCompanionBuilder,
      (DraftRow, BaseReferences<_$ZinweDatabase, $DraftsTable, DraftRow>),
      DraftRow,
      PrefetchHooks Function()
    >;

class $ZinweDatabaseManager {
  final _$ZinweDatabase _db;
  $ZinweDatabaseManager(this._db);
  $$KvTableTableManager get kv => $$KvTableTableManager(_db, _db.kv);
  $$ConversationsTableTableManager get conversations =>
      $$ConversationsTableTableManager(_db, _db.conversations);
  $$LinesTableTableManager get lines =>
      $$LinesTableTableManager(_db, _db.lines);
  $$PendingLinesTableTableManager get pendingLines =>
      $$PendingLinesTableTableManager(_db, _db.pendingLines);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$PlacementsTableTableManager get placements =>
      $$PlacementsTableTableManager(_db, _db.placements);
  $$TaskLinesTableTableManager get taskLines =>
      $$TaskLinesTableTableManager(_db, _db.taskLines);
  $$ReadMarksTableTableManager get readMarks =>
      $$ReadMarksTableTableManager(_db, _db.readMarks);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$SeenEventsTableTableManager get seenEvents =>
      $$SeenEventsTableTableManager(_db, _db.seenEvents);
  $$DraftsTableTableManager get drafts =>
      $$DraftsTableTableManager(_db, _db.drafts);
}
