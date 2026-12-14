// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_database.dart';

// ignore_for_file: type=lint
class $ApiCacheEntriesTable extends ApiCacheEntries
    with TableInfo<$ApiCacheEntriesTable, ApiCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ApiCacheEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userScopeMeta = const VerificationMeta(
    'userScope',
  );
  @override
  late final GeneratedColumn<String> userScope = GeneratedColumn<String>(
    'user_scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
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
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<int> expiresAt = GeneratedColumn<int>(
    'expires_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    cacheKey,
    userScope,
    path,
    body,
    fetchedAt,
    expiresAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'api_cache_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ApiCacheEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('user_scope')) {
      context.handle(
        _userScopeMeta,
        userScope.isAcceptableOrUnknown(data['user_scope']!, _userScopeMeta),
      );
    } else if (isInserting) {
      context.missing(_userScopeMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  ApiCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ApiCacheEntry(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      userScope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_scope'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expires_at'],
      ),
    );
  }

  @override
  $ApiCacheEntriesTable createAlias(String alias) {
    return $ApiCacheEntriesTable(attachedDatabase, alias);
  }
}

class ApiCacheEntry extends DataClass implements Insertable<ApiCacheEntry> {
  final String cacheKey;
  final String userScope;
  final String path;
  final String body;
  final int fetchedAt;
  final int? expiresAt;
  const ApiCacheEntry({
    required this.cacheKey,
    required this.userScope,
    required this.path,
    required this.body,
    required this.fetchedAt,
    this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['user_scope'] = Variable<String>(userScope);
    map['path'] = Variable<String>(path);
    map['body'] = Variable<String>(body);
    map['fetched_at'] = Variable<int>(fetchedAt);
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<int>(expiresAt);
    }
    return map;
  }

  ApiCacheEntriesCompanion toCompanion(bool nullToAbsent) {
    return ApiCacheEntriesCompanion(
      cacheKey: Value(cacheKey),
      userScope: Value(userScope),
      path: Value(path),
      body: Value(body),
      fetchedAt: Value(fetchedAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
    );
  }

  factory ApiCacheEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ApiCacheEntry(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      userScope: serializer.fromJson<String>(json['userScope']),
      path: serializer.fromJson<String>(json['path']),
      body: serializer.fromJson<String>(json['body']),
      fetchedAt: serializer.fromJson<int>(json['fetchedAt']),
      expiresAt: serializer.fromJson<int?>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'userScope': serializer.toJson<String>(userScope),
      'path': serializer.toJson<String>(path),
      'body': serializer.toJson<String>(body),
      'fetchedAt': serializer.toJson<int>(fetchedAt),
      'expiresAt': serializer.toJson<int?>(expiresAt),
    };
  }

