import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../features/shop/data/shop_models.dart';
import 'offline_database.dart';

class OfflineStore {
  OfflineStore(this.db);

  static const sharedScope = 'shared';
  static const shopCartEntity = 'shop_cart';
  static const setCartQuantityOperation = 'set_cart_quantity';
  static const clearCartOperation = 'clear_cart';

  final OfflineDatabase db;
  static const _uuid = Uuid();
  final _outboxChanges =
      StreamController<({String userScope, String entity})>.broadcast();

  void _notifyOutboxChanged(String userScope, String entity) {
    if (_outboxChanges.hasListener) {
      _outboxChanges.add((userScope: userScope, entity: entity));
    }
  }

  Future<ApiCacheEntry?> readApiCache(String cacheKey) {
    return (db.select(
      db.apiCacheEntries,
    )..where((entry) => entry.cacheKey.equals(cacheKey))).getSingleOrNull();
  }

  Future<void> writeApiCache({
    required String cacheKey,
    required String userScope,
    required String path,
    required Object? body,
    Duration? freshFor,
  }) {
    final now = DateTime.now();
    return db
        .into(db.apiCacheEntries)
        .insertOnConflictUpdate(
          ApiCacheEntry(
            cacheKey: cacheKey,
            userScope: userScope,
            path: path,
            body: jsonEncode(body),
            fetchedAt: now.millisecondsSinceEpoch,
            expiresAt: freshFor == null
                ? null
                : now.add(freshFor).millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> deleteApiCacheForPath({
    required String userScope,
    required String pathPrefix,
  }) {
    return (db.delete(db.apiCacheEntries)..where(
          (entry) =>
              entry.userScope.equals(userScope) &
              entry.path.like('$pathPrefix%'),
        ))
        .go();
  }

  Future<void> upsertProducts(Iterable<ShopProduct> products) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final product in products) {
      if (product.id.trim().isEmpty) continue;
      await db
          .into(db.cachedProductEntries)
          .insertOnConflictUpdate(
            CachedProduct(
              productId: product.id,
              payload: jsonEncode(product.toJson()),
              updatedAt: now,
            ),
          );
    }
  }

  Future<ShopProduct?> readProduct(String productId) async {
    final row = await (db.select(
      db.cachedProductEntries,
    )..where((entry) => entry.productId.equals(productId))).getSingleOrNull();
    if (row == null) return null;
    return _decodeProduct(row.payload);
  }

  Future<List<ShopProduct>> readProducts() async {
    final rows = await db.select(db.cachedProductEntries).get();
    return rows
        .map((row) => _decodeProduct(row.payload))
        .whereType<ShopProduct>()
        .toList();
  }

  ShopProduct? _decodeProduct(String payload) {
    try {
      return ShopProduct.fromJson(
        Map<String, dynamic>.from(jsonDecode(payload) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<Cart?> readLocalCart(String userScope) async {
    final initialized = await readMetadata(_cartInitializedKey(userScope));
    if (initialized != 'true') return null;
    final rows =
        await (db.select(db.localCartItemEntries)
              ..where((entry) => entry.userScope.equals(userScope))
              ..orderBy([(entry) => OrderingTerm.asc(entry.position)]))
            .get();
    final items = <CartItem>[];
    for (final row in rows) {
      final product = _decodeProduct(row.productPayload);
      if (product == null || row.quantity <= 0) continue;
      items.add(CartItem(product: product, quantity: row.quantity));
    }
    return Cart(items: items);
  }

  Future<Cart> readLocalCartOrEmpty(String userScope) async =>
      await readLocalCart(userScope) ?? const Cart(items: []);

  Future<void> replaceLocalCart(String userScope, Cart cart) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await upsertProducts(cart.items.map((item) => item.product));
    await db.transaction(() async {
      await (db.delete(
        db.localCartItemEntries,
      )..where((entry) => entry.userScope.equals(userScope))).go();
      for (var index = 0; index < cart.items.length; index++) {
        final item = cart.items[index];
        if (item.product.id.trim().isEmpty || item.quantity <= 0) continue;
        await db
            .into(db.localCartItemEntries)
            .insertOnConflictUpdate(
              LocalCartItem(
                userScope: userScope,
                productId: item.product.id,
                quantity: item.quantity,
                position: index,
                productPayload: jsonEncode(item.product.toJson()),
                updatedAt: now,
              ),
            );
      }
      await writeMetadata(_cartInitializedKey(userScope), 'true');
    });
  }

  Future<void> upsertLocalCartItem(
    String userScope,
    ShopProduct product,
    int quantity,
  ) async {
    if (product.id.trim().isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await upsertProducts([product]);
    final existing =
        await (db.select(db.localCartItemEntries)..where(
              (entry) =>
                  entry.userScope.equals(userScope) &
                  entry.productId.equals(product.id),
            ))
            .getSingleOrNull();
    var position = existing?.position;
    if (position == null) {
      final rows = await (db.select(
        db.localCartItemEntries,
      )..where((entry) => entry.userScope.equals(userScope))).get();
      position = rows.isEmpty
          ? 0
          : rows.map((row) => row.position).reduce((a, b) => a > b ? a : b) + 1;
    }
    await db
        .into(db.localCartItemEntries)
        .insertOnConflictUpdate(
          LocalCartItem(
            userScope: userScope,
            productId: product.id,
            quantity: quantity,
            position: position,
            productPayload: jsonEncode(product.toJson()),
            updatedAt: now,
          ),
        );
    await writeMetadata(_cartInitializedKey(userScope), 'true');
  }

  Future<void> removeLocalCartItem(String userScope, String productId) async {
    await (db.delete(db.localCartItemEntries)..where(
          (entry) =>
              entry.userScope.equals(userScope) &
              entry.productId.equals(productId),
        ))
        .go();
    await writeMetadata(_cartInitializedKey(userScope), 'true');
  }

  Future<void> clearLocalCart(String userScope) async {
    await (db.delete(
      db.localCartItemEntries,
    )..where((entry) => entry.userScope.equals(userScope))).go();
    await writeMetadata(_cartInitializedKey(userScope), 'true');
  }

  Future<List<OutboxOperation>> pendingOperations({
    required String userScope,
    required String entity,
  }) {
    return (db.select(db.outboxOperationEntries)
          ..where(
            (entry) =>
                entry.userScope.equals(userScope) & entry.entity.equals(entity),
          )
          ..orderBy([(entry) => OrderingTerm.asc(entry.localId)]))
        .get();
  }

  Stream<int> watchPendingOperationCount({
    required String userScope,
    required String entity,
  }) {
    late final StreamController<int> output;
    StreamSubscription<({String userScope, String entity})>? upstream;
    var cancelled = false;
    var queryChain = Future<void>.value();

    void queueCountQuery() {
      queryChain = queryChain
          .then((_) async {
            if (cancelled) return;
            final count = await pendingOperationCount(
              userScope: userScope,
              entity: entity,
            );
            if (!cancelled && !output.isClosed) output.add(count);
          })
          .catchError((Object _) {});
    }

    output = StreamController<int>(
      onListen: () {
        queueCountQuery();
        upstream = _outboxChanges.stream.listen((change) {
          if (change.userScope != userScope || change.entity != entity) return;
          queueCountQuery();
        });
      },
      onCancel: () async {
        cancelled = true;
        await upstream?.cancel();
        upstream = null;
      },
    );
    return output.stream;
  }

  Future<int> pendingOperationCount({
    required String userScope,
    required String entity,
  }) async =>
      (await pendingOperations(userScope: userScope, entity: entity)).length;

  Future<void> setLocalCartQuantityAndEnqueue({
    required String userScope,
    required ShopProduct? product,
    required String productId,
    required int targetQuantity,
  }) async {
    await db.transaction(() async {
      if (targetQuantity <= 0) {
        await removeLocalCartItem(userScope, productId);
      } else {
        final cachedProduct = product;
        if (cachedProduct == null) {
          throw StateError(
            'A cached product is required for offline cart writes',
          );
        }
        await upsertLocalCartItem(userScope, cachedProduct, targetQuantity);
      }
      await enqueueCartQuantity(
        userScope: userScope,
        productId: productId,
        targetQuantity: targetQuantity < 0 ? 0 : targetQuantity,
        notify: false,
      );
    });
    _notifyOutboxChanged(userScope, shopCartEntity);
  }

  Future<void> clearLocalCartAndEnqueue(String userScope) async {
    await db.transaction(() async {
      await clearLocalCart(userScope);
      await enqueueCartClear(userScope, notify: false);
    });
    _notifyOutboxChanged(userScope, shopCartEntity);
  }

  Future<void> enqueueCartQuantity({
    required String userScope,
    required String productId,
    required int targetQuantity,
    bool notify = true,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final pending = await pendingOperations(
      userScope: userScope,
      entity: shopCartEntity,
    );
    for (final operation in pending) {
      if (operation.operation != setCartQuantityOperation) continue;
      try {
        final payload = Map<String, dynamic>.from(
          jsonDecode(operation.payload) as Map,
        );
        if (payload['productId'] != productId) continue;
        await (db.update(
          db.outboxOperationEntries,
        )..where((entry) => entry.localId.equals(operation.localId))).write(
          OutboxOperationEntriesCompanion(
            payload: Value(
              jsonEncode({
                'productId': productId,
                'targetQuantity': targetQuantity,
              }),
            ),
            createdAt: Value(now),
            lastError: const Value(null),
          ),
        );
        if (notify) _notifyOutboxChanged(userScope, shopCartEntity);
        return;
      } catch (_) {
        continue;
      }
    }
    await db
        .into(db.outboxOperationEntries)
        .insert(
          OutboxOperationEntriesCompanion.insert(
            operationId: _uuid.v4(),
            userScope: userScope,
            entity: shopCartEntity,
            operation: setCartQuantityOperation,
            payload: jsonEncode({
              'productId': productId,
              'targetQuantity': targetQuantity,
            }),
            createdAt: now,
          ),
        );
    if (notify) _notifyOutboxChanged(userScope, shopCartEntity);
  }

  Future<void> enqueueCartClear(String userScope, {bool notify = true}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      await (db.delete(db.outboxOperationEntries)..where(
            (entry) =>
                entry.userScope.equals(userScope) &
                entry.entity.equals(shopCartEntity),
          ))
          .go();
      await db
          .into(db.outboxOperationEntries)
          .insert(
            OutboxOperationEntriesCompanion.insert(
              operationId: _uuid.v4(),
              userScope: userScope,
              entity: shopCartEntity,
              operation: clearCartOperation,
              payload: jsonEncode(const <String, dynamic>{}),
              createdAt: now,
            ),
          );
    });
    if (notify) _notifyOutboxChanged(userScope, shopCartEntity);
  }

  /// Drops [operation] once its effect is on the server.
  ///
  /// The delete is conditional on the row still matching what the caller
  /// applied: an edit made while the request was in flight rewrites that row
  /// in place ([enqueueCartQuantity]), and removing it here would silently
  /// discard the newer intent. Returns false when the operation survived and
  /// has to be applied again.
  Future<bool> deleteOperation(OutboxOperation operation) async {
    final deleted =
        await (db.delete(db.outboxOperationEntries)..where(
              (entry) =>
                  entry.localId.equals(operation.localId) &
                  entry.createdAt.equals(operation.createdAt) &
                  entry.payload.equals(operation.payload),
            ))
            .go();
    if (deleted == 0) return false;
    _notifyOutboxChanged(operation.userScope, operation.entity);
    return true;
  }

  Future<void> recordOperationFailure(int localId, Object error) async {
    final row = await (db.select(
      db.outboxOperationEntries,
    )..where((entry) => entry.localId.equals(localId))).getSingleOrNull();
    if (row == null) return;
    await (db.update(
      db.outboxOperationEntries,
    )..where((entry) => entry.localId.equals(localId))).write(
      OutboxOperationEntriesCompanion(
        attemptCount: Value(row.attemptCount + 1),
        lastError: Value(error.toString()),
      ),
    );
  }

  Future<String?> readMetadata(String key) async {
    final row = await (db.select(
      db.syncMetadataEntries,
    )..where((entry) => entry.metadataKey.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeMetadata(String key, String value) {
    return db
        .into(db.syncMetadataEntries)
        .insertOnConflictUpdate(
          SyncMetadataEntry(
            metadataKey: key,
            value: value,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> clearUserScopedData() async {
    final operations = await db.select(db.outboxOperationEntries).get();
    await db.transaction(() async {
      await (db.delete(
        db.apiCacheEntries,
      )..where((entry) => entry.userScope.isNotIn([sharedScope]))).go();
      await db.delete(db.localCartItemEntries).go();
      await db.delete(db.outboxOperationEntries).go();
      // Only user-scoped bookkeeping goes: the shared catalogue metadata is
      // public data the next account can keep using offline.
      await (db.delete(db.syncMetadataEntries)..where(
            (entry) =>
                entry.metadataKey.like('cart_initialized.%') |
                entry.metadataKey.like('shop.cart.%'),
          ))
          .go();
    });
    for (final operation in operations) {
      _notifyOutboxChanged(operation.userScope, operation.entity);
    }
  }

  String _cartInitializedKey(String userScope) => 'cart_initialized.$userScope';

  /// Where the cart sync records a rejection it had to drop.
  static String cartSyncErrorKey(String userScope) =>
      'shop.cart.last_sync_error.$userScope';

  /// Reads and clears that rejection so the customer is told once — the
  /// operation itself is gone, so nothing else can report it.
  Future<String?> takeCartSyncError(String userScope) async {
    final key = cartSyncErrorKey(userScope);
    final message = await readMetadata(key);
    if (message == null) return null;
    await (db.delete(
      db.syncMetadataEntries,
    )..where((entry) => entry.metadataKey.equals(key))).go();
    final trimmed = message.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
