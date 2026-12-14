import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../network/token_store.dart';

String offlineUserScope(TokenStore tokenStore) {
  final profile = tokenStore.profileJson ?? const <String, dynamic>{};
  for (final key in const ['_id', 'id', 'userId']) {
    final value = _usableIdentity(profile[key]);
    if (value != null) return 'user:$value';
  }
  final access = tokenStore.accessToken;
  if (access != null && access.isNotEmpty) {
    final subject = _jwtSubject(access);
    if (subject != null) return 'user:$subject';
    final digest = sha256.convert(utf8.encode(access)).toString();
    return 'token:${digest.substring(0, 24)}';
  }
  return 'anonymous';
}

String? _usableIdentity(Object? raw) {
  final value = raw?.toString().trim();
  if (value == null ||
      value.isEmpty ||
      value == 'undefined' ||
      value == 'null') {
    return null;
  }
  return value;
}

String? _jwtSubject(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
    payload += '=' * ((4 - payload.length % 4) % 4);
    final decoded = jsonDecode(utf8.decode(base64Decode(payload)));
    if (decoded is! Map) return null;
    for (final key in const ['sub', 'userId', '_id', 'id']) {
      final value = _usableIdentity(decoded[key]);
      if (value != null) return value;
    }
    return null;
  } catch (_) {
    return null;
  }
}
