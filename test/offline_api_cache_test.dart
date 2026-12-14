import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/api_cache_key.dart';
import 'package:lidapay_app/core/network/api_client.dart';
import 'package:lidapay_app/core/network/api_endpoints.dart';
import 'package:lidapay_app/core/network/api_exception.dart';
import 'package:lidapay_app/core/network/token_store.dart';
import 'package:lidapay_app/core/offline/offline_database.dart';
import 'package:lidapay_app/core/offline/offline_identity.dart';
import 'package:lidapay_app/core/offline/offline_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StubAdapter implements HttpClientAdapter {
  Object? response;
  int status = 200;
  var throwNetwork = false;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (throwNetwork) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(response),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late OfflineDatabase database;
  late OfflineStore store;
  late StubAdapter adapter;
  late TokenStore tokenStore;
  late List<String> fallbackPaths;
  late List<String> freshPaths;
  var offline = false;

  Future<ApiClient> buildClient() async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    return ApiClient(
      dio: dio,
      refreshDio: refreshDio,
      tokenStore: tokenStore,
      offlineStore: store,
      isOffline: () => offline,
      onCacheFallback: (path, _) => fallbackPaths.add(path),
      onFreshResponse: freshPaths.add,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tokenStore = TokenStore(prefs, secrets: MemorySecretStore());
    database = OfflineDatabase.memory();
    store = OfflineStore(database);
    adapter = StubAdapter();
    fallbackPaths = [];
    freshPaths = [];
    offline = false;
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'returns cached GET data after a network failure and before trying offline',
    () async {
      final api = await buildClient();
      adapter.response = [
        {'id': 'p1', 'name': 'Cached phone'},
      ];

      final fresh = await api.getRaw(ApiEndpoints.shopProducts) as List;
      expect(fresh.single['id'], 'p1');
      expect(adapter.requests, hasLength(1));

      adapter.throwNetwork = true;
      final recovered = await api.getRaw(ApiEndpoints.shopProducts) as List;
      expect(recovered.single['name'], 'Cached phone');
      expect(adapter.requests, hasLength(2));

      offline = true;
      adapter.requests.clear();
      final preemptive = await api.getRaw(ApiEndpoints.shopProducts) as List;
      expect(preemptive.single['id'], 'p1');
      expect(adapter.requests, isEmpty);
      expect(freshPaths, [ApiEndpoints.shopProducts]);
      expect(fallbackPaths, [
        ApiEndpoints.shopProducts,
        ApiEndpoints.shopProducts,
      ]);
    },
  );

  test('expired cache is not used after an online failure but remains an offline snapshot', () async {
    final cacheKey = buildApiCacheKey(
      method: 'GET',
      path: ApiEndpoints.shopProducts,
      userScope: OfflineStore.sharedScope,
    );
    await store.writeApiCache(
      cacheKey: cacheKey,
      userScope: OfflineStore.sharedScope,
      path: ApiEndpoints.shopProducts,
      body: [
        {'id': 'expired-product'},
      ],
      freshFor: const Duration(milliseconds: -1),
    );
    final api = await buildClient();
    adapter.throwNetwork = true;

    await expectLater(
      api.getRaw(ApiEndpoints.shopProducts),
      throwsA(isA<ApiException>()),
    );

    offline = true;
    adapter.requests.clear();
    final snapshot = await api.getRaw(ApiEndpoints.shopProducts) as List;
    expect(snapshot.single['id'], 'expired-product');
    expect(adapter.requests, isEmpty);
  });

  test('scopes cached account responses to the signed-in user', () async {
    await tokenStore.saveSession(
      accessToken: 'token-one',
      profile: {'id': 'user-one'},
    );
    final api = await buildClient();
    adapter.response = {'balance': 42};
    expect((await api.get(ApiEndpoints.wallet))['balance'], 42);

    await tokenStore.saveSession(
      accessToken: 'token-two',
      profile: {'id': 'user-two'},
    );
    offline = true;
    adapter.throwNetwork = true;

    await expectLater(
      api.get(ApiEndpoints.wallet),
      throwsA(isA<ApiException>()),
    );
  });

  test(
    'fails uncacheable mutations before touching the network while offline',
    () async {
      final api = await buildClient();
      offline = true;

      await expectLater(
        api.postRaw(
          '/api/v1/payments/expresspay/initiate',
          body: {'amount': 1},
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('You are offline'),
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    },
  );

  test(
    'cacheable read-only POST catalogues are available offline by exact body',
    () async {
      final api = await buildClient();
      adapter.response = [
        {'dataCode': 'B1', 'price': 5},
      ];
      final body = {'network': 4};

      final fresh = await api.postRaw(
        ApiEndpoints.internetBundlelist,
        body: body,
      ) as List;
      expect(fresh.single['dataCode'], 'B1');
      expect(adapter.requests, hasLength(1));

      offline = true;
      adapter.requests.clear();
      final cached = await api.postRaw(
        ApiEndpoints.internetBundlelist,
        body: body,
      ) as List;
      expect(cached.single['price'], 5);
      expect(adapter.requests, isEmpty);
    },
  );

  test(
    'successful financial mutation invalidates cached balances and history',
    () async {
      await tokenStore.saveSession(
        accessToken: 'token-one',
        profile: {'id': 'user-one'},
      );
      final scope = offlineUserScope(tokenStore);
      final walletKey = buildApiCacheKey(
        method: 'GET',
        path: ApiEndpoints.wallet,
        userScope: scope,
      );
      await store.writeApiCache(
        cacheKey: walletKey,
        userScope: scope,
        path: ApiEndpoints.wallet,
        body: {'balance': 42},
      );
      const statusPath = '/api/v1/topups/topup-1';
      final statusKey = buildApiCacheKey(
        method: 'GET',
        path: statusPath,
        userScope: scope,
      );
      await store.writeApiCache(
        cacheKey: statusKey,
        userScope: scope,
        path: statusPath,
        body: {'status': 'pending'},
      );
      final api = await buildClient();
      adapter.response = {'success': true};

      await api.postRaw(ApiEndpoints.airtimeTopup, body: {'amount': 1});

      expect(await store.readApiCache(walletKey), isNull);
      expect(await store.readApiCache(statusKey), isNull);
    },
  );

  test(
    'successful cart mutation snapshots the cart for offline reads',
    () async {
      final api = await buildClient();
      adapter.response = {
        'items': [
          {
            'product': {'id': 'p1'},
            'quantity': 2,
          },
        ],
      };

      await api.postRaw(ApiEndpoints.shopCartAdd, body: {'productId': 'p1'});
      expect(adapter.requests, hasLength(1));

      offline = true;
      adapter.requests.clear();
      final cached = await api.getRaw(ApiEndpoints.shopCart) as Map;
      expect((cached['items'] as List).single['quantity'], 2);
      expect(adapter.requests, isEmpty);
    },
  );
}
