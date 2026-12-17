import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart' hide MeetingOccurrence;
import '../../../core/database/history_scroll_fixture.dart';
import '../application/meeting_store.dart';

class MeetingRepository implements MeetingStore {
  MeetingRepository(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final HajnalDatabase _db;
  final DateTime Function() _now;

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  static DateTime _date(String value) => DateTime.parse(value);
  static DateTime _localDay(DateTime d) => DateTime(d.year, d.month, d.day);
  static const _select = '''
    SELECT m.id AS meeting_id, m.name, m.start_local_date, m.start_minute AS meeting_start,
      m.end_minute AS meeting_end, m.weekdays, m.online, m.location, m.address, m.link, m.closed,
      o.id AS occurrence_id, o.local_date, o.start_minute, o.end_minute,
      a.occurrence_id AS attended, a.period_id AS attendance_period,
      mem.id AS memory_id, mem.period_id AS memory_period, mem.body, mem.body_document
    FROM meetings m
    LEFT JOIN meeting_occurrences o ON o.meeting_id=m.id AND o.local_date >= ? AND o.local_date < ?
    LEFT JOIN meeting_attendances a ON a.occurrence_id=o.id
    LEFT JOIN meeting_memories mem ON mem.occurrence_id=o.id
    WHERE m.start_local_date < ? OR o.id IS NOT NULL
    ORDER BY m.id, o.local_date
  ''';
  Set<ResultSetImplementation> get _sources => {
    _db.meetings,
    _db.meetingOccurrences,
    _db.meetingAttendances,
    _db.meetingMemories,
  };

  MeetingDraft _draft(QueryRow row) => MeetingDraft(
    name: row.read<String>('name'),
    startDay: _date(row.read<String>('start_local_date')),
    startMinute: row.read<int>('meeting_start'),
    endMinute: row.read<int>('meeting_end'),
    weekdays: row
        .read<String>('weekdays')
        .split(',')
        .where((x) => x.isNotEmpty)
        .map(int.parse)
        .toSet(),
    online: row.read<bool>('online'),
    location: row.read<String>('location'),
    address: row.read<String>('address'),
    link: row.read<String>('link'),
    closed: row.read<bool>('closed'),
  );
  MeetingOccurrence _occurrence(QueryRow row) => MeetingOccurrence(
    meetingId: row.read<int>('meeting_id'),
    meeting: _draft(row),
    id: row.read<int>('occurrence_id'),
    day: _date(row.read<String>('local_date')),
    startMinute: row.read<int>('start_minute'),
    endMinute: row.read<int>('end_minute'),
    attended: row.readNullable<int>('attended') != null,
    memoryId: row.readNullable<int>('memory_id'),
    periodId:
        row.readNullable<int>('attendance_period') ??
        row.readNullable<int>('memory_period'),
    body: row.readNullable<String>('body') ?? '',
    bodyDocument: row.readNullable<String>('body_document'),
  );
  @override
  Stream<List<MeetingOccurrence>> watchRange(DateTime start, DateTime end) {
    final first = _localDay(start), last = _localDay(end);
    if (!last.isAfter(first)) throw ArgumentError('Empty meeting range');
    return _db
        .customSelect(
          _select,
          variables: [
            Variable(_day(first)),
            Variable(_day(last)),
            Variable(_day(last)),
          ],
          readsFrom: _sources,
        )
        .watch()
        .map((rows) {
          final meetings = <int, MeetingDraft>{};
          final saved = <String, MeetingOccurrence>{};
          for (final row in rows) {
            final meetingId = row.read<int>('meeting_id');
            meetings[meetingId] = _draft(row);
            if (row.readNullable<int>('occurrence_id') != null) {
              final item = _occurrence(row);
              saved['$meetingId:${_day(item.day)}'] = item;
            }
          }
          final items = <MeetingOccurrence>[...saved.values];
          for (final entry in meetings.entries) {
            final meeting = entry.value;
            for (
              var day = first;
              day.isBefore(last);
              day = DateTime(day.year, day.month, day.day + 1)
            ) {
              if (day.isBefore(_localDay(meeting.startDay))) continue;
              final scheduled = meeting.weekdays.isEmpty
                  ? _day(day) == _day(meeting.startDay)
                  : meeting.weekdays.contains(day.weekday);
              if (scheduled &&
                  !saved.containsKey('${entry.key}:${_day(day)}')) {
                items.add(
                  MeetingOccurrence(
                    meetingId: entry.key,
                    meeting: meeting,
                    day: day,
                    startMinute: meeting.startMinute,
                    endMinute: meeting.endMinute,
                  ),
                );
              }
            }
          }
          items.sort((a, b) {
            final c = a.startsAt.compareTo(b.startsAt);
            return c != 0 ? c : a.meetingId.compareTo(b.meetingId);
          });
          return List.unmodifiable(items);
        });
  }

  @override
  Stream<MeetingOccurrence?> watchOccurrence(int id) => _db
      .customSelect(
        '''
    SELECT m.id AS meeting_id, m.name, m.start_local_date, m.start_minute AS meeting_start,
      m.end_minute AS meeting_end, m.weekdays, m.online, m.location, m.address, m.link, m.closed,
      o.id AS occurrence_id, o.local_date, o.start_minute, o.end_minute,
      a.occurrence_id AS attended, a.period_id AS attendance_period,
      mem.id AS memory_id, mem.period_id AS memory_period, mem.body, mem.body_document
    FROM meeting_occurrences o JOIN meetings m ON m.id=o.meeting_id
    LEFT JOIN meeting_attendances a ON a.occurrence_id=o.id
    LEFT JOIN meeting_memories mem ON mem.occurrence_id=o.id WHERE o.id=?
  ''',
        variables: [Variable(id)],
        readsFrom: _sources,
      )
      .watchSingleOrNull()
      .map((row) => row == null ? null : _occurrence(row));
  @override
  Future<MeetingOccurrence> getOccurrence(int id) async =>
      await watchOccurrence(id).first ??
      (throw StateError('Meeting occurrence no longer exists'));

  @override
  Future<int> saveMeeting(MeetingDraft draft, {int? id}) async {
    if (draft.name.trim().isEmpty ||
        draft.startMinute < 0 ||
        draft.endMinute > 1440 ||
        draft.startMinute >= draft.endMinute ||
        draft.weekdays.any((day) => day < 1 || day > 7)) {
      throw ArgumentError('Invalid meeting');
    }
    final days = draft.weekdays.toList()..sort();
    final data = MeetingsCompanion(
      name: Value(draft.name.trim()),
      startLocalDate: Value(_day(draft.startDay)),
      startMinute: Value(draft.startMinute),
      endMinute: Value(draft.endMinute),
      weekdays: Value(days.join(',')),
      online: Value(draft.online),
      location: Value(draft.location.trim()),
      address: Value(draft.address.trim()),
      link: Value(draft.link.trim()),
      closed: Value(draft.closed),
    );
    if (id == null) return _db.into(_db.meetings).insert(data);
    return _db.transaction(() async {
      final before = await (_db.select(
        _db.meetings,
      )..where((m) => m.id.equals(id))).getSingleOrNull();
      if (before == null) throw StateError('Meeting no longer exists');
      await (_db.update(
        _db.meetings,
      )..where((m) => m.id.equals(id))).write(data);
      if (before.startLocalDate != _day(draft.startDay) ||
          before.startMinute != draft.startMinute ||
          before.endMinute != draft.endMinute ||
          before.weekdays != days.join(',')) {
        final rows = await (_db.select(_db.meetingOccurrences).join([
          leftOuterJoin(
            _db.meetingAttendances,
            _db.meetingAttendances.occurrenceId.equalsExp(
              _db.meetingOccurrences.id,
            ),
          ),
          leftOuterJoin(
            _db.meetingMemories,
            _db.meetingMemories.occurrenceId.equalsExp(
              _db.meetingOccurrences.id,
            ),
          ),
        ])..where(_db.meetingOccurrences.meetingId.equals(id))).get();
        for (final row in rows) {
          if (row.readTableOrNull(_db.meetingAttendances) != null ||
              row.readTableOrNull(_db.meetingMemories) != null) {
            continue;
          }
          final occurrence = row.readTable(_db.meetingOccurrences);
          final day = _date(occurrence.localDate);
          if (_scheduled(draft, day)) {
            await (_db.update(
              _db.meetingOccurrences,
            )..where((o) => o.id.equals(occurrence.id))).write(
              MeetingOccurrencesCompanion(
                startMinute: Value(draft.startMinute),
                endMinute: Value(draft.endMinute),
              ),
            );
          } else {
            await (_db.delete(
              _db.meetingOccurrences,
            )..where((o) => o.id.equals(occurrence.id))).go();
          }
        }
      }
      return id;
    });
  }

  static bool _scheduled(MeetingDraft draft, DateTime day) =>
      !day.isBefore(_localDay(draft.startDay)) &&
      (draft.weekdays.isEmpty
          ? _day(day) == _day(draft.startDay)
          : draft.weekdays.contains(day.weekday));

  @override
  Future<int> ensureOccurrence(int meetingId, DateTime day) =>
      _db.transaction(() async {
        final local = _localDay(day), key = _day(local);
        final existing =
            await (_db.select(_db.meetingOccurrences)..where(
                  (o) =>
                      o.meetingId.equals(meetingId) & o.localDate.equals(key),
                ))
                .getSingleOrNull();
        if (existing != null) return existing.id;
        final meeting = await (_db.select(
          _db.meetings,
        )..where((m) => m.id.equals(meetingId))).getSingle();
        final weekdays = meeting.weekdays.split(',');
        if (key.compareTo(meeting.startLocalDate) < 0 ||
            (meeting.weekdays.isEmpty
                ? key != meeting.startLocalDate
                : !weekdays.contains('${local.weekday}'))) {
          throw StateError('Not a scheduled occurrence');
        }
        return _db
            .into(_db.meetingOccurrences)
            .insert(
              MeetingOccurrencesCompanion.insert(
                meetingId: meetingId,
                localDate: key,
                startMinute: meeting.startMinute,
                endMinute: meeting.endMinute,
              ),
            );
      });

  Future<int?> _period(DateTime instant) async {
    final localDay = _day(instant);
    final rows =
        await (_db.select(_db.recoveryPeriods)..where(
              (p) =>
                  p.id.isNotValue(HistoryScrollFixture.periodId) &
                  p.startLocalDate.isSmallerOrEqualValue(localDay),
            ))
            .get();
    return _periodFromRows(rows, instant);
  }

  int? _periodFromRows(List<RecoveryPeriod> rows, DateTime instant) {
    final localDay = _day(instant);
    final eligible =
        rows.where((p) {
          if (p.startLocalDate.compareTo(localDay) > 0) return false;
          final createdLocalDay = _day(p.createdAtUtc.toLocal());
          return (p.createdAtUtc.compareTo(instant.toUtc()) <= 0 ||
                  localDay.compareTo(createdLocalDay) < 0) &&
              (p.closedAtUtc == null ||
                  instant.toUtc().isBefore(p.closedAtUtc!));
        }).toList()..sort((a, b) {
          final date = b.startLocalDate.compareTo(a.startLocalDate);
          if (date != 0) return date;
          return b.createdAtUtc.compareTo(a.createdAtUtc);
        });
    return eligible.isEmpty ? null : eligible.first.id;
  }

  /// Read-only preview shares the exact due-memory ownership rules with deletion.
  Future<Set<int>> periodDeletionOccurrenceIds(int periodId) async {
    final stored = await _db
        .customSelect(
          '''
      SELECT occurrence_id FROM meeting_attendances WHERE period_id = ?
      UNION SELECT occurrence_id FROM meeting_memories WHERE period_id = ?
      ''',
          variables: [Variable.withInt(periodId), Variable.withInt(periodId)],
        )
        .get();
    return {
      for (final row in stored) row.read<int>('occurrence_id'),
      for (final row in await _dueMemoryRowsForPeriod(periodId))
        row.readTable(_db.meetingOccurrences).id,
    };
  }

  Future<List<TypedResult>> _dueMemoryRowsForPeriod(int periodId) async {
    final now = _now();
    final periods = await (_db.select(
      _db.recoveryPeriods,
    )..where((p) => p.id.isNotValue(HistoryScrollFixture.periodId))).get();
    final rows =
        await (_db.select(_db.meetingMemories).join([
              innerJoin(
                _db.meetingOccurrences,
                _db.meetingOccurrences.id.equalsExp(
                  _db.meetingMemories.occurrenceId,
                ),
              ),
            ])..where(
              _db.meetingMemories.periodResolved.equals(false) &
                  _db.meetingOccurrences.localDate.isSmallerOrEqualValue(
                    _day(now),
                  ),
            ))
            .get();
    return rows.where((row) {
      final occurrence = row.readTable(_db.meetingOccurrences);
      final start = _date(
        occurrence.localDate,
      ).add(Duration(minutes: occurrence.startMinute));
      return !start.isAfter(now) && _periodFromRows(periods, start) == periodId;
    }).toList();
  }

  /// Called within the closed-period deletion transaction before its deletes.
  Future<void> resolveDueMemoriesForPeriod(int periodId) async {
    for (final row in await _dueMemoryRowsForPeriod(periodId)) {
      final memory = row.readTable(_db.meetingMemories);
      await (_db.update(
        _db.meetingMemories,
      )..where((m) => m.id.equals(memory.id))).write(
        MeetingMemoriesCompanion(
          periodId: Value(periodId),
          periodResolved: const Value(true),
        ),
      );
    }
  }

  @override
  Future<void> setAttendance(int occurrenceId, bool attended) =>
      _db.transaction(() async {
        final occurrence = await getOccurrence(occurrenceId);
        if (!attended) {
          await (_db.delete(
            _db.meetingAttendances,
          )..where((a) => a.occurrenceId.equals(occurrenceId))).go();
          return;
        }
        if (occurrence.startsAt.isAfter(_now())) {
          throw StateError('Future attendance is unavailable');
        }
        final current = await (_db.select(
          _db.meetingAttendances,
        )..where((a) => a.occurrenceId.equals(occurrenceId))).getSingleOrNull();
        final period = current != null
            ? current.periodId
            : await _period(occurrence.startsAt);
        if (current == null) {
          await _db
              .into(_db.meetingAttendances)
              .insert(
                MeetingAttendancesCompanion.insert(
                  occurrenceId: Value(occurrenceId),
                  periodId: Value(period),
                ),
              );
        }
        await (_db.update(
          _db.meetingMemories,
        )..where((m) => m.occurrenceId.equals(occurrenceId))).write(
          MeetingMemoriesCompanion(
            periodId: Value(period),
            periodResolved: const Value(true),
          ),
        );
      });
  @override
  Future<int> ensureMemory(int occurrenceId) => _db.transaction(() async {
    final existing = await (_db.select(
      _db.meetingMemories,
    )..where((m) => m.occurrenceId.equals(occurrenceId))).getSingleOrNull();
    if (existing != null) return existing.id;
    final occurrence = await getOccurrence(occurrenceId);
    final resolved =
        occurrence.attended || !occurrence.startsAt.isAfter(_now());
    final period = occurrence.attended
        ? occurrence.periodId
        : resolved
        ? await _period(occurrence.startsAt)
        : null;
    return _db
        .into(_db.meetingMemories)
        .insert(
          MeetingMemoriesCompanion.insert(
            occurrenceId: occurrenceId,
            periodId: Value(period),
            periodResolved: Value(resolved),
          ),
        );
  });
  @override
  Future<int> saveMemory(
    int occurrenceId,
    String text,
    String? document, {
    required int expectedMemoryId,
  }) => _db.transaction(() async {
    final id = expectedMemoryId;
    final existing =
        await (_db.select(_db.meetingMemories)..where(
              (m) => m.id.equals(id) & m.occurrenceId.equals(occurrenceId),
            ))
            .getSingleOrNull();
    if (existing == null) throw StateError('Meeting memory was deleted');
    final occurrence = await getOccurrence(occurrenceId);
    final resolved =
        existing.periodResolved ||
        occurrence.attended ||
        !occurrence.startsAt.isAfter(_now());
    final period = existing.periodResolved
        ? existing.periodId
        : occurrence.attended
        ? occurrence.periodId
        : resolved
        ? await _period(occurrence.startsAt)
        : null;
    await (_db.update(
      _db.meetingMemories,
    )..where((m) => m.id.equals(id))).write(
      MeetingMemoriesCompanion(
        body: Value(text),
        bodyDocument: Value(document),
        periodId: Value(period),
        periodResolved: Value(resolved),
      ),
    );
    return id;
  });
}
