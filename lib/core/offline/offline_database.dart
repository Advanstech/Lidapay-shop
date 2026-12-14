import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'offline_database.g.dart';

@DataClassName('ApiCacheEntry')
class ApiCacheEntries extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get userScope => text()();
  TextColumn get path => text()();
  TextColumn get body => text()();
  IntColumn get fetchedAt => integer()();
  IntColumn get expiresAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

@DataClassName('CachedProduct')
class CachedProductEntries extends Table {
  TextColumn get productId => text()();
  TextColumn get payload => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {productId};
}

@DataClassName('LocalCartItem')
class LocalCartItemEntries extends Table {
  TextColumn get userScope => text()();
  TextColumn get productId => text()();
  IntColumn get quantity => integer()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get productPayload => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {userScope, productId};
}

@DataClassName('OutboxOperation')
class OutboxOperationEntries extends Table {
  IntColumn get localId => integer().autoIncrement()();
  TextColumn get operationId => text().unique()();
  TextColumn get userScope => text()();
  TextColumn get entity => text()();
  TextColumn get operation => text()();
  TextColumn get payload => text()();
  IntColumn get createdAt => integer()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
}

@DataClassName('SyncMetadataEntry')
class SyncMetadataEntries extends Table {
  TextColumn get metadataKey => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {metadataKey};
}

@DriftDatabase(
  tables: [
    ApiCacheEntries,
    CachedProductEntries,
    LocalCartItemEntries,
    OutboxOperationEntries,
    SyncMetadataEntries,
  ],
)
class OfflineDatabase extends _$OfflineDatabase {
  OfflineDatabase(String encryptionKey) : super(_openEncrypted(encryptionKey));

  OfflineDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _openEncrypted(String encryptionKey) {
    return driftDatabase(
      name: 'lidapay_offline',
      native: DriftNativeOptions(
        setup: (db) {
          final cipher = db.select('PRAGMA cipher');
          if (cipher.isEmpty) {
            throw UnsupportedError(
              'The encrypted offline database requires SQLite3MultipleCiphers.',
            );
          }
          final escapedKey = encryptionKey.replaceAll("'", "''");
          db.execute("PRAGMA key = '$escapedKey'");
          db.execute('SELECT count(*) FROM sqlite_master');
        },
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }
}
