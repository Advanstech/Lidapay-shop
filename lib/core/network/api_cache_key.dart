import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../offline/offline_identity.dart';
import '../offline/offline_store.dart';
import 'api_cache_policy.dart';
import 'token_store.dart';

Object? canonicalCacheValue(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => key.toString()).toList()..sort();
    return {for (final key in keys) key: canonicalCacheValue(value[key])};
  }
  if (value is Iterable) {
    return value.map(canonicalCacheValue).toList();
  }
  return value;
}

String apiCacheUserScope(ApiCachePolicy policy, TokenStore tokenStore) =>
    policy.shared ? OfflineStore.sharedScope : offlineUserScope(tokenStore);

String buildApiCacheKey({
  required String method,
  required String path,
  required String userScope,
  Map<String, dynamic>? queryParameters,
  Object? body,
}) {
  final canonical = jsonEncode({
    'method': method.toUpperCase(),
    'path': path,
    'userScope': userScope,
    'query': canonicalCacheValue(queryParameters ?? const <String, dynamic>{}),
    'body': canonicalCacheValue(body),
  });
  return sha256.convert(utf8.encode(canonical)).toString();
}
