import 'dart:async';
import 'dart:convert';

import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_database.dart';
import '../../../core/offline/offline_store.dart';
import 'shop_models.dart';
import 'shop_repository.dart';

class OfflineFirstShopRepository implements ShopRepository {
  OfflineFirstShopRepository(
    this._remote,
    this._store, {
    required String userScope,
    bool Function()? isOffline,
  }) : _userScope = userScope,
       _isOffline = isOffline ?? (() => false);

  static const _categoriesKey = 'shop.categories.v1';
  static const _lastCartSyncKeyPrefix = 'shop.cart.last_sync.';

  /// How many outbox passes one synchronize call may run. A pass ends early
  /// when an edit lands mid-flight; more than a couple of those in a row means
  /// the customer is tapping faster than the network answers, and the backoff
  /// loop picks the rest up from there.
  static const _maxSyncPasses = 3;

  final ShopRepository _remote;
  final OfflineStore _store;
  final String _userScope;
  final bool Function() _isOffline;

  Future<bool>? _synchronizing;
  Future<void> _cartWriteChain = Future.value();

  Future<T> _serializeCartWrite<T>(Future<T> Function() action) {
    final result = _cartWriteChain.then((_) => action());
    _cartWriteChain = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<List<ShopCategory>> getCategories() async {
    if (_isOffline()) {
      final cached = await _readStoredCategories();
      if (cached.isNotEmpty) return cached;
    }
    try {
      final categories = await _remote.getCategories();
      await _writeStoredCategories(categories);
      return categories;
    } on ApiException catch (error) {
      final cached = await _readStoredCategories();
      if (cached.isNotEmpty && _canUseLocalCopy(error)) return cached;
      rethrow;
    }
  }

  @override
  Future<List<ShopProduct>> getProducts({
    String? categoryId,
    String? query,
  }) async {
    if (_isOffline()) {
      final cached = await _filteredStoredProducts(categoryId, query);
      if (cached != null) return cached;
    }
    try {
      final products = await _remote.getProducts(
        categoryId: categoryId,
        query: query,
      );
      await _cacheProducts(products);
      return products;
    } on ApiException catch (error) {
      if (_canUseLocalCopy(error)) {
        final cached = await _filteredStoredProducts(categoryId, query);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  @override
  Future<List<ShopProduct>> getFeaturedProducts() async {
    if (_isOffline()) {
      final cached = await _storedProducts();
      if (cached.isNotEmpty) {
        return cached.where((product) => product.isFeatured).toList();
      }
    }
    try {
      final products = await _remote.getFeaturedProducts();
      await _cacheProducts(products);
      return products;
    } on ApiException catch (error) {
      final cached = await _storedProducts();
      if (cached.isNotEmpty && _canUseLocalCopy(error)) {
        return cached.where((product) => product.isFeatured).toList();
      }
      rethrow;
    }
  }

  @override
  Future<ShopProduct?> getProduct(String id) async {
    if (_isOffline()) {
      final cached = await _store.readProduct(id);
      if (cached != null) return cached;
    }
    final fresh = await _remote.getProduct(id);
    if (fresh != null) {
      await _cacheProducts([fresh]);
      return fresh;
    }
    return _store.readProduct(id);
  }

  @override
  Future<Cart> getCart() async {
    final pending = await _pendingCartOperationCount();
    if (pending > 0) {
      unawaited(synchronize());
      return _store.readLocalCartOrEmpty(_userScope);
    }
    try {
      final cart = await _remote.getCart();
      await _replaceLocalCart(cart);
      return cart;
    } on ApiException catch (error) {
      if (_canUseLocalCopy(error)) {
        final cached = await _store.readLocalCart(_userScope);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  @override
  Future<Cart> addToCart(String productId, {int quantity = 1}) {
    if (quantity <= 0) return getCart();
    return _serializeCartWrite(() async {
      if (await _shouldQueueCartWrites()) {
        return _queueAdd(productId, quantity);
      }
      try {
        final cart = await _remote.addToCart(productId, quantity: quantity);
        await _replaceLocalCart(cart);
        return cart;
      } on ApiException catch (error) {
        if (!error.outcomeUnknown) rethrow;
        return _queueAdd(productId, quantity);
      }
    });
  }

  @override
  Future<Cart> updateQuantity(String productId, int quantity) {
    return _serializeCartWrite(() async {
      if (await _shouldQueueCartWrites()) {
        return _queueSetQuantity(productId, quantity);
      }
      try {
        final cart = await _remote.updateQuantity(productId, quantity);
        await _replaceLocalCart(cart);
        return cart;
      } on ApiException catch (error) {
        if (!error.outcomeUnknown) rethrow;
        return _queueSetQuantity(productId, quantity);
      }
    });
  }

  @override
  Future<Cart> removeFromCart(String productId) {
    return _serializeCartWrite(() async {
      if (await _shouldQueueCartWrites()) {
        return _queueSetQuantity(productId, 0);
      }
      try {
        final cart = await _remote.removeFromCart(productId);
        await _replaceLocalCart(cart);
        return cart;
      } on ApiException catch (error) {
        if (!error.outcomeUnknown) rethrow;
        return _queueSetQuantity(productId, 0);
      }
    });
  }

  @override
  Future<Cart> clearCart() {
    return _serializeCartWrite(() async {
      if (await _shouldQueueCartWrites()) {
        return _queueClear();
      }
      try {
        final cart = await _remote.clearCart();
        await _replaceLocalCart(cart);
        return cart;
      } on ApiException catch (error) {
        if (!error.outcomeUnknown) rethrow;
        return _queueClear();
      }
    });
  }

  @override
  Future<DeliveryQuote> getDeliveryQuote(
    ShippingAddress shippingAddress,
  ) async {
    _requireOnline('Delivery quotes');
    return _remote.getDeliveryQuote(shippingAddress);
  }

  @override
  Future<ShopOrder> checkout({
    required ShippingAddress shippingAddress,
    String paymentMethod = 'momo',
    double deliveryFee = 0,
    double? deliveryDistanceKm,
    String? clientReference,
  }) async {
    _requireOnline('Checkout');
    await _cartWriteChain;
    if (await _pendingCartOperationCount() > 0) {
      throw const ApiException(
        'Your offline cart changes are still syncing. Try again in a moment.',
      );
    }
    final order = await _remote.checkout(
      shippingAddress: shippingAddress,
      paymentMethod: paymentMethod,
      deliveryFee: deliveryFee,
      deliveryDistanceKm: deliveryDistanceKm,
      clientReference: clientReference,
    );
    await _replaceLocalCart(const Cart(items: []));
    return order;
  }

  @override
  Future<List<ShopOrder>> getOrders({int page = 1, int limit = 20}) =>
      _remote.getOrders(page: page, limit: limit);

  @override
  Future<ShopOrder?> getOrder(String id) => _remote.getOrder(id);

  @override
  Future<ShopOrder?> getOrderByNumber(String orderNumber) =>
      _remote.getOrderByNumber(orderNumber);

  @override
  Future<ShopOrderTracking?> getOrderTracking(String id) =>
      _remote.getOrderTracking(id);

  @override
  Future<ShopOrder> cancelOrder(String id, {String? reason}) async {
    _requireOnline('Order cancellation');
    return _remote.cancelOrder(id, reason: reason);
  }

  Future<void> synchronize() async {
    await synchronizeWithResult();
  }

  Future<bool> synchronizeWithResult() {
    if (_isOffline()) return Future.value(false);
    final running = _synchronizing;
    if (running != null) return running;
    final work = _drainOutbox();
    _synchronizing = work;
    return work.whenComplete(() {
      if (identical(_synchronizing, work)) _synchronizing = null;
    });
  }

  /// Applies queued edits until the outbox is empty. A cart edit can land while
  /// a request is in flight, so a pass that finds its operation rewritten is
  /// repeated rather than dropping the newer intent.
  Future<bool> _drainOutbox() async {
    for (var pass = 0; pass < _maxSyncPasses; pass++) {
      final outcome = await _synchronize();
      if (outcome == _SyncOutcome.drained) return true;
      if (outcome == _SyncOutcome.stalled || _isOffline()) return false;
    }
    return false;
  }

  Future<_SyncOutcome> _synchronize() async {
    final operations = await _store.pendingOperations(
      userScope: _userScope,
      entity: OfflineStore.shopCartEntity,
    );
    if (operations.isEmpty) {
      try {
        await _replaceLocalCart(await _remote.getCart());
      } catch (_) {}
      return _SyncOutcome.drained;
    }

    Cart serverCart;
    try {
      serverCart = await _remote.getCart();
    } catch (error) {
      await _store.recordOperationFailure(operations.first.localId, error);
      return _SyncOutcome.stalled;
    }

    for (final operation in operations) {
      String? rejection;
      try {
        serverCart = await _applyCartOperation(serverCart, operation);
      } on ApiException catch (error) {
        if (!_isPermanentRejection(error)) {
          await _store.recordOperationFailure(operation.localId, error);
          return _SyncOutcome.stalled;
        }
        rejection = error.message;
      } catch (error) {
        await _store.recordOperationFailure(operation.localId, error);
        return _SyncOutcome.stalled;
      }
      if (!await _store.deleteOperation(operation)) {
        // The customer changed this line while the request was in flight. The
        // rewritten operation is still queued and has to be applied again.
        return _SyncOutcome.retryPending;
      }
      if (rejection != null) {
        // Nothing will retry this edit, so the reason has to be recorded for
        // the cart screen instead of the quantity just reverting silently.
        await _store.writeMetadata(
          OfflineStore.cartSyncErrorKey(_userScope),
          rejection,
        );
      }
    }

    if (await _pendingCartOperationCount() > 0) {
      return _SyncOutcome.retryPending;
    }

    try {
      final fresh = await _remote.getCart();
      await _replaceLocalCart(fresh);
      await _store.writeMetadata(
        '$_lastCartSyncKeyPrefix$_userScope',
        DateTime.now().toIso8601String(),
      );
    } catch (_) {}
    return _SyncOutcome.drained;
  }

  Future<Cart> _applyCartOperation(
    Cart serverCart,
    OutboxOperation operation,
  ) async {
    if (operation.operation == OfflineStore.clearCartOperation) {
      if (serverCart.items.isEmpty) return serverCart;
      try {
        return await _remote.clearCart();
      } on ApiException catch (error) {
        if (!error.outcomeUnknown) rethrow;
        final refreshed = await _remote.getCart();
        if (refreshed.items.isEmpty) return refreshed;
        rethrow;
      }
    }

    if (operation.operation != OfflineStore.setCartQuantityOperation) {
      throw ArgumentError('Unknown cart operation ${operation.operation}');
    }
    final payload = Map<String, dynamic>.from(
      jsonDecode(operation.payload) as Map,
    );
    final productId = payload['productId']?.toString() ?? '';
    final target = (payload['targetQuantity'] as num?)?.toInt() ?? -1;
    if (productId.isEmpty || target < 0) {
      throw ArgumentError('Malformed cart operation payload');
    }

    final current = serverCart.itemFor(productId)?.quantity ?? 0;
    if (current == target || (target == 0 && current == 0)) return serverCart;
    try {
      if (target == 0) return await _remote.removeFromCart(productId);
      if (current == 0) {
        return await _remote.addToCart(productId, quantity: target);
      }
      return await _remote.updateQuantity(productId, target);
    } on ApiException catch (error) {
      if (!error.outcomeUnknown) rethrow;
      final refreshed = await _remote.getCart();
      final reconciled = refreshed.itemFor(productId)?.quantity ?? 0;
      if (reconciled == target || (target == 0 && reconciled == 0)) {
        return refreshed;
      }
      rethrow;
    }
  }

  Future<Cart> _queueAdd(String productId, int quantity) async {
    final local = await _store.readLocalCartOrEmpty(_userScope);
    final current = local.itemFor(productId)?.quantity ?? 0;
    return _queueSetQuantity(productId, current + quantity);
  }

  Future<Cart> _queueSetQuantity(String productId, int targetQuantity) async {
    ShopProduct? product;
    if (targetQuantity > 0) {
      final local = await _store.readLocalCartOrEmpty(_userScope);
      product =
          local.itemFor(productId)?.product ??
          await _store.readProduct(productId);
      if (product == null) {
        throw const ApiException(
          'This product is not available offline yet. Reconnect and try again.',
        );
      }
    }
    await _store.setLocalCartQuantityAndEnqueue(
      userScope: _userScope,
      product: product,
      productId: productId,
      targetQuantity: targetQuantity,
    );
    unawaited(synchronize());
    return _store.readLocalCartOrEmpty(_userScope);
  }

  Future<Cart> _queueClear() async {
    await _store.clearLocalCartAndEnqueue(_userScope);
    unawaited(synchronize());
    return const Cart(items: []);
  }

  Future<bool> _shouldQueueCartWrites() async {
    if (_isOffline()) return true;
    final pending = await _pendingCartOperationCount();
    if (pending == 0) return false;
    unawaited(synchronize());
    return true;
  }

  Future<int> _pendingCartOperationCount() => _store.pendingOperationCount(
    userScope: _userScope,
    entity: OfflineStore.shopCartEntity,
  );

  void _requireOnline(String action) {
    if (!_isOffline()) return;
    throw ApiException('$action requires an internet connection.');
  }

  bool _canUseLocalCopy(ApiException error) {
    if (error.outcomeUnknown) return true;
    final status = error.statusCode;
    return status != null && status >= 500;
  }

  bool _isPermanentRejection(ApiException error) =>
      const {400, 404, 409, 422}.contains(error.statusCode);

  Future<List<ShopProduct>> _storedProducts() => _store.readProducts();

  Future<List<ShopProduct>?> _filteredStoredProducts(
    String? categoryId,
    String? query,
  ) async {
    final products = await _storedProducts();
    if (products.isEmpty) return null;
    final category = categoryId?.trim();
    final search = query?.trim().toLowerCase();
    return products.where((product) {
      if (category != null &&
          category.isNotEmpty &&
          product.categoryId != category) {
        return false;
      }
      if (search == null || search.isEmpty) return true;
      return product.name.toLowerCase().contains(search) ||
          product.description.toLowerCase().contains(search) ||
          product.brand.toLowerCase().contains(search);
    }).toList();
  }

  Future<void> _cacheProducts(Iterable<ShopProduct> products) async {
    try {
      await _store.upsertProducts(products);
    } catch (_) {}
  }

  Future<void> _replaceLocalCart(Cart cart) async {
    try {
      await _store.replaceLocalCart(_userScope, cart);
    } catch (_) {}
  }

  Future<List<ShopCategory>> _readStoredCategories() async {
    try {
      final raw = await _store.readMetadata(_categoriesKey);
      if (raw == null || raw.isEmpty) return const [];
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((row) => ShopCategory.fromJson(Map<String, dynamic>.from(row)))
          .where((category) => category.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeStoredCategories(List<ShopCategory> categories) async {
    try {
      await _store.writeMetadata(
        _categoriesKey,
        jsonEncode(categories.map((category) => category.toJson()).toList()),
      );
    } catch (_) {}
  }
}

/// Result of one pass over the cart outbox.
enum _SyncOutcome {
  /// Every queued edit reached the server and the local cart mirrors it.
  drained,

  /// A newer edit replaced an operation mid-flight; another pass is needed.
  retryPending,

  /// A transport or unexpected failure stopped the pass; let backoff retry.
  stalled,
}
