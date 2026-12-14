import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/api_exception.dart';
import 'package:lidapay_app/core/offline/offline_database.dart';
import 'package:lidapay_app/core/offline/offline_store.dart';
import 'package:lidapay_app/features/shop/data/offline_first_shop_repository.dart';
import 'package:lidapay_app/features/shop/data/shop_models.dart';
import 'package:lidapay_app/features/shop/data/shop_repository.dart';

const _scope = 'user:test-user';

ShopProduct product({String id = 'p1', double price = 25}) => ShopProduct(
  id: id,
  name: 'Test Product $id',
  categoryId: 'c1',
  price: price,
  currency: 'GHS',
  imageAsset: 'https://example.com/$id.png',
  stock: 20,
  rating: 4.5,
  sold: 12,
  description: 'Cached product',
);

class FakeRemoteShopRepository implements ShopRepository {
  FakeRemoteShopRepository({List<ShopProduct>? catalog})
    : catalog = catalog ?? [product()];

  final List<ShopProduct> catalog;
  Cart cart = const Cart(items: []);
  var addCalls = 0;
  var updateCalls = 0;
  var removeCalls = 0;
  var clearCalls = 0;
  var getProductsCalls = 0;
  var throwAfterApplyingWrite = false;
  var checkoutSucceeds = false;
  var checkoutCalls = 0;
  Future<void> Function()? beforeAdd;
  ApiException? getCartError;
  ApiException? writeError;

  void _setQuantity(String productId, int quantity) {
    final items = [...cart.items];
    final index = items.indexWhere((item) => item.product.id == productId);
    if (quantity <= 0) {
      if (index >= 0) items.removeAt(index);
    } else {
      final existing = index >= 0 ? items[index].product : null;
      final itemProduct =
          existing ??
          catalog.firstWhere(
            (item) => item.id == productId,
            orElse: () => product(id: productId),
          );
      final next = CartItem(product: itemProduct, quantity: quantity);
      if (index >= 0) {
        items[index] = next;
      } else {
        items.add(next);
      }
    }
    cart = Cart(items: items);
  }

  Future<T> _writeResult<T>(T value) {
    if (throwAfterApplyingWrite) {
      throw const ApiException('Connection dropped', outcomeUnknown: true);
    }
    return Future.value(value);
  }

  @override
  Future<Cart> getCart() async {
    final error = getCartError;
    if (error != null) throw error;
    return cart;
  }

  @override
  Future<Cart> addToCart(String productId, {int quantity = 1}) async {
    addCalls++;
    await beforeAdd?.call();
    final writeError = this.writeError;
    if (writeError != null) throw writeError;
    final current = cart.itemFor(productId)?.quantity ?? 0;
    _setQuantity(productId, current + quantity);
    return _writeResult(cart);
  }

  @override
  Future<Cart> updateQuantity(String productId, int quantity) {
    updateCalls++;
    final writeError = this.writeError;
    if (writeError != null) throw writeError;
    _setQuantity(productId, quantity);
    return _writeResult(cart);
  }

  @override
  Future<Cart> removeFromCart(String productId) {
    removeCalls++;
    _setQuantity(productId, 0);
    return _writeResult(cart);
  }

  @override
  Future<Cart> clearCart() {
    clearCalls++;
    cart = const Cart(items: []);
    return _writeResult(cart);
  }

  @override
  Future<List<ShopProduct>> getProducts({String? categoryId, String? query}) {
    getProductsCalls++;
    return Future.value(catalog);
  }

  @override
  Future<List<ShopProduct>> getFeaturedProducts() async => catalog;

