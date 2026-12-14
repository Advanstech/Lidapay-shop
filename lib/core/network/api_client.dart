import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../constants/app_constants.dart';
import '../device/device_identity.dart';
import '../notifications/push_notification_service.dart';
import '../offline/offline_identity.dart';
import '../offline/offline_store.dart';
import '../offline/providers.dart';
import 'api_cache_key.dart';
import 'api_cache_policy.dart';
import 'api_endpoints.dart';
import 'api_exception.dart';
import 'connectivity_service.dart';
import 'token_store.dart';

/// Centralized Dio client against the live backend. Injects the stored
/// bearer token and transparently refreshes it on 401 (single-flight:
/// concurrent failures share one refresh) before retrying once.
class ApiClient {
  ApiClient({
    Dio? dio,
    Dio? refreshDio,
    required this.tokenStore,
    this.deviceIdentity,
    this.deviceTokenProvider,
    this.onReachable,
    this.offlineStore,
    this.isOffline,
    this.onCacheFallback,
    this.onFreshResponse,
  }) : _dio = dio ?? _buildDio(),
       _refreshDio = refreshDio ?? _buildDio() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokenStore.accessToken;
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers.putIfAbsent('X-Request-Id', _uuid.v4);
          if (kDebugMode) {
            debugPrint(
              '🌐 API REQUEST[${options.method}] => ${options.uri}'
              '${options.data != null ? ' | body: ${_redact(options.data)}' : ''}',
            );
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          // The host answered: hard proof the device is online, whatever the
          // connectivity plugin claims.
          onReachable?.call();
          if (kDebugMode) {
            debugPrint(
              '✅ API RESPONSE[${response.statusCode}] => '
              '${response.requestOptions.uri}',
            );
          }
          handler.next(response);
        },
        onError: (error, handler) async {
          // A status code means the request reached the backend and came
          // back; only a transport failure leaves reachability unproven.
          if (error.response != null) onReachable?.call();
          if (kDebugMode) {
            debugPrint(
              '❌ API ERROR[${error.response?.statusCode ?? error.type.name}] => '
              '${error.requestOptions.method} ${error.requestOptions.uri} | '
              'response: ${_redact(error.response?.data) ?? error.message}',
            );
          }
          final hadBearer =
              error.requestOptions.headers['Authorization'] != null;
          if (error.response?.statusCode != 401 || !hadBearer) {
            return handler.next(error);
          }
          final options = error.requestOptions;
          if (options.extra['authRetried'] == true) {
            await tokenStore.clear(clearBiometric: true);
            return handler.next(error);
          }
          try {
            final access = await _refreshAccessToken();
            if (access == null) return handler.next(error);
            if (!const ['GET', 'HEAD', 'OPTIONS'].contains(options.method)) {
              return handler.next(error);
            }
            options.extra['authRetried'] = true;
            options.headers['Authorization'] = 'Bearer $access';
            final response = await _dio.fetch<dynamic>(options);
            return handler.resolve(response);
          } on DioException catch (e) {
            return handler.next(e);
          }
        },
      ),
    );
  }

  static const _sensitiveKeys = <String>{
    'password',
    'token',
    'refreshtoken',
    'accesstoken',
    'authorization',
    'secret',
    'otp',
    'pin',
  };

  static Object? _redact(Object? value, [String? key]) {
    if (value == null) return null;
    if (value is Map) {
      return {
        for (final entry in value.entries)
          '${entry.key}': _redact(entry.value, '${entry.key}'),
      };
    }
    if (value is List) {
      return value.map((e) => _redact(e)).toList();
    }
    final k = (key ?? '').toLowerCase();
    if (_sensitiveKeys.any(k.contains) && value is String) {
      return value.length <= 8 ? '***' : '${value.substring(0, 4)}***';
    }
    return value;
  }

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStore tokenStore;
  final DeviceIdentity? deviceIdentity;
  final String? Function()? deviceTokenProvider;

  /// Fired whenever the backend answers (any status), so the connectivity
  /// banner can trust real traffic over the OS radio report.
  final VoidCallback? onReachable;

  final OfflineStore? offlineStore;
  final bool Function()? isOffline;
  final void Function(String path, DateTime fetchedAt)? onCacheFallback;
  final void Function(String path)? onFreshResponse;

  Future<String?>? _refreshing;

  static const _uuid = Uuid();

  static Dio _buildDio() => Dio(
    BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      // Fail fast on a dead link (common on mobile handovers) but allow slow
      // provider round-trips (Reloadly/Prymo) to finish.
      connectTimeout: AppConstants.apiConnectTimeout,
      sendTimeout: AppConstants.apiConnectTimeout,
      receiveTimeout: AppConstants.apiTimeout,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async =>
      _mapResponse(await getRaw(path, queryParameters: queryParameters));

  /// For endpoints whose response body is not a JSON object
  /// (e.g. GET /users/points returns a bare number).
  Future<dynamic> getRaw(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) => _requestWithCache(
    method: 'GET',
    path: path,
    queryParameters: queryParameters,
    call: () => _dio.get<dynamic>(path, queryParameters: queryParameters),
  );

  Future<Map<String, dynamic>> post(String path, {Object? body}) async =>
      _mapResponse(await postRaw(path, body: body));

  /// For POST endpoints whose response body is not a JSON object
  /// (e.g. POST /internet/bundlelist returns a bare array).
  Future<dynamic> postRaw(
    String path, {
    Object? body,
    Map<String, dynamic>? headers,
  }) async {
    final response = await _requestWithCache(
      method: 'POST',
      path: path,
      body: body,
      call: () => _dio.post<dynamic>(
        path,
        data: body,
        options: headers == null ? null : Options(headers: headers),
      ),
    );
    await _afterSuccessfulMutation('POST', path, response);
    return response;
  }

  Future<dynamic> putRaw(String path, {Object? body}) async {
    final response = await _requestWithCache(
      method: 'PUT',
      path: path,
      body: body,
      call: () => _dio.put<dynamic>(path, data: body),
    );
    await _afterSuccessfulMutation('PUT', path, response);
    return response;
  }

  Future<Map<String, dynamic>> put(String path, {Object? body}) async =>
      _mapResponse(await putRaw(path, body: body));

  Future<Map<String, dynamic>> delete(String path, {Object? body}) async =>
      _mapResponse(await deleteRaw(path, body: body));

  /// DELETE endpoints sometimes answer with a plain acknowledgement string.
  Future<dynamic> deleteRaw(String path, {Object? body}) async {
    final response = await _requestWithCache(
      method: 'DELETE',
      path: path,
      body: body,
      call: () => _dio.delete<dynamic>(path, data: body),
    );
    await _afterSuccessfulMutation('DELETE', path, response);
    return response;
  }

  Map<String, dynamic> _mapResponse(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw == null) return <String, dynamic>{};
    return Map<String, dynamic>.from(raw as Map);
  }

  Future<dynamic> _requestWithCache({
    required String method,
    required String path,
    required Future<Response<dynamic>> Function() call,
    Map<String, dynamic>? queryParameters,
    Object? body,
  }) async {
    final policy = ApiCachePolicy.forRequest(method, path);
    if (policy == null && (isOffline?.call() ?? false)) {
      throw const ApiException(
        'You are offline. Reconnect to use live balances, payments, quotes, and account changes.',
        outcomeUnknown: true,
      );
    }
    final store = offlineStore;
    String? cacheKey;
    String? userScope;
    if (policy != null && store != null) {
      userScope = apiCacheUserScope(policy, tokenStore);
      cacheKey = buildApiCacheKey(
        method: method,
        path: path,
        userScope: userScope,
        queryParameters: queryParameters,
        body: body,
      );
      if (isOffline?.call() ?? false) {
        final cached = await _readCachedBody(cacheKey, allowExpired: true);
        if (cached.found) {
          onCacheFallback?.call(path, cached.fetchedAt ?? DateTime.now());
          return cached.value;
        }
      }
    }

    try {
      final response = await _requestRaw(call);
      onFreshResponse?.call(path);
      if (policy != null && store != null && cacheKey != null) {
        await _writeCachedBody(
          cacheKey: cacheKey,
          userScope: userScope!,
          path: path,
          body: response,
          freshFor: policy.freshFor,
        );
      }
      return response;
    } on ApiException catch (error) {
      if (cacheKey != null && _canUseCacheAfter(error)) {
        final cached = await _readCachedBody(cacheKey);
        if (cached.found) {
          onCacheFallback?.call(path, cached.fetchedAt ?? DateTime.now());
          return cached.value;
        }
      }
      rethrow;
    }
  }

  bool _canUseCacheAfter(ApiException error) {
    if (error.outcomeUnknown) return true;
    final status = error.statusCode;
    return status != null && status >= 500;
  }

  Future<({bool found, Object? value, DateTime? fetchedAt})> _readCachedBody(
    String cacheKey, {
    bool allowExpired = false,
  }) async {
    try {
      final row = await offlineStore?.readApiCache(cacheKey);
      if (row == null) return (found: false, value: null, fetchedAt: null);
      final expiresAt = row.expiresAt;
      if (!allowExpired &&
          expiresAt != null &&
          expiresAt <= DateTime.now().millisecondsSinceEpoch) {
        return (found: false, value: null, fetchedAt: null);
      }
      return (
        found: true,
        value: jsonDecode(row.body),
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(row.fetchedAt),
      );
    } catch (_) {
      return (found: false, value: null, fetchedAt: null);
    }
  }

  Future<void> _writeCachedBody({
    required String cacheKey,
    required String userScope,
    required String path,
    required Object? body,
    required Duration freshFor,
  }) async {
    try {
      await offlineStore?.writeApiCache(
        cacheKey: cacheKey,
        userScope: userScope,
        path: path,
        body: body,
        freshFor: freshFor,
      );
    } catch (_) {}
  }

  Future<void> _afterSuccessfulMutation(
    String method,
    String path,
    Object? response,
  ) async {
    final store = offlineStore;
    if (store == null) return;
    if (method == 'POST' && ApiCachePolicy.forRequest('POST', path) != null) {
      return;
    }
    final scope = offlineUserScope(tokenStore);
    try {
      if (path == ApiEndpoints.shopCartAdd ||
          path == ApiEndpoints.shopCartUpdate ||
          path == ApiEndpoints.shopCartRemove ||
          path == ApiEndpoints.shopCartClear) {
        await _writeCartSnapshot(store, scope, response);
        return;
      }
      if (path == ApiEndpoints.shopCheckout) {
        await _invalidateUserPaths(store, scope, [
          ApiEndpoints.shopCart,
          ApiEndpoints.shopOrders,
        ]);
        return;
      }
      if (path.startsWith('${ApiEndpoints.shopOrders}/') &&
          path.endsWith('/cancel')) {
        await _invalidateUserPaths(store, scope, [ApiEndpoints.shopOrders]);
        return;
      }
      if (path == ApiEndpoints.updateProfile) {
        await _invalidateUserPaths(store, scope, [
          ApiEndpoints.profile,
          ApiEndpoints.wallet,
          ApiEndpoints.userAccount,
        ]);
        return;
      }
      if (path.startsWith(ApiEndpoints.notifications)) {
        await _invalidateUserPaths(store, scope, [ApiEndpoints.notifications]);
        return;
      }
      if (_isAccountAffectingMutation(path)) {
        await _invalidateUserPaths(store, scope, [
          ApiEndpoints.wallet,
          ApiEndpoints.userAccount,
          ApiEndpoints.points,
          ApiEndpoints.transactions,
          '/api/v1/lida-value',
          '/api/v1/lida-value-wallet',
          '/api/v1/lidapoints',
          ApiEndpoints.affiliateSummary,
          '/api/v1/recipient-decisions/',
          '/api/v1/topups/',
          '/api/v1/transaction-status/',
        ]);
      }
    } catch (_) {}
  }

  bool _isAccountAffectingMutation(String path) {
    if (const {
      ApiEndpoints.airtimeTopup,
      ApiEndpoints.internetBuydata,
      ApiEndpoints.reloadlyRecharge,
      ApiEndpoints.reloadlyDataBuy,
      ApiEndpoints.advansisInitiate,
      ApiEndpoints.advansisQuery,
      ApiEndpoints.gtPayPay,
      ApiEndpoints.gtPayQuery,
      ApiEndpoints.gtPayStatus,
      ApiEndpoints.lidaValueUse,
      ApiEndpoints.lidaValueSend,
      ApiEndpoints.lidaValueSell,
      ApiEndpoints.lidaValueConvert,
    }.contains(path)) {
      return true;
    }
    if (ApiEndpoints.lidapointsRedeemConfirm.contains(path)) return true;
    return path.startsWith('/api/v1/recipient-decisions/') &&
        path.endsWith('/respond');
  }

  Future<void> _writeCartSnapshot(
    OfflineStore store,
    String scope,
    Object? response,
  ) async {
    if (response == null) return;
    final policy = ApiCachePolicy.forRequest('GET', ApiEndpoints.shopCart);
    await store.writeApiCache(
      cacheKey: buildApiCacheKey(
        method: 'GET',
        path: ApiEndpoints.shopCart,
        userScope: scope,
      ),
      userScope: scope,
      path: ApiEndpoints.shopCart,
      body: response,
      freshFor: policy?.freshFor ?? const Duration(minutes: 10),
    );
  }

  Future<void> _invalidateUserPaths(
    OfflineStore store,
    String scope,
    List<String> pathPrefixes,
  ) async {
    for (final prefix in pathPrefixes) {
      await store.deleteApiCacheForPath(userScope: scope, pathPrefix: prefix);
    }
  }

  Future<dynamic> _requestRaw(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<String?> _refreshAccessToken() {
    final pending = _refreshing ??= _doRefresh();
    return pending.whenComplete(() {
      if (identical(_refreshing, pending)) _refreshing = null;
    });
  }

  Future<String?> _doRefresh() async {
    final refreshToken = tokenStore.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      await tokenStore.clear(clearBiometric: true);
      return null;
    }
    try {
      final fcm = deviceTokenProvider?.call();
      final identity = deviceIdentity;
      final res = await _refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.refresh,
        data: {
          'refreshToken': refreshToken,
          if (fcm != null && fcm.isNotEmpty) 'deviceToken': fcm,
          if (identity != null) ...{
            'devicePlatform': identity.platform,
            if (identity.deviceId.isNotEmpty &&
                identity.deviceId.toLowerCase() != 'unknown')
              'deviceId': identity.deviceId,
            if (identity.appVersion.isNotEmpty)
              'appVersion': identity.appVersion,
            if (identity.locale.isNotEmpty) 'locale': identity.locale,
          },
        },
      );
      final raw = res.data ?? const <String, dynamic>{};
      final data = raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : raw;
      final access = (data['access_token'] ?? data['accessToken'] ?? '')
          .toString();
      final next = (data['refresh_token'] ?? data['refreshToken'] ?? '')
          .toString();
      if (access.isEmpty) {
        await tokenStore.clear(clearBiometric: true);
        return null;
      }
      await tokenStore.saveSession(
        accessToken: access,
        refreshToken: next.isEmpty ? null : next,
      );
      return access;
    } on DioException catch (e) {
      // Only an explicit rejection of the refresh token ends the session.
      // Timeouts, offline, and 5xx are transient: keep the tokens so the next
      // request (or app resume) can try again instead of forcing a re-login.
      final code = e.response?.statusCode;
      if (code == 400 || code == 401 || code == 403) {
        await tokenStore.clear(clearBiometric: true);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    tokenStore: ref.watch(tokenStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
    deviceTokenProvider: () =>
        ref.read(pushNotificationServiceProvider).currentToken,
    onReachable: () => ref.read(connectivityServiceProvider).reportReachable(),
    offlineStore: ref.watch(offlineStoreProvider),
    isOffline: () => !ref.read(connectivityServiceProvider).isOnline,
    onCacheFallback: (path, fetchedAt) {
      final notifier = ref.read(apiCacheFallbackPathsProvider.notifier);
      notifier.state = {...notifier.state, path: fetchedAt};
    },
    onFreshResponse: (path) {
      final notifier = ref.read(apiCacheFallbackPathsProvider.notifier);
      if (notifier.state.containsKey(path)) {
        notifier.state = {...notifier.state}..remove(path);
      }
    },
  );
});
