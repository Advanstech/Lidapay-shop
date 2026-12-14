import 'dart:convert';
import 'dart:math';

import '../network/token_store.dart';

class OfflineDatabaseSecurity {
  OfflineDatabaseSecurity._();

  static const _keyName = 'lidapay.offline_database_key.v1';

  static Future<String> loadOrCreateKey(SecretStore secrets) async {
    final existing = await secrets.read(_keyName);
    if (existing != null && _isValid(existing)) return existing;
    final key = _generate();
    await secrets.write(_keyName, key);
    return key;
  }

  static bool _isValid(String encoded) {
    try {
      return base64Url.decode(encoded).length == 32;
    } catch (_) {
      return false;
    }
  }

  static String _generate() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }
}
