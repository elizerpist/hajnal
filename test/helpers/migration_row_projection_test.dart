import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'migration_row_projection.dart';

sqlite.Database _fixture() => sqlite.sqlite3.openInMemory()
  ..execute('''
    CREATE TABLE legacy(id INTEGER PRIMARY KEY AUTOINCREMENT);
    INSERT INTO legacy(id) VALUES(7);
    CREATE TABLE practice_entries(id INTEGER PRIMARY KEY AUTOINCREMENT);
  ''');

Map<String, List<String>> _rows(sqlite.Database db) => {
  'sqlite_sequence': [
    for (final row in db.select('SELECT rowid,name,seq FROM sqlite_sequence'))
      jsonEncode(row.values.toList()),
  ]..sort(),
};

void main() {
  test('only the absent or new zero counter is outside the old snapshot', () {
    final db = _fixture();
    addTearDown(db.dispose);
    final before = _rows(db);
    expect(before['sqlite_sequence'], [
      jsonEncode([1, 'legacy', 7]),
    ]);
    expect(projectEmptyPracticeEntryCounter(db, _rows(db)), before);
    db.execute(
      "INSERT INTO sqlite_sequence(name,seq) VALUES('practice_entries',0)",
    );
    expect(projectEmptyPracticeEntryCounter(db, _rows(db)), before);

    db.execute(
      "UPDATE sqlite_sequence SET rowid=41,seq=99 WHERE name='legacy'",
    );
    final corrupted = projectEmptyPracticeEntryCounter(db, _rows(db));
    expect(corrupted, isNot(before));
    expect(corrupted['sqlite_sequence'], [
      jsonEncode([41, 'legacy', 99]),
    ]);
  });

  test('nonzero new counter and nonempty new table fail closed', () {
    final db = _fixture();
    addTearDown(db.dispose);
    db.execute(
      "INSERT INTO sqlite_sequence(name,seq) VALUES('practice_entries',1)",
    );
    expect(
      () => projectEmptyPracticeEntryCounter(db, _rows(db)),
      throwsA(isA<TestFailure>()),
    );

    db.execute('INSERT INTO practice_entries(id) VALUES(3)');
    db.execute(
      "UPDATE sqlite_sequence SET seq=0 WHERE name='practice_entries'",
    );
    expect(
      () => projectEmptyPracticeEntryCounter(db, _rows(db)),
      throwsA(isA<TestFailure>()),
    );
  });
}