  @override
  Future<ShopProduct?> getProduct(String id) async {
    for (final item in catalog) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<List<ShopCategory>> getCategories() async => const [];

  @override
  Future<DeliveryQuote> getDeliveryQuote(ShippingAddress shippingAddress) =>
      throw UnimplementedError();

  @override
  Future<ShopOrder> checkout({
    required ShippingAddress shippingAddress,
    String paymentMethod = 'momo',
    double deliveryFee = 0,
    double? deliveryDistanceKm,
    String? clientReference,
  }) {
    if (!checkoutSucceeds) throw UnimplementedError();
    checkoutCalls++;
    final itemCount = cart.itemCount;
    cart = const Cart(items: []);
    return Future.value(
      ShopOrder(
        id: 'order-1',
        reference: 'LPS-TEST',
        itemCount: itemCount,
        total: 0,
        currency: 'GHS',
        placedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<ShopOrder>> getOrders({int page = 1, int limit = 20}) =>
      throw UnimplementedError();

  @override
  Future<ShopOrder?> getOrder(String id) => throw UnimplementedError();

  @override
  Future<ShopOrder?> getOrderByNumber(String orderNumber) =>
      throw UnimplementedError();

  @override
  Future<ShopOrderTracking?> getOrderTracking(String id) =>
      throw UnimplementedError();

  @override
  Future<ShopOrder> cancelOrder(String id, {String? reason}) =>
      throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late OfflineDatabase database;
  late OfflineStore store;

  setUp(() {
    database = OfflineDatabase.memory();
    store = OfflineStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('OfflineStore', () {
    test('keeps local carts isolated by user scope', () async {
      await store.replaceLocalCart(
        _scope,
        Cart(items: [CartItem(product: product(), quantity: 2)]),
      );

      expect((await store.readLocalCart(_scope))?.itemCount, 2);
      expect(await store.readLocalCart('user:other'), isNull);
    });

    test('coalesces quantity operations and clear supersedes them', () async {
      await store.enqueueCartQuantity(
        userScope: _scope,
        productId: 'p1',
        targetQuantity: 2,
      );
      await store.enqueueCartQuantity(
        userScope: _scope,
        productId: 'p1',
        targetQuantity: 5,
      );

      var pending = await store.pendingOperations(
        userScope: _scope,
        entity: OfflineStore.shopCartEntity,
      );
      expect(pending, hasLength(1));
      expect(jsonDecode(pending.single.payload)['targetQuantity'], 5);

      await store.enqueueCartClear(_scope);
      pending = await store.pendingOperations(
        userScope: _scope,
        entity: OfflineStore.shopCartEntity,
      );
      expect(pending, hasLength(1));
      expect(pending.single.operation, OfflineStore.clearCartOperation);
    });

    test(
      'watching pending cart operations emits initial and changed counts',
      () async {
        final stream = store.watchPendingOperationCount(
          userScope: _scope,
          entity: OfflineStore.shopCartEntity,
        );
        final emitted = <int>[];
        final subscription = stream.listen(emitted.add);
        addTearDown(subscription.cancel);
        await pumpEventQueue();
        expect(emitted, [0]);

        await store.setLocalCartQuantityAndEnqueue(
          userScope: _scope,
          product: product(),
          productId: 'p1',
          targetQuantity: 2,
        );
        await pumpEventQueue();
        final operation = (await store.pendingOperations(
          userScope: _scope,
          entity: OfflineStore.shopCartEntity,
        )).single;
        await store.deleteOperation(operation);
        await pumpEventQueue();

        expect(emitted, [0, 1, 0]);
      },
    );

    test(
      'clearing user data removes scoped cache but retains shared cache',
      () async {
        await store.writeApiCache(
          cacheKey: 'user-key',
          userScope: _scope,
          path: '/api/v1/wallet',
          body: {'balance': 10},
        );
        await store.writeApiCache(
          cacheKey: 'shared-key',
          userScope: OfflineStore.sharedScope,
          path: '/api/v1/shop/products',
          body: const [],
        );
        await store.replaceLocalCart(
          _scope,
          Cart(items: [CartItem(product: product(), quantity: 1)]),
        );
        await store.enqueueCartQuantity(
          userScope: _scope,
          productId: 'p1',
          targetQuantity: 1,
        );

        await store.clearUserScopedData();

        expect(await store.readApiCache('user-key'), isNull);
        expect(await store.readApiCache('shared-key'), isNotNull);
        expect(await store.readLocalCart(_scope), isNull);
        expect(
          await store.pendingOperationCount(
            userScope: _scope,
            entity: OfflineStore.shopCartEntity,
          ),
          0,
        );
      },
    );
  });

  group('OfflineFirstShopRepository', () {
    test('serves and stores catalog products while offline', () async {
      var offline = false;
      final remote = FakeRemoteShopRepository();
      final repository = OfflineFirstShopRepository(
        remote,
        store,
        userScope: _scope,
        isOffline: () => offline,
      );

      final fresh = await repository.getProducts();
      expect(fresh, hasLength(1));
      expect(await store.readProduct('p1'), isNotNull);
      expect(remote.getProductsCalls, 1);

      offline = true;
      final cached = await repository.getProducts();
      expect(cached, hasLength(1));
      expect(cached.single.id, 'p1');
      expect(remote.getProductsCalls, 1);
    });

    test(
      'queues offline cart edits, coalesces them, and syncs desired quantity',
      () async {
        var offline = true;
        final remote = FakeRemoteShopRepository();
        final repository = OfflineFirstShopRepository(
          remote,
          store,
          userScope: _scope,
          isOffline: () => offline,
        );
        await store.upsertProducts([product()]);

        var cart = await repository.addToCart('p1', quantity: 2);
        expect(cart.itemCount, 2);
        cart = await repository.updateQuantity('p1', 4);
        expect(cart.itemCount, 4);
        expect(remote.addCalls, 0);
        expect(remote.updateCalls, 0);
        expect(
          await store.pendingOperationCount(
            userScope: _scope,
            entity: OfflineStore.shopCartEntity,
          ),
          1,
        );

        offline = false;
        await repository.synchronize();

        expect(remote.addCalls, 1);
        expect(remote.updateCalls, 0);
        expect(remote.cart.itemFor('p1')?.quantity, 4);
        expect(
          await store.pendingOperationCount(
            userScope: _scope,
            entity: OfflineStore.shopCartEntity,
          ),
          0,
        );
        expect((await store.readLocalCartOrEmpty(_scope)).itemCount, 4);
      },
    );

    test('serializes concurrent offline cart additions', () async {
      final remote = FakeRemoteShopRepository();
      final repository = OfflineFirstShopRepository(
        remote,
        store,
        userScope: _scope,
        isOffline: () => true,
      );
      await store.upsertProducts([product()]);

      await Future.wait([
        repository.addToCart('p1'),
        repository.addToCart('p1'),
        repository.addToCart('p1'),
      ]);

      expect((await store.readLocalCartOrEmpty(_scope)).itemCount, 3);
      final pending = await store.pendingOperations(
        userScope: _scope,
        entity: OfflineStore.shopCartEntity,
      );
      expect(pending, hasLength(1));
      expect(jsonDecode(pending.single.payload)['targetQuantity'], 3);
    });

    test(
      'does not duplicate a server write after an uncertain add response',
      () async {
        final remote = FakeRemoteShopRepository()
          ..throwAfterApplyingWrite = true;
        final repository = OfflineFirstShopRepository(
          remote,
          store,
          userScope: _scope,
          isOffline: () => false,
        );
        await store.upsertProducts([product()]);

        final local = await repository.addToCart('p1', quantity: 1);
        expect(local.itemCount, 1);
        expect(remote.addCalls, 1);

        await repository.synchronize();
        await pumpEventQueue();

        expect(remote.addCalls, 1);
        expect(remote.cart.itemFor('p1')?.quantity, 1);
        expect(
          await store.pendingOperationCount(
            userScope: _scope,
            entity: OfflineStore.shopCartEntity,
          ),
          0,
        );
      },
    );

    test('successful checkout clears the offline cart snapshot', () async {
      final remote = FakeRemoteShopRepository()..checkoutSucceeds = true;
      final repository = OfflineFirstShopRepository(
        remote,
        store,
        userScope: _scope,
        isOffline: () => false,
      );
      await remote.addToCart('p1', quantity: 2);
      await repository.getCart();
      expect((await store.readLocalCartOrEmpty(_scope)).itemCount, 2);

      await repository.checkout(
        shippingAddress: const ShippingAddress(
          fullName: 'Test User',
          phone: '0240000000',
          addressLine1: '1 Test Street',
          city: 'Accra',
          region: 'Greater Accra',
          country: 'Ghana',
        ),
      );

      expect((await store.readLocalCartOrEmpty(_scope)).items, isEmpty);
    });

    test('keeps a cart edit made while a sync request is in flight', () async {
      var offline = true;
      final gate = Completer<void>();
      final remote = FakeRemoteShopRepository()..beforeAdd = () => gate.future;
      final repository = OfflineFirstShopRepository(
        remote,
        store,
        userScope: _scope,
        isOffline: () => offline,
      );
      await store.upsertProducts([product()]);

      await repository.addToCart('p1', quantity: 1);
      expect(remote.addCalls, 0);

      offline = false;
      final sync = repository.synchronize();
      await pumpEventQueue();
      expect(remote.addCalls, 1);

      // The customer taps "+" while the sync round-trip is still open. The
      // queued row is rewritten in place to 5; the running pass must not
      // delete it after applying the stale payload.
      await repository.updateQuantity('p1', 5);
      expect((await store.readLocalCartOrEmpty(_scope)).itemCount, 5);

      gate.complete();
      await sync;
      await pumpEventQueue();

      expect(remote.cart.itemFor('p1')?.quantity, 5);
      expect((await store.readLocalCartOrEmpty(_scope)).itemCount, 5);
      expect(
        await store.pendingOperationCount(
          userScope: _scope,
          entity: OfflineStore.shopCartEntity,
        ),
        0,
      );
    });

    test(
      'records the reason a permanently rejected edit was dropped',
      () async {
        var offline = true;
        final remote = FakeRemoteShopRepository();
        final repository = OfflineFirstShopRepository(
          remote,
          store,
          userScope: _scope,
          isOffline: () => offline,
        );
        await store.upsertProducts([product()]);
        await repository.addToCart('p1', quantity: 2);

        offline = false;
        remote.writeError = const ApiException(
          'Only 1 left in stock.',
          statusCode: 409,
        );
        await repository.synchronize();

        // The rejected operation is gone, so the reason must be readable once
        // (and only once) for the cart screen to show it.
        expect(
          await store.pendingOperationCount(
            userScope: _scope,
            entity: OfflineStore.shopCartEntity,
          ),
          0,
        );
        expect(await store.takeCartSyncError(_scope), 'Only 1 left in stock.');
        expect(await store.takeCartSyncError(_scope), isNull);
      },
    );

    test('checkout waits for an in-flight cart write', () async {
      final gate = Completer<void>();
      final remote = FakeRemoteShopRepository()
        ..checkoutSucceeds = true
        ..beforeAdd = () => gate.future;
      final repository = OfflineFirstShopRepository(
        remote,
        store,
        userScope: _scope,
        isOffline: () => false,
      );

      final addFuture = repository.addToCart('p1', quantity: 1);
      await pumpEventQueue();
      expect(remote.addCalls, 1);

      final checkoutFuture = repository.checkout(
        shippingAddress: const ShippingAddress(
          fullName: 'Test User',
          phone: '0240000000',
          addressLine1: '1 Test Street',
          city: 'Accra',
          region: 'Greater Accra',
          country: 'Ghana',
        ),
      );
      await pumpEventQueue();
      expect(remote.checkoutCalls, 0);

      gate.complete();
      await addFuture;
      await checkoutFuture;
      expect(remote.checkoutCalls, 1);
    });

    test(
      'blocks checkout while offline or while cart operations are pending',
      () async {
        var offline = true;
        final remote = FakeRemoteShopRepository();
        final repository = OfflineFirstShopRepository(
          remote,
          store,
          userScope: _scope,
          isOffline: () => offline,
        );
        const address = ShippingAddress(
          fullName: 'Test User',
          phone: '0240000000',
          addressLine1: '1 Test Street',
          city: 'Accra',
          region: 'Greater Accra',
          country: 'Ghana',
        );

        await expectLater(
          repository.checkout(shippingAddress: address),
          throwsA(isA<ApiException>()),
        );

        await store.upsertProducts([product()]);
        await repository.addToCart('p1');
        offline = false;
        await expectLater(
          repository.checkout(shippingAddress: address),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('still syncing'),
            ),
          ),
        );
      },
    );
  });
}
