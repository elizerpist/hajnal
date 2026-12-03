import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../../../core/database/history_scroll_fixture.dart';
import '../application/history_store.dart';

class HistoryRepository implements HistoryStore {
  HistoryRepository(this._db, {this.includeScrollFixture = false});
  final HajnalDatabase _db;
  final bool includeScrollFixture;

  @override
  Stream<List<HistoryPeriod>> watch() {
    // One SQLite snapshot, with one result row per period or event.
    return _db
        .customSelect(
          '''
      SELECT id AS period_id, 0 AS kind, id AS item_id, start_local_date AS day,
             created_at_utc AS instant, closed_at_utc AS closed,
             NULL AS body, NULL AS document, NULL AS note, NULL AS note_document
        FROM recovery_periods
      UNION ALL
      SELECT period_id, 1, id, NULL, created_at_utc, NULL, body, body_document, NULL, NULL
        FROM survival_notes WHERE period_id IS NOT NULL
      UNION ALL
      SELECT period_id, 2, id, local_date, NULL, NULL, body, body_document, note, note_document
        FROM daily_reflections WHERE completed = 1
      ORDER BY period_id, kind, item_id
      ''',
          readsFrom: {
            _db.recoveryPeriods,
            _db.survivalNotes,
            _db.dailyReflections,
          },
        )
        .watch()
        .map(_periods);
  }

  List<HistoryPeriod> _periods(List<QueryRow> rows) {
    final periods = <HistoryPeriod>[];
    QueryRow? chapter;
    var notes = <HistoryNote>[];
    var reflections = <HistoryReflection>[];

    void finishChapter() {
      final row = chapter;
      if (row == null) return;
      final id = row.read<int>('period_id');
      periods.add(
        HistoryPeriod(
          id: id,
          start: DateTime.parse(row.read<String>('day')),
          createdAt: row.read<DateTime>('instant').toUtc(),
          closedAt: row.readNullable<DateTime>('closed')?.toUtc(),
          notes: notes,
          reflections: reflections,
          isScrollFixture: id == HistoryScrollFixture.periodId,
        ),
      );
    }

    for (final row in rows) {
      final id = row.read<int>('period_id');
      if (!includeScrollFixture && id == HistoryScrollFixture.periodId) {
        continue;
      }
      final kind = row.read<int>('kind');
      if (kind != 0 && chapter?.read<int>('period_id') != id) continue;
      switch (kind) {
        case 0:
          finishChapter();
          chapter = row;
          notes = [];
          reflections = [];
        case 1:
          notes.add(
            HistoryNote(
              row.read<int>('item_id'),
              row.read<String>('body'),
              row.read<DateTime>('instant').toUtc(),
              document: row.readNullable<String>('document'),
            ),
          );
        case 2:
          reflections.add(
            HistoryReflection(
              row.read<int>('item_id'),
              DateTime.parse(row.read<String>('day')),
              row.read<String>('body'),
              document: row.readNullable<String>('document'),
              note: row.read<String>('note'),
              noteDocument: row.readNullable<String>('note_document'),
            ),
          );
      }
    }
    finishChapter();
    return List.unmodifiable(periods);
  }
}
