import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'offline_database.dart';

Future<OfflineDatabase> openOfflineDatabaseWithRecovery(
  String encryptionKey,
) async {
  var database = OfflineDatabase(encryptionKey);
  if (await _probe(database)) return database;

  await _closeSilently(database);
  await _deleteUnreadableDatabaseFiles();
  database = OfflineDatabase(encryptionKey);
  if (await _probe(database)) return database;

  await _closeSilently(database);
  return OfflineDatabase.memory();
}

Future<void> _closeSilently(OfflineDatabase database) async {
  try {
    await database.close();
  } catch (_) {}
}

Future<bool> _probe(OfflineDatabase database) async {
  try {
    await database.customSelect('SELECT count(*) FROM sqlite_master').get();
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _deleteUnreadableDatabaseFiles() async {
  try {
    final directory = await getApplicationSupportDirectory();
    final base = '${directory.path}${Platform.pathSeparator}lidapay_offline';
    for (final path in [
      '$base.sqlite',
      '$base.sqlite-wal',
      '$base.sqlite-shm',
      '$base.sqlite-journal',
    ]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  } catch (_) {}
}
