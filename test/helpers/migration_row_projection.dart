import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// SQLite may materialize a zero AUTOINCREMENT counter for an empty INSERT
/// SELECT. Only that new, empty table's exact tuple is outside the old snapshot.
Map<String, List<String>> projectEmptyPracticeEntryCounter(
  sqlite.Database db,
  Map<String, List<String>> rows,
) {
  expect(db.select('SELECT * FROM practice_entries'), isEmpty);
  final added = db.select(
    "SELECT rowid,name,seq FROM sqlite_sequence WHERE name='practice_entries'",
  );
  expect(added.length, lessThanOrEqualTo(1));
  expect(added.map((row) => row['seq']), everyElement(0));
  final addedTuples = {
    for (final row in added) jsonEncode(row.values.toList()),
  };
  return {
    ...rows,
    if (rows.containsKey('sqlite_sequence'))
      'sqlite_sequence': [
        for (final row in rows['sqlite_sequence']!)
          if (!addedTuples.contains(row)) row,
      ],
  };
}
