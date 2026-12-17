import 'package:sqlite3/sqlite3.dart' as sqlite;

const _v25Columns = {
  'recovery_periods': ['name'],
  'survival_notes': ['local_date', 'revision'],
};

bool isV25DailySlotColumn(String table, String column) =>
    _v25Columns[table]?.contains(column) ?? false;

/// A disposable current-schema DB must omit v25 fields before posing as legacy.
void removeV25FieldsForLegacyFixture(sqlite.Database db) {
  for (final table in _v25Columns.entries) {
    for (final column in table.value) {
      db.execute('ALTER TABLE ${table.key} DROP COLUMN $column');
    }
  }
}
