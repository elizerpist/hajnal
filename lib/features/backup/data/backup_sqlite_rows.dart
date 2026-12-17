import 'package:sqlite3/sqlite3.dart';

/// Keep validation memory bounded to one row, and finalize even on rejection.
void visitBackupRows(
  Database db,
  String sql,
  void Function(Row row) visit, [
  List<Object?> parameters = const [],
]) {
  final statement = db.prepare(sql);
  try {
    final cursor = statement.selectCursor(parameters);
    while (cursor.moveNext()) {
      visit(cursor.current);
    }
  } finally {
    statement.dispose();
  }
}

Future<void> visitBackupRowsAsync(
  Database db,
  String sql,
  Future<void> Function(Row row) visit,
) async {
  final statement = db.prepare(sql);
  try {
    final cursor = statement.selectCursor();
    while (cursor.moveNext()) {
      await visit(cursor.current);
    }
  } finally {
    statement.dispose();
  }
}

bool hasBackupRow(
  Database db,
  String sql, [
  List<Object?> parameters = const [],
]) {
  final statement = db.prepare(sql);
  try {
    return statement.selectCursor(parameters).moveNext();
  } finally {
    statement.dispose();
  }
}
