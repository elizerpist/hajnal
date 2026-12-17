import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart';
import '../../../core/database/history_scroll_fixture.dart';
import '../application/history_store.dart';
import 'history_event_owner.dart';
import '../../panic/data/panic_repository.dart';
import '../../reflection/data/practice_entry_repository.dart';
import '../../reflection/data/reflection_repository.dart';
import '../../recovery/data/recovery_repository.dart';
import '../../meetings/data/meeting_repository.dart';

class HistoryRepository
    implements
        HistoryStore,
        HistoryRenaming,
        HistoryPeriodRenaming,
        HistoryPeriodSummaryReader {
  HistoryRepository(this._db, {this.includeScrollFixture = false});
  final HajnalDatabase _db;
  final bool includeScrollFixture;

  @override
  Future<HistoryPeriodSummary> readPeriodSummary(
    int periodId,
  ) => _db.transaction(() async {
    final row = await _db
        .customSelect(
          '''
      SELECT
        (SELECT COUNT(*) FROM sponsor_topics WHERE discussed_period_id = ?) AS sponsor_topics
      FROM recovery_periods WHERE id = ? AND closed_at_utc IS NOT NULL
      ''',
          variables: [Variable.withInt(periodId), Variable.withInt(periodId)],
        )
        .getSingleOrNull();
    if (row == null) throw StateError('A lezárt időszak már nem található.');
    return HistoryPeriodSummary(
      meetings: (await MeetingRepository(
        _db,
      ).periodDeletionOccurrenceIds(periodId)).length,
      sponsorTopics: row.read<int>('sponsor_topics'),
    );
  });

  @override
  Future<void> renamePeriod(int id, String title) =>
      RecoveryRepository.renamePeriod(_db, id, title);

  @override
  Future<void> renameEvent(
    HistoryEvent event,
    String title,
  ) => _db.transaction(() async {
    await verifyHistoryEventOwner(_db, event);
    if (event.type == HistoryEventType.note && event.noteId != null) {
      await PanicRepository(_db).renameNote(event.noteId!, title);
    } else if (event.type == HistoryEventType.practice &&
        event.practiceEntryId != null) {
      await PracticeEntryRepository(_db).rename(event.practiceEntryId!, title);
    } else if (event.type == HistoryEventType.reflection &&
        event.reflectionId != null) {
      await ReflectionRepository.renameTitle(_db, event.reflectionId!, title);
    } else {
      throw StateError('Ez az esemény nem nevezhető át.');
    }
  });

  @override
  Stream<List<HistoryPeriod>> watch() {
    // One SQLite snapshot, with one result row per period or event.
    return _db
        .customSelect(
          '''
      SELECT legacy.*,NULL AS card_id,NULL AS card_title,NULL AS card_text,NULL AS answer FROM (
      SELECT id AS period_id, 0 AS kind, id AS item_id, start_local_date AS day,
             created_at_utc AS instant, closed_at_utc AS closed,
             NULL AS body, NULL AS document, NULL AS note, NULL AS note_document, NULL AS title, NULL AS meeting_memory_id, name AS period_name
        FROM recovery_periods
      UNION ALL
      SELECT period_id, 1, id, local_date, created_at_utc, NULL, body, body_document, NULL, NULL, title, NULL, NULL
        FROM survival_notes WHERE period_id IS NOT NULL AND published = 1
      UNION ALL
      SELECT period_id, 2, id, local_date, NULL, NULL, body, body_document, note, note_document, title, NULL, NULL
        FROM daily_reflections WHERE completed = 1
      UNION ALL
      SELECT a.period_id, 3, o.id, printf('%s %02d:%02d', o.local_date, o.start_minute / 60, o.start_minute % 60),
             NULL, NULL, m.name, NULL, memory.body, memory.body_document, NULL, memory.id, NULL
        FROM meeting_attendances a
        JOIN meeting_occurrences o ON o.id = a.occurrence_id
        JOIN meetings m ON m.id = o.meeting_id
        LEFT JOIN meeting_memories memory ON memory.occurrence_id=o.id AND memory.period_id=a.period_id
       WHERE a.period_id IS NOT NULL
      UNION ALL
      SELECT discussed_period_id, 4, id, NULL, discussed_at_utc, NULL, title, NULL, takeaway, takeaway_document, NULL, NULL, NULL
        FROM sponsor_topics WHERE discussed_period_id IS NOT NULL
      ) legacy
      UNION ALL
      SELECT period_id,5,id,local_date,NULL,NULL,note,note_document,NULL,NULL,title,NULL,NULL,card_id,card_title,card_text,answer
      FROM practice_entries WHERE completed=1
      ORDER BY period_id, kind, item_id
      ''',
          readsFrom: {
            _db.recoveryPeriods,
            _db.survivalNotes,
            _db.dailyReflections,
            _db.practiceEntries,
            _db.meetings,
            _db.meetingOccurrences,
            _db.meetingAttendances,
            _db.meetingMemories,
            _db.sponsorTopics,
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
    var practices = <HistoryPractice>[];
    var meetings = <HistoryMeeting>[];
    var sponsorTopics = <HistorySponsorTopic>[];

    void finishChapter() {
      final row = chapter;
      if (row == null) return;
      final id = row.read<int>('period_id');
      periods.add(
        HistoryPeriod(
          id: id,
          name: row.readNullable<String>('period_name'),
          start: DateTime.parse(row.read<String>('day')),
          createdAt: row.read<DateTime>('instant').toUtc(),
          closedAt: row.readNullable<DateTime>('closed')?.toUtc(),
          notes: notes,
          reflections: reflections,
          practices: practices,
          meetings: meetings,
          sponsorTopics: sponsorTopics,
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
          practices = [];
          meetings = [];
          sponsorTopics = [];
        case 1:
          notes.add(
            HistoryNote(
              row.read<int>('item_id'),
              row.read<String>('body'),
              row.read<DateTime>('instant').toUtc(),
              localDate: row.readNullable<String>('day') == null
                  ? null
                  : DateTime.parse(row.read<String>('day')),
              document: row.readNullable<String>('document'),
              title: row.readNullable<String>('title'),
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
              title: row.readNullable<String>('title'),
            ),
          );
        case 3:
          meetings.add(
            HistoryMeeting(
              row.read<int>('item_id'),
              DateTime.parse(row.read<String>('day')),
              row.read<String>('body'),
              memoryId: row.readNullable<int>('meeting_memory_id'),
              note: row.readNullable<String>('note') ?? '',
              document: row.readNullable<String>('note_document'),
            ),
          );
        case 5:
          practices.add(
            HistoryPractice(
              row.read<int>('item_id'),
              DateTime.parse(row.read<String>('day')),
              row.read<String>('body'),
              title: row.readNullable<String>('title'),
              document: row.readNullable<String>('document'),
              cardId: row.readNullable<int>('card_id'),
              cardTitle: row.readNullable<String>('card_title'),
              cardText: row.read<String>('card_text'),
              answer: row.readNullable<String>('answer'),
            ),
          );
        case 4:
          sponsorTopics.add(
            HistorySponsorTopic(
              row.read<int>('item_id'),
              row.read<DateTime>('instant').toUtc(),
              row.read<String>('body'),
              row.read<String>('note'),
              document: row.readNullable<String>('note_document'),
            ),
          );
      }
    }
    finishChapter();
    return List.unmodifiable(periods);
  }
}
