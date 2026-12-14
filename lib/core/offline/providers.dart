import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'offline_database.dart';
import 'offline_store.dart';

final offlineDatabaseProvider = Provider<OfflineDatabase>((ref) {
  final database = OfflineDatabase.memory();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final offlineStoreProvider = Provider<OfflineStore>((ref) {
  return OfflineStore(ref.watch(offlineDatabaseProvider));
});

final apiCacheFallbackPathsProvider = StateProvider<Map<String, DateTime>>((
  ref,
) {
  return const {};
});
