import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sqlite build exposes SQLite3MultipleCiphers encryption support', () {
    final database = sqlite3.openInMemory();
    addTearDown(database.close);

    expect(database.select('PRAGMA cipher'), isNotEmpty);
  });

  test('encrypted database rejects missing and wrong keys', () {
    final path =
        '${Directory.systemTemp.path}/lidapay-cipher-test-'
        '${DateTime.now().microsecondsSinceEpoch}.sqlite';
    final file = File(path);
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });

    final created = sqlite3.open(path);
    created.execute("PRAGMA key = 'correct-key'");
    created.execute('CREATE TABLE secure_cache (id INTEGER)');
    created.close();

    final unkeyed = sqlite3.open(path);
    expect(
      () => unkeyed.select('SELECT count(*) FROM sqlite_master'),
      throwsA(anything),
    );
    unkeyed.close();

    final wrongKey = sqlite3.open(path);
    wrongKey.execute("PRAGMA key = 'wrong-key'");
    expect(
      () => wrongKey.select('SELECT count(*) FROM sqlite_master'),
      throwsA(anything),
    );
    wrongKey.close();

    final keyed = sqlite3.open(path);
    keyed.execute("PRAGMA key = 'correct-key'");
    expect(keyed.select('SELECT count(*) FROM sqlite_master'), isNotEmpty);
    keyed.close();
  });
}