  ApiCacheEntry copyWith({
    String? cacheKey,
    String? userScope,
    String? path,
    String? body,
    int? fetchedAt,
    Value<int?> expiresAt = const Value.absent(),
  }) => ApiCacheEntry(
    cacheKey: cacheKey ?? this.cacheKey,
    userScope: userScope ?? this.userScope,
    path: path ?? this.path,
    body: body ?? this.body,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
  );
  ApiCacheEntry copyWithCompanion(ApiCacheEntriesCompanion data) {
    return ApiCacheEntry(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      userScope: data.userScope.present ? data.userScope.value : this.userScope,
      path: data.path.present ? data.path.value : this.path,
      body: data.body.present ? data.body.value : this.body,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ApiCacheEntry(')
          ..write('cacheKey: $cacheKey, ')
          ..write('userScope: $userScope, ')
          ..write('path: $path, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(cacheKey, userScope, path, body, fetchedAt, expiresAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ApiCacheEntry &&
          other.cacheKey == this.cacheKey &&
          other.userScope == this.userScope &&
          other.path == this.path &&
          other.body == this.body &&
          other.fetchedAt == this.fetchedAt &&
          other.expiresAt == this.expiresAt);
}

class ApiCacheEntriesCompanion extends UpdateCompanion<ApiCacheEntry> {
  final Value<String> cacheKey;
  final Value<String> userScope;
  final Value<String> path;
  final Value<String> body;
  final Value<int> fetchedAt;
  final Value<int?> expiresAt;
  final Value<int> rowid;
  const ApiCacheEntriesCompanion({
    this.cacheKey = const Value.absent(),
    this.userScope = const Value.absent(),
    this.path = const Value.absent(),
    this.body = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ApiCacheEntriesCompanion.insert({
    required String cacheKey,
    required String userScope,
    required String path,
    required String body,
    required int fetchedAt,
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       userScope = Value(userScope),
       path = Value(path),
       body = Value(body),
       fetchedAt = Value(fetchedAt);
  static Insertable<ApiCacheEntry> custom({
    Expression<String>? cacheKey,
    Expression<String>? userScope,
    Expression<String>? path,
    Expression<String>? body,
    Expression<int>? fetchedAt,
    Expression<int>? expiresAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (userScope != null) 'user_scope': userScope,
      if (path != null) 'path': path,
      if (body != null) 'body': body,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ApiCacheEntriesCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? userScope,
    Value<String>? path,
    Value<String>? body,
    Value<int>? fetchedAt,
    Value<int?>? expiresAt,
    Value<int>? rowid,
  }) {
    return ApiCacheEntriesCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      userScope: userScope ?? this.userScope,
      path: path ?? this.path,
      body: body ?? this.body,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (userScope.present) {
      map['user_scope'] = Variable<String>(userScope.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(fetchedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<int>(expiresAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ApiCacheEntriesCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('userScope: $userScope, ')
          ..write('path: $path, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedProductEntriesTable extends CachedProductEntries
    with TableInfo<$CachedProductEntriesTable, CachedProduct> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedProductEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _productIdMeta = const VerificationMeta(
    'productId',
  );
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
    'product_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  List<GeneratedColumn> get $columns => [productId, payload, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_product_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedProduct> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('product_id')) {
      context.handle(
        _productIdMeta,
        productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta),
      );
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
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
  Set<GeneratedColumn> get $primaryKey => {productId};
  @override
  CachedProduct map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedProduct(
      productId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CachedProductEntriesTable createAlias(String alias) {
    return $CachedProductEntriesTable(attachedDatabase, alias);
  }
}

class CachedProduct extends DataClass implements Insertable<CachedProduct> {
  final String productId;
  final String payload;
  final int updatedAt;
  const CachedProduct({
    required this.productId,
    required this.payload,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['product_id'] = Variable<String>(productId);
    map['payload'] = Variable<String>(payload);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  CachedProductEntriesCompanion toCompanion(bool nullToAbsent) {
    return CachedProductEntriesCompanion(
      productId: Value(productId),
      payload: Value(payload),
      updatedAt: Value(updatedAt),
    );
  }

  factory CachedProduct.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedProduct(
      productId: serializer.fromJson<String>(json['productId']),
      payload: serializer.fromJson<String>(json['payload']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'productId': serializer.toJson<String>(productId),
      'payload': serializer.toJson<String>(payload),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  CachedProduct copyWith({
    String? productId,
    String? payload,
    int? updatedAt,
  }) => CachedProduct(
    productId: productId ?? this.productId,
    payload: payload ?? this.payload,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CachedProduct copyWithCompanion(CachedProductEntriesCompanion data) {
    return CachedProduct(
      productId: data.productId.present ? data.productId.value : this.productId,
      payload: data.payload.present ? data.payload.value : this.payload,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedProduct(')
          ..write('productId: $productId, ')
          ..write('payload: $payload, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(productId, payload, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedProduct &&
          other.productId == this.productId &&
          other.payload == this.payload &&
          other.updatedAt == this.updatedAt);
}

class CachedProductEntriesCompanion extends UpdateCompanion<CachedProduct> {
  final Value<String> productId;
  final Value<String> payload;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const CachedProductEntriesCompanion({
    this.productId = const Value.absent(),
    this.payload = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedProductEntriesCompanion.insert({
    required String productId,
    required String payload,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : productId = Value(productId),
       payload = Value(payload),
       updatedAt = Value(updatedAt);
  static Insertable<CachedProduct> custom({
    Expression<String>? productId,
    Expression<String>? payload,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (productId != null) 'product_id': productId,
      if (payload != null) 'payload': payload,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedProductEntriesCompanion copyWith({
    Value<String>? productId,
    Value<String>? payload,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return CachedProductEntriesCompanion(
      productId: productId ?? this.productId,
      payload: payload ?? this.payload,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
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
    return (StringBuffer('CachedProductEntriesCompanion(')
          ..write('productId: $productId, ')
          ..write('payload: $payload, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalCartItemEntriesTable extends LocalCartItemEntries
    with TableInfo<$LocalCartItemEntriesTable, LocalCartItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalCartItemEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userScopeMeta = const VerificationMeta(
    'userScope',
  );
  @override
  late final GeneratedColumn<String> userScope = GeneratedColumn<String>(
    'user_scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _productIdMeta = const VerificationMeta(
    'productId',
  );
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
    'product_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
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
  static const VerificationMeta _productPayloadMeta = const VerificationMeta(
    'productPayload',
  );
  @override
  late final GeneratedColumn<String> productPayload = GeneratedColumn<String>(
    'product_payload',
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
  List<GeneratedColumn> get $columns => [
    userScope,
    productId,
    quantity,
    position,
    productPayload,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_cart_item_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCartItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_scope')) {
      context.handle(
        _userScopeMeta,
        userScope.isAcceptableOrUnknown(data['user_scope']!, _userScopeMeta),
      );
    } else if (isInserting) {
      context.missing(_userScopeMeta);
    }
    if (data.containsKey('product_id')) {
      context.handle(
        _productIdMeta,
        productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta),
      );
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('product_payload')) {
      context.handle(
        _productPayloadMeta,
        productPayload.isAcceptableOrUnknown(
          data['product_payload']!,
          _productPayloadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_productPayloadMeta);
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
  Set<GeneratedColumn> get $primaryKey => {userScope, productId};
  @override
  LocalCartItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCartItem(
      userScope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_scope'],
      )!,
      productId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_id'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      productPayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_payload'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalCartItemEntriesTable createAlias(String alias) {
    return $LocalCartItemEntriesTable(attachedDatabase, alias);
  }
}

class LocalCartItem extends DataClass implements Insertable<LocalCartItem> {
  final String userScope;
  final String productId;
  final int quantity;
  final int position;
  final String productPayload;
  final int updatedAt;
  const LocalCartItem({
    required this.userScope,
    required this.productId,
    required this.quantity,
    required this.position,
    required this.productPayload,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_scope'] = Variable<String>(userScope);
    map['product_id'] = Variable<String>(productId);
    map['quantity'] = Variable<int>(quantity);
    map['position'] = Variable<int>(position);
    map['product_payload'] = Variable<String>(productPayload);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LocalCartItemEntriesCompanion toCompanion(bool nullToAbsent) {
    return LocalCartItemEntriesCompanion(
      userScope: Value(userScope),
      productId: Value(productId),
      quantity: Value(quantity),
      position: Value(position),
      productPayload: Value(productPayload),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalCartItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCartItem(
      userScope: serializer.fromJson<String>(json['userScope']),
      productId: serializer.fromJson<String>(json['productId']),
      quantity: serializer.fromJson<int>(json['quantity']),
      position: serializer.fromJson<int>(json['position']),
      productPayload: serializer.fromJson<String>(json['productPayload']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userScope': serializer.toJson<String>(userScope),
      'productId': serializer.toJson<String>(productId),
      'quantity': serializer.toJson<int>(quantity),
      'position': serializer.toJson<int>(position),
      'productPayload': serializer.toJson<String>(productPayload),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LocalCartItem copyWith({
    String? userScope,
    String? productId,
    int? quantity,
    int? position,
    String? productPayload,
    int? updatedAt,
  }) => LocalCartItem(
    userScope: userScope ?? this.userScope,
    productId: productId ?? this.productId,
    quantity: quantity ?? this.quantity,
    position: position ?? this.position,
    productPayload: productPayload ?? this.productPayload,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalCartItem copyWithCompanion(LocalCartItemEntriesCompanion data) {
    return LocalCartItem(
      userScope: data.userScope.present ? data.userScope.value : this.userScope,
      productId: data.productId.present ? data.productId.value : this.productId,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      position: data.position.present ? data.position.value : this.position,
      productPayload: data.productPayload.present
          ? data.productPayload.value
          : this.productPayload,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCartItem(')
          ..write('userScope: $userScope, ')
          ..write('productId: $productId, ')
          ..write('quantity: $quantity, ')
          ..write('position: $position, ')
          ..write('productPayload: $productPayload, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userScope,
    productId,
    quantity,
    position,
    productPayload,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCartItem &&
          other.userScope == this.userScope &&
          other.productId == this.productId &&
          other.quantity == this.quantity &&
          other.position == this.position &&
          other.productPayload == this.productPayload &&
          other.updatedAt == this.updatedAt);
}

class LocalCartItemEntriesCompanion extends UpdateCompanion<LocalCartItem> {
  final Value<String> userScope;
  final Value<String> productId;
  final Value<int> quantity;
  final Value<int> position;
  final Value<String> productPayload;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LocalCartItemEntriesCompanion({
    this.userScope = const Value.absent(),
    this.productId = const Value.absent(),
    this.quantity = const Value.absent(),
    this.position = const Value.absent(),
    this.productPayload = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalCartItemEntriesCompanion.insert({
    required String userScope,
    required String productId,
    required int quantity,
    this.position = const Value.absent(),
    required String productPayload,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : userScope = Value(userScope),
       productId = Value(productId),
       quantity = Value(quantity),
       productPayload = Value(productPayload),
       updatedAt = Value(updatedAt);
  static Insertable<LocalCartItem> custom({
    Expression<String>? userScope,
    Expression<String>? productId,
    Expression<int>? quantity,
    Expression<int>? position,
    Expression<String>? productPayload,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userScope != null) 'user_scope': userScope,
      if (productId != null) 'product_id': productId,
      if (quantity != null) 'quantity': quantity,
      if (position != null) 'position': position,
      if (productPayload != null) 'product_payload': productPayload,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalCartItemEntriesCompanion copyWith({
    Value<String>? userScope,
    Value<String>? productId,
    Value<int>? quantity,
    Value<int>? position,
    Value<String>? productPayload,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalCartItemEntriesCompanion(
      userScope: userScope ?? this.userScope,
      productId: productId ?? this.productId,
      quantity: quantity ?? this.quantity,
      position: position ?? this.position,
      productPayload: productPayload ?? this.productPayload,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userScope.present) {
      map['user_scope'] = Variable<String>(userScope.value);
    }
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (productPayload.present) {
      map['product_payload'] = Variable<String>(productPayload.value);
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
    return (StringBuffer('LocalCartItemEntriesCompanion(')
          ..write('userScope: $userScope, ')
          ..write('productId: $productId, ')
          ..write('quantity: $quantity, ')
          ..write('position: $position, ')
          ..write('productPayload: $productPayload, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxOperationEntriesTable extends OutboxOperationEntries
    with TableInfo<$OutboxOperationEntriesTable, OutboxOperation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxOperationEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localIdMeta = const VerificationMeta(
    'localId',
  );
  @override
  late final GeneratedColumn<int> localId = GeneratedColumn<int>(
    'local_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _userScopeMeta = const VerificationMeta(
    'userScope',
  );
  @override
  late final GeneratedColumn<String> userScope = GeneratedColumn<String>(
    'user_scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  @override
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
    'entity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
  @override
  List<GeneratedColumn> get $columns => [
    localId,
    operationId,
    userScope,
    entity,
    operation,
    payload,
    createdAt,
    attemptCount,
    lastError,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox_operation_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxOperation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_id')) {
      context.handle(
        _localIdMeta,
        localId.isAcceptableOrUnknown(data['local_id']!, _localIdMeta),
      );
    }
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('user_scope')) {
      context.handle(
        _userScopeMeta,
        userScope.isAcceptableOrUnknown(data['user_scope']!, _userScopeMeta),
      );
    } else if (isInserting) {
      context.missing(_userScopeMeta);
    }
    if (data.containsKey('entity')) {
      context.handle(
        _entityMeta,
        entity.isAcceptableOrUnknown(data['entity']!, _entityMeta),
      );
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localId};
  @override
  OutboxOperation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxOperation(
      localId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_id'],
      )!,
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      userScope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_scope'],
      )!,
      entity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
    );
  }

  @override
  $OutboxOperationEntriesTable createAlias(String alias) {
    return $OutboxOperationEntriesTable(attachedDatabase, alias);
  }
}

class OutboxOperation extends DataClass implements Insertable<OutboxOperation> {
  final int localId;
  final String operationId;
  final String userScope;
  final String entity;
  final String operation;
  final String payload;
  final int createdAt;
  final int attemptCount;
  final String? lastError;
  const OutboxOperation({
    required this.localId,
    required this.operationId,
    required this.userScope,
    required this.entity,
    required this.operation,
    required this.payload,
    required this.createdAt,
    required this.attemptCount,
    this.lastError,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_id'] = Variable<int>(localId);
    map['operation_id'] = Variable<String>(operationId);
    map['user_scope'] = Variable<String>(userScope);
    map['entity'] = Variable<String>(entity);
    map['operation'] = Variable<String>(operation);
    map['payload'] = Variable<String>(payload);
    map['created_at'] = Variable<int>(createdAt);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    return map;
  }

  OutboxOperationEntriesCompanion toCompanion(bool nullToAbsent) {
    return OutboxOperationEntriesCompanion(
      localId: Value(localId),
      operationId: Value(operationId),
      userScope: Value(userScope),
      entity: Value(entity),
      operation: Value(operation),
      payload: Value(payload),
      createdAt: Value(createdAt),
      attemptCount: Value(attemptCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
    );
  }

  factory OutboxOperation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxOperation(
      localId: serializer.fromJson<int>(json['localId']),
      operationId: serializer.fromJson<String>(json['operationId']),
      userScope: serializer.fromJson<String>(json['userScope']),
      entity: serializer.fromJson<String>(json['entity']),
      operation: serializer.fromJson<String>(json['operation']),
      payload: serializer.fromJson<String>(json['payload']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localId': serializer.toJson<int>(localId),
      'operationId': serializer.toJson<String>(operationId),
      'userScope': serializer.toJson<String>(userScope),
      'entity': serializer.toJson<String>(entity),
      'operation': serializer.toJson<String>(operation),
      'payload': serializer.toJson<String>(payload),
      'createdAt': serializer.toJson<int>(createdAt),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'lastError': serializer.toJson<String?>(lastError),
    };
  }

  OutboxOperation copyWith({
    int? localId,
    String? operationId,
    String? userScope,
    String? entity,
    String? operation,
    String? payload,
    int? createdAt,
    int? attemptCount,
    Value<String?> lastError = const Value.absent(),
  }) => OutboxOperation(
    localId: localId ?? this.localId,
    operationId: operationId ?? this.operationId,
    userScope: userScope ?? this.userScope,
    entity: entity ?? this.entity,
    operation: operation ?? this.operation,
    payload: payload ?? this.payload,
    createdAt: createdAt ?? this.createdAt,
    attemptCount: attemptCount ?? this.attemptCount,
    lastError: lastError.present ? lastError.value : this.lastError,
  );
  OutboxOperation copyWithCompanion(OutboxOperationEntriesCompanion data) {
    return OutboxOperation(
      localId: data.localId.present ? data.localId.value : this.localId,
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      userScope: data.userScope.present ? data.userScope.value : this.userScope,
      entity: data.entity.present ? data.entity.value : this.entity,
      operation: data.operation.present ? data.operation.value : this.operation,
      payload: data.payload.present ? data.payload.value : this.payload,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxOperation(')
          ..write('localId: $localId, ')
          ..write('operationId: $operationId, ')
          ..write('userScope: $userScope, ')
          ..write('entity: $entity, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    localId,
    operationId,
    userScope,
    entity,
    operation,
    payload,
    createdAt,
    attemptCount,
    lastError,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxOperation &&
          other.localId == this.localId &&
          other.operationId == this.operationId &&
          other.userScope == this.userScope &&
          other.entity == this.entity &&
          other.operation == this.operation &&
          other.payload == this.payload &&
          other.createdAt == this.createdAt &&
          other.attemptCount == this.attemptCount &&
          other.lastError == this.lastError);
}

class OutboxOperationEntriesCompanion extends UpdateCompanion<OutboxOperation> {
  final Value<int> localId;
  final Value<String> operationId;
  final Value<String> userScope;
  final Value<String> entity;
  final Value<String> operation;
  final Value<String> payload;
  final Value<int> createdAt;
  final Value<int> attemptCount;
  final Value<String?> lastError;
  const OutboxOperationEntriesCompanion({
    this.localId = const Value.absent(),
    this.operationId = const Value.absent(),
    this.userScope = const Value.absent(),
    this.entity = const Value.absent(),
    this.operation = const Value.absent(),
    this.payload = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
  });
  OutboxOperationEntriesCompanion.insert({
    this.localId = const Value.absent(),
    required String operationId,
    required String userScope,
    required String entity,
    required String operation,
    required String payload,
    required int createdAt,
    this.attemptCount = const Value.absent(),
    this.lastError = const Value.absent(),
  }) : operationId = Value(operationId),
       userScope = Value(userScope),
       entity = Value(entity),
       operation = Value(operation),
       payload = Value(payload),
       createdAt = Value(createdAt);
  static Insertable<OutboxOperation> custom({
    Expression<int>? localId,
    Expression<String>? operationId,
    Expression<String>? userScope,
    Expression<String>? entity,
    Expression<String>? operation,
    Expression<String>? payload,
    Expression<int>? createdAt,
    Expression<int>? attemptCount,
    Expression<String>? lastError,
  }) {
    return RawValuesInsertable({
      if (localId != null) 'local_id': localId,
      if (operationId != null) 'operation_id': operationId,
      if (userScope != null) 'user_scope': userScope,
      if (entity != null) 'entity': entity,
      if (operation != null) 'operation': operation,
      if (payload != null) 'payload': payload,
      if (createdAt != null) 'created_at': createdAt,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (lastError != null) 'last_error': lastError,
    });
  }

  OutboxOperationEntriesCompanion copyWith({
    Value<int>? localId,
    Value<String>? operationId,
    Value<String>? userScope,
    Value<String>? entity,
    Value<String>? operation,
    Value<String>? payload,
    Value<int>? createdAt,
    Value<int>? attemptCount,
    Value<String?>? lastError,
  }) {
    return OutboxOperationEntriesCompanion(
      localId: localId ?? this.localId,
      operationId: operationId ?? this.operationId,
      userScope: userScope ?? this.userScope,
      entity: entity ?? this.entity,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
      attemptCount: attemptCount ?? this.attemptCount,
      lastError: lastError ?? this.lastError,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localId.present) {
      map['local_id'] = Variable<int>(localId.value);
    }
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (userScope.present) {
      map['user_scope'] = Variable<String>(userScope.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxOperationEntriesCompanion(')
          ..write('localId: $localId, ')
          ..write('operationId: $operationId, ')
          ..write('userScope: $userScope, ')
          ..write('entity: $entity, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }
}

class $SyncMetadataEntriesTable extends SyncMetadataEntries
    with TableInfo<$SyncMetadataEntriesTable, SyncMetadataEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetadataEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _metadataKeyMeta = const VerificationMeta(
    'metadataKey',
  );
  @override
  late final GeneratedColumn<String> metadataKey = GeneratedColumn<String>(
    'metadata_key',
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
  List<GeneratedColumn> get $columns => [metadataKey, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_metadata_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncMetadataEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('metadata_key')) {
      context.handle(
        _metadataKeyMeta,
        metadataKey.isAcceptableOrUnknown(
          data['metadata_key']!,
          _metadataKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metadataKeyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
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
  Set<GeneratedColumn> get $primaryKey => {metadataKey};
  @override
  SyncMetadataEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetadataEntry(
      metadataKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncMetadataEntriesTable createAlias(String alias) {
    return $SyncMetadataEntriesTable(attachedDatabase, alias);
  }
}

class SyncMetadataEntry extends DataClass
    implements Insertable<SyncMetadataEntry> {
  final String metadataKey;
  final String value;
  final int updatedAt;
  const SyncMetadataEntry({
    required this.metadataKey,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['metadata_key'] = Variable<String>(metadataKey);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SyncMetadataEntriesCompanion toCompanion(bool nullToAbsent) {
    return SyncMetadataEntriesCompanion(
      metadataKey: Value(metadataKey),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncMetadataEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetadataEntry(
      metadataKey: serializer.fromJson<String>(json['metadataKey']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'metadataKey': serializer.toJson<String>(metadataKey),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SyncMetadataEntry copyWith({
    String? metadataKey,
    String? value,
    int? updatedAt,
  }) => SyncMetadataEntry(
    metadataKey: metadataKey ?? this.metadataKey,
    value: value ?? this.value,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncMetadataEntry copyWithCompanion(SyncMetadataEntriesCompanion data) {
    return SyncMetadataEntry(
      metadataKey: data.metadataKey.present
          ? data.metadataKey.value
          : this.metadataKey,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataEntry(')
          ..write('metadataKey: $metadataKey, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(metadataKey, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncMetadataEntry &&
          other.metadataKey == this.metadataKey &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class SyncMetadataEntriesCompanion extends UpdateCompanion<SyncMetadataEntry> {
  final Value<String> metadataKey;
  final Value<String> value;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SyncMetadataEntriesCompanion({
    this.metadataKey = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncMetadataEntriesCompanion.insert({
    required String metadataKey,
    required String value,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : metadataKey = Value(metadataKey),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<SyncMetadataEntry> custom({
    Expression<String>? metadataKey,
    Expression<String>? value,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (metadataKey != null) 'metadata_key': metadataKey,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncMetadataEntriesCompanion copyWith({
    Value<String>? metadataKey,
    Value<String>? value,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncMetadataEntriesCompanion(
      metadataKey: metadataKey ?? this.metadataKey,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (metadataKey.present) {
      map['metadata_key'] = Variable<String>(metadataKey.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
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
    return (StringBuffer('SyncMetadataEntriesCompanion(')
          ..write('metadataKey: $metadataKey, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$OfflineDatabase extends GeneratedDatabase {
  _$OfflineDatabase(QueryExecutor e) : super(e);
  $OfflineDatabaseManager get managers => $OfflineDatabaseManager(this);
  late final $ApiCacheEntriesTable apiCacheEntries = $ApiCacheEntriesTable(
    this,
  );
  late final $CachedProductEntriesTable cachedProductEntries =
      $CachedProductEntriesTable(this);
  late final $LocalCartItemEntriesTable localCartItemEntries =
      $LocalCartItemEntriesTable(this);
  late final $OutboxOperationEntriesTable outboxOperationEntries =
      $OutboxOperationEntriesTable(this);
  late final $SyncMetadataEntriesTable syncMetadataEntries =
      $SyncMetadataEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    apiCacheEntries,
    cachedProductEntries,
    localCartItemEntries,
    outboxOperationEntries,
    syncMetadataEntries,
  ];
}

typedef $$ApiCacheEntriesTableCreateCompanionBuilder =
    ApiCacheEntriesCompanion Function({
      required String cacheKey,
      required String userScope,
      required String path,
      required String body,
      required int fetchedAt,
      Value<int?> expiresAt,
      Value<int> rowid,
    });
typedef $$ApiCacheEntriesTableUpdateCompanionBuilder =
    ApiCacheEntriesCompanion Function({
      Value<String> cacheKey,
      Value<String> userScope,
      Value<String> path,
      Value<String> body,
      Value<int> fetchedAt,
      Value<int?> expiresAt,
      Value<int> rowid,
    });

class $$ApiCacheEntriesTableFilterComposer
    extends Composer<_$OfflineDatabase, $ApiCacheEntriesTable> {
  $$ApiCacheEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ApiCacheEntriesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $ApiCacheEntriesTable> {
  $$ApiCacheEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ApiCacheEntriesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $ApiCacheEntriesTable> {
  $$ApiCacheEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get userScope =>
      $composableBuilder(column: $table.userScope, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumn<int> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$ApiCacheEntriesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $ApiCacheEntriesTable,
          ApiCacheEntry,
          $$ApiCacheEntriesTableFilterComposer,
          $$ApiCacheEntriesTableOrderingComposer,
          $$ApiCacheEntriesTableAnnotationComposer,
          $$ApiCacheEntriesTableCreateCompanionBuilder,
          $$ApiCacheEntriesTableUpdateCompanionBuilder,
          (
            ApiCacheEntry,
            BaseReferences<
              _$OfflineDatabase,
              $ApiCacheEntriesTable,
              ApiCacheEntry
            >,
          ),
          ApiCacheEntry,
          PrefetchHooks Function()
        > {
  $$ApiCacheEntriesTableTableManager(
    _$OfflineDatabase db,
    $ApiCacheEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ApiCacheEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ApiCacheEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ApiCacheEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> userScope = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> fetchedAt = const Value.absent(),
                Value<int?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ApiCacheEntriesCompanion(
                cacheKey: cacheKey,
                userScope: userScope,
                path: path,
                body: body,
                fetchedAt: fetchedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String userScope,
                required String path,
                required String body,
                required int fetchedAt,
                Value<int?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ApiCacheEntriesCompanion.insert(
                cacheKey: cacheKey,
                userScope: userScope,
                path: path,
                body: body,
                fetchedAt: fetchedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ApiCacheEntriesTable, ApiCacheEntry>(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $ApiCacheEntriesTable,
                    ApiCacheEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ApiCacheEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $ApiCacheEntriesTable,
      ApiCacheEntry,
      $$ApiCacheEntriesTableFilterComposer,
      $$ApiCacheEntriesTableOrderingComposer,
      $$ApiCacheEntriesTableAnnotationComposer,
      $$ApiCacheEntriesTableCreateCompanionBuilder,
      $$ApiCacheEntriesTableUpdateCompanionBuilder,
      (
        ApiCacheEntry,
        BaseReferences<_$OfflineDatabase, $ApiCacheEntriesTable, ApiCacheEntry>,
      ),
      ApiCacheEntry,
      PrefetchHooks Function()
    >;
typedef $$CachedProductEntriesTableCreateCompanionBuilder =
    CachedProductEntriesCompanion Function({
      required String productId,
      required String payload,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$CachedProductEntriesTableUpdateCompanionBuilder =
    CachedProductEntriesCompanion Function({
      Value<String> productId,
      Value<String> payload,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$CachedProductEntriesTableFilterComposer
    extends Composer<_$OfflineDatabase, $CachedProductEntriesTable> {
  $$CachedProductEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedProductEntriesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $CachedProductEntriesTable> {
  $$CachedProductEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedProductEntriesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $CachedProductEntriesTable> {
  $$CachedProductEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get productId =>
      $composableBuilder(column: $table.productId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CachedProductEntriesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $CachedProductEntriesTable,
          CachedProduct,
          $$CachedProductEntriesTableFilterComposer,
          $$CachedProductEntriesTableOrderingComposer,
          $$CachedProductEntriesTableAnnotationComposer,
          $$CachedProductEntriesTableCreateCompanionBuilder,
          $$CachedProductEntriesTableUpdateCompanionBuilder,
          (
            CachedProduct,
            BaseReferences<
              _$OfflineDatabase,
              $CachedProductEntriesTable,
              CachedProduct
            >,
          ),
          CachedProduct,
          PrefetchHooks Function()
        > {
  $$CachedProductEntriesTableTableManager(
    _$OfflineDatabase db,
    $CachedProductEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedProductEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedProductEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CachedProductEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> productId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedProductEntriesCompanion(
                productId: productId,
                payload: payload,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String productId,
                required String payload,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedProductEntriesCompanion.insert(
                productId: productId,
                payload: payload,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedProductEntriesTable, CachedProduct>(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $CachedProductEntriesTable,
                    CachedProduct
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedProductEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $CachedProductEntriesTable,
      CachedProduct,
      $$CachedProductEntriesTableFilterComposer,
      $$CachedProductEntriesTableOrderingComposer,
      $$CachedProductEntriesTableAnnotationComposer,
      $$CachedProductEntriesTableCreateCompanionBuilder,
      $$CachedProductEntriesTableUpdateCompanionBuilder,
      (
        CachedProduct,
        BaseReferences<
          _$OfflineDatabase,
          $CachedProductEntriesTable,
          CachedProduct
        >,
      ),
      CachedProduct,
      PrefetchHooks Function()
    >;
typedef $$LocalCartItemEntriesTableCreateCompanionBuilder =
    LocalCartItemEntriesCompanion Function({
      required String userScope,
      required String productId,
      required int quantity,
      Value<int> position,
      required String productPayload,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LocalCartItemEntriesTableUpdateCompanionBuilder =
    LocalCartItemEntriesCompanion Function({
      Value<String> userScope,
      Value<String> productId,
      Value<int> quantity,
      Value<int> position,
      Value<String> productPayload,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$LocalCartItemEntriesTableFilterComposer
    extends Composer<_$OfflineDatabase, $LocalCartItemEntriesTable> {
  $$LocalCartItemEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get productPayload => $composableBuilder(
    column: $table.productPayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalCartItemEntriesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $LocalCartItemEntriesTable> {
  $$LocalCartItemEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get productPayload => $composableBuilder(
    column: $table.productPayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalCartItemEntriesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $LocalCartItemEntriesTable> {
  $$LocalCartItemEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userScope =>
      $composableBuilder(column: $table.userScope, builder: (column) => column);

  GeneratedColumn<String> get productId =>
      $composableBuilder(column: $table.productId, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get productPayload => $composableBuilder(
    column: $table.productPayload,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalCartItemEntriesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $LocalCartItemEntriesTable,
          LocalCartItem,
          $$LocalCartItemEntriesTableFilterComposer,
          $$LocalCartItemEntriesTableOrderingComposer,
          $$LocalCartItemEntriesTableAnnotationComposer,
          $$LocalCartItemEntriesTableCreateCompanionBuilder,
          $$LocalCartItemEntriesTableUpdateCompanionBuilder,
          (
            LocalCartItem,
            BaseReferences<
              _$OfflineDatabase,
              $LocalCartItemEntriesTable,
              LocalCartItem
            >,
          ),
          LocalCartItem,
          PrefetchHooks Function()
        > {
  $$LocalCartItemEntriesTableTableManager(
    _$OfflineDatabase db,
    $LocalCartItemEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalCartItemEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalCartItemEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalCartItemEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userScope = const Value.absent(),
                Value<String> productId = const Value.absent(),
                Value<int> quantity = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> productPayload = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalCartItemEntriesCompanion(
                userScope: userScope,
                productId: productId,
                quantity: quantity,
                position: position,
                productPayload: productPayload,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userScope,
                required String productId,
                required int quantity,
                Value<int> position = const Value.absent(),
                required String productPayload,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalCartItemEntriesCompanion.insert(
                userScope: userScope,
                productId: productId,
                quantity: quantity,
                position: position,
                productPayload: productPayload,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalCartItemEntriesTable, LocalCartItem>(table),
                  BaseReferences<
                    _$OfflineDatabase,
                    $LocalCartItemEntriesTable,
                    LocalCartItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalCartItemEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $LocalCartItemEntriesTable,
      LocalCartItem,
      $$LocalCartItemEntriesTableFilterComposer,
      $$LocalCartItemEntriesTableOrderingComposer,
      $$LocalCartItemEntriesTableAnnotationComposer,
      $$LocalCartItemEntriesTableCreateCompanionBuilder,
      $$LocalCartItemEntriesTableUpdateCompanionBuilder,
      (
        LocalCartItem,
        BaseReferences<
          _$OfflineDatabase,
          $LocalCartItemEntriesTable,
          LocalCartItem
        >,
      ),
      LocalCartItem,
      PrefetchHooks Function()
    >;
typedef $$OutboxOperationEntriesTableCreateCompanionBuilder =
    OutboxOperationEntriesCompanion Function({
      Value<int> localId,
      required String operationId,
      required String userScope,
      required String entity,
      required String operation,
      required String payload,
      required int createdAt,
      Value<int> attemptCount,
      Value<String?> lastError,
    });
typedef $$OutboxOperationEntriesTableUpdateCompanionBuilder =
    OutboxOperationEntriesCompanion Function({
      Value<int> localId,
      Value<String> operationId,
      Value<String> userScope,
      Value<String> entity,
      Value<String> operation,
      Value<String> payload,
      Value<int> createdAt,
      Value<int> attemptCount,
      Value<String?> lastError,
    });

class $$OutboxOperationEntriesTableFilterComposer
    extends Composer<_$OfflineDatabase, $OutboxOperationEntriesTable> {
  $$OutboxOperationEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxOperationEntriesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $OutboxOperationEntriesTable> {
  $$OutboxOperationEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userScope => $composableBuilder(
    column: $table.userScope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxOperationEntriesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $OutboxOperationEntriesTable> {
  $$OutboxOperationEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get localId =>
      $composableBuilder(column: $table.localId, builder: (column) => column);

  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get userScope =>
      $composableBuilder(column: $table.userScope, builder: (column) => column);

  GeneratedColumn<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);
}

class $$OutboxOperationEntriesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $OutboxOperationEntriesTable,
          OutboxOperation,
          $$OutboxOperationEntriesTableFilterComposer,
          $$OutboxOperationEntriesTableOrderingComposer,
          $$OutboxOperationEntriesTableAnnotationComposer,
          $$OutboxOperationEntriesTableCreateCompanionBuilder,
          $$OutboxOperationEntriesTableUpdateCompanionBuilder,
          (
            OutboxOperation,
            BaseReferences<
              _$OfflineDatabase,
              $OutboxOperationEntriesTable,
              OutboxOperation
            >,
          ),
          OutboxOperation,
          PrefetchHooks Function()
        > {
  $$OutboxOperationEntriesTableTableManager(
    _$OfflineDatabase db,
    $OutboxOperationEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxOperationEntriesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$OutboxOperationEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OutboxOperationEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                Value<String> operationId = const Value.absent(),
                Value<String> userScope = const Value.absent(),
                Value<String> entity = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => OutboxOperationEntriesCompanion(
                localId: localId,
                operationId: operationId,
                userScope: userScope,
                entity: entity,
                operation: operation,
                payload: payload,
                createdAt: createdAt,
                attemptCount: attemptCount,
                lastError: lastError,
              ),
          createCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                required String operationId,
                required String userScope,
                required String entity,
                required String operation,
                required String payload,
                required int createdAt,
                Value<int> attemptCount = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => OutboxOperationEntriesCompanion.insert(
                localId: localId,
                operationId: operationId,
                userScope: userScope,
                entity: entity,
                operation: operation,
                payload: payload,
                createdAt: createdAt,
                attemptCount: attemptCount,
                lastError: lastError,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxOperationEntriesTable, OutboxOperation>(
                    table,
                  ),
                  BaseReferences<
                    _$OfflineDatabase,
                    $OutboxOperationEntriesTable,
                    OutboxOperation
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxOperationEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $OutboxOperationEntriesTable,
      OutboxOperation,
      $$OutboxOperationEntriesTableFilterComposer,
      $$OutboxOperationEntriesTableOrderingComposer,
      $$OutboxOperationEntriesTableAnnotationComposer,
      $$OutboxOperationEntriesTableCreateCompanionBuilder,
      $$OutboxOperationEntriesTableUpdateCompanionBuilder,
      (
        OutboxOperation,
        BaseReferences<
          _$OfflineDatabase,
          $OutboxOperationEntriesTable,
          OutboxOperation
        >,
      ),
      OutboxOperation,
      PrefetchHooks Function()
    >;
typedef $$SyncMetadataEntriesTableCreateCompanionBuilder =
    SyncMetadataEntriesCompanion Function({
      required String metadataKey,
      required String value,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$SyncMetadataEntriesTableUpdateCompanionBuilder =
    SyncMetadataEntriesCompanion Function({
      Value<String> metadataKey,
      Value<String> value,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$SyncMetadataEntriesTableFilterComposer
    extends Composer<_$OfflineDatabase, $SyncMetadataEntriesTable> {
  $$SyncMetadataEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncMetadataEntriesTableOrderingComposer
    extends Composer<_$OfflineDatabase, $SyncMetadataEntriesTable> {
  $$SyncMetadataEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncMetadataEntriesTableAnnotationComposer
    extends Composer<_$OfflineDatabase, $SyncMetadataEntriesTable> {
  $$SyncMetadataEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncMetadataEntriesTableTableManager
    extends
        RootTableManager<
          _$OfflineDatabase,
          $SyncMetadataEntriesTable,
          SyncMetadataEntry,
          $$SyncMetadataEntriesTableFilterComposer,
          $$SyncMetadataEntriesTableOrderingComposer,
          $$SyncMetadataEntriesTableAnnotationComposer,
          $$SyncMetadataEntriesTableCreateCompanionBuilder,
          $$SyncMetadataEntriesTableUpdateCompanionBuilder,
          (
            SyncMetadataEntry,
            BaseReferences<
              _$OfflineDatabase,
              $SyncMetadataEntriesTable,
              SyncMetadataEntry
            >,
          ),
          SyncMetadataEntry,
          PrefetchHooks Function()
        > {
  $$SyncMetadataEntriesTableTableManager(
    _$OfflineDatabase db,
    $SyncMetadataEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetadataEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetadataEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SyncMetadataEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> metadataKey = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncMetadataEntriesCompanion(
                metadataKey: metadataKey,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String metadataKey,
                required String value,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncMetadataEntriesCompanion.insert(
                metadataKey: metadataKey,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncMetadataEntriesTable, SyncMetadataEntry>(
                    table,
                  ),
                  BaseReferences<
                    _$OfflineDatabase,
                    $SyncMetadataEntriesTable,
                    SyncMetadataEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncMetadataEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OfflineDatabase,
      $SyncMetadataEntriesTable,
      SyncMetadataEntry,
      $$SyncMetadataEntriesTableFilterComposer,
      $$SyncMetadataEntriesTableOrderingComposer,
      $$SyncMetadataEntriesTableAnnotationComposer,
      $$SyncMetadataEntriesTableCreateCompanionBuilder,
      $$SyncMetadataEntriesTableUpdateCompanionBuilder,
      (
        SyncMetadataEntry,
        BaseReferences<
          _$OfflineDatabase,
          $SyncMetadataEntriesTable,
          SyncMetadataEntry
        >,
      ),
      SyncMetadataEntry,
      PrefetchHooks Function()
    >;

class $OfflineDatabaseManager {
  final _$OfflineDatabase _db;
  $OfflineDatabaseManager(this._db);
  $$ApiCacheEntriesTableTableManager get apiCacheEntries =>
      $$ApiCacheEntriesTableTableManager(_db, _db.apiCacheEntries);
  $$CachedProductEntriesTableTableManager get cachedProductEntries =>
      $$CachedProductEntriesTableTableManager(_db, _db.cachedProductEntries);
  $$LocalCartItemEntriesTableTableManager get localCartItemEntries =>
      $$LocalCartItemEntriesTableTableManager(_db, _db.localCartItemEntries);
  $$OutboxOperationEntriesTableTableManager get outboxOperationEntries =>
      $$OutboxOperationEntriesTableTableManager(
        _db,
        _db.outboxOperationEntries,
      );
  $$SyncMetadataEntriesTableTableManager get syncMetadataEntries =>
      $$SyncMetadataEntriesTableTableManager(_db, _db.syncMetadataEntries);
}
