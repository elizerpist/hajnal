import 'package:drift/drift.dart';
import '../../../core/database/hajnal_database.dart'
    hide SponsorTopic, SponsorAppointment;
import '../application/sponsor_store.dart';

class SponsorRepository implements SponsorStore {
  SponsorRepository(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final HajnalDatabase _db;
  final DateTime Function() _now;

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<SponsorContact?> read() => (_db.select(
    _db.sponsorContacts,
  )..where((contact) => contact.id.equals(1))).getSingleOrNull();

  // Onboarding changes only these fields, preserving profile details.
  Future<void> save(String name, String phone) =>
      updateContact(name: name, phone: phone);

  @override
  Stream<SponsorProfile?> watchContact() =>
      (_db.select(
        _db.sponsorContacts,
      )..where((c) => c.id.equals(1))).watchSingleOrNull().map(
        (c) => c == null
            ? null
            : SponsorProfile(
                name: c.name,
                phone: c.phone,
                sinceLocalDate: c.sinceLocalDate == null
                    ? null
                    : DateTime.parse(c.sinceLocalDate!),
                anytime: c.anytime,
              ),
      );

  @override
  Future<void> updateContact({
    String? name,
    String? phone,
    DateTime? sinceLocalDate,
    bool clearSince = false,
    bool? anytime,
  }) => _db.transaction(() async {
    await _db
        .into(_db.sponsorContacts)
        .insert(
          SponsorContactsCompanion.insert(id: const Value(1), name: ''),
          mode: InsertMode.insertOrIgnore,
        );
    await (_db.update(_db.sponsorContacts)..where((c) => c.id.equals(1))).write(
      SponsorContactsCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        phone: phone == null ? const Value.absent() : Value(phone.trim()),
        sinceLocalDate: clearSince
            ? const Value(null)
            : sinceLocalDate == null
            ? const Value.absent()
            : Value(_day(sinceLocalDate)),
        anytime: anytime == null ? const Value.absent() : Value(anytime),
      ),
    );
  });

  @override
  Stream<List<SponsorTimeWindow>> watchAvailability() =>
      (_db.select(
        _db.sponsorAvailability,
      )..orderBy([(w) => OrderingTerm.asc(w.weekday)])).watch().map(
        (rows) => rows
            .map(
              (w) => SponsorTimeWindow(
                weekday: w.weekday,
                startMinute: w.startMinute,
                endMinute: w.endMinute,
                enabled: w.enabled,
              ),
            )
            .toList(),
      );

  @override
  Future<void> setAvailability(SponsorTimeWindow window) async {
    if (window.weekday < 1 ||
        window.weekday > 7 ||
        window.startMinute < 0 ||
        window.endMinute > 1440 ||
        window.startMinute >= window.endMinute) {
      throw ArgumentError('Érvénytelen időablak.');
    }
    await _db
        .into(_db.sponsorAvailability)
        .insertOnConflictUpdate(
          SponsorAvailabilityCompanion.insert(
            weekday: Value(window.weekday),
            startMinute: window.startMinute,
            endMinute: window.endMinute,
            enabled: Value(window.enabled),
          ),
        );
  }

  @override
  Stream<List<SponsorBackup>> watchBackups() =>
      (_db.select(
        _db.sponsorBackupContacts,
      )..orderBy([(c) => OrderingTerm.asc(c.id)])).watch().map(
        (rows) => rows
            .map((c) => SponsorBackup(id: c.id, name: c.name, phone: c.phone))
            .toList(),
      );

  @override
  Future<int> saveBackup({
    int? id,
    required String name,
    required String phone,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('A név kötelező.');
    if (id == null) {
      return _db
          .into(_db.sponsorBackupContacts)
          .insert(
            SponsorBackupContactsCompanion.insert(
              name: trimmed,
              phone: Value(phone.trim()),
            ),
          );
    }
    final count =
        await (_db.update(
          _db.sponsorBackupContacts,
        )..where((c) => c.id.equals(id))).write(
          SponsorBackupContactsCompanion(
            name: Value(trimmed),
            phone: Value(phone.trim()),
          ),
        );
    if (count != 1) throw StateError('A kapcsolat már nem található.');
    return id;
  }

  @override
  Future<void> deleteBackup(int id) async {
    await (_db.delete(
      _db.sponsorBackupContacts,
    )..where((c) => c.id.equals(id))).go();
  }

  @override
  Stream<List<SponsorAppointment>> watchAppointments() =>
      (_db.select(_db.sponsorAppointments)..orderBy([
            (a) => OrderingTerm.desc(a.localDate),
            (a) => OrderingTerm.desc(a.minute),
          ]))
          .watch()
          .map(
            (rows) => rows
                .map(
                  (a) => SponsorAppointment(
                    id: a.id,
                    localDate: DateTime.parse(a.localDate),
                    minute: a.minute,
                  ),
                )
                .toList(),
          );

  @override
  Future<int> saveAppointment(DateTime day, int minute) =>
      _db.transaction(() async {
        if (minute < 0 || minute >= 1440) {
          throw ArgumentError('Érvénytelen időpont.');
        }
        final profile = await read();
        if (profile != null && !profile.anytime) {
          final window = await (_db.select(
            _db.sponsorAvailability,
          )..where((w) => w.weekday.equals(day.weekday))).getSingleOrNull();
          if (window == null ||
              !window.enabled ||
              minute < window.startMinute ||
              minute >= window.endMinute) {
            throw StateError('Az időpont kívül esik az elérhetőségen.');
          }
        }
        return _db
            .into(_db.sponsorAppointments)
            .insert(
              SponsorAppointmentsCompanion.insert(
                localDate: _day(day),
                minute: minute,
              ),
            );
      });

  @override
  Future<void> deleteAppointment(int id) async {
    await (_db.delete(
      _db.sponsorAppointments,
    )..where((a) => a.id.equals(id))).go();
  }

  @override
  Stream<List<SponsorTopic>> watchTopics() =>
      (_db.select(_db.sponsorTopics)..orderBy([
            (t) => OrderingTerm.desc(t.createdAtUtc),
            (t) => OrderingTerm.desc(t.id),
          ]))
          .watch()
          .map(
            (rows) => rows
                .map(
                  (t) => SponsorTopic(
                    id: t.id,
                    title: t.title,
                    takeaway: t.takeaway,
                    takeawayDocument: t.takeawayDocument,
                    createdAtUtc: t.createdAtUtc,
                    updatedAtUtc: t.updatedAtUtc,
                    discussedAtUtc: t.discussedAtUtc,
                    discussedPeriodId: t.discussedPeriodId,
                  ),
                )
                .toList(),
          );

  @override
  Future<int> saveTopic(String title, {int? id}) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError('A téma címe kötelező.');
    final now = _now().toUtc();
    if (id == null) {
      return _db
          .into(_db.sponsorTopics)
          .insert(
            SponsorTopicsCompanion.insert(
              title: trimmed,
              createdAtUtc: now,
              updatedAtUtc: now,
            ),
          );
    }
    final count =
        await (_db.update(
          _db.sponsorTopics,
        )..where((t) => t.id.equals(id))).write(
          SponsorTopicsCompanion(
            title: Value(trimmed),
            updatedAtUtc: Value(now),
          ),
        );
    if (count != 1) throw StateError('A téma már nem található.');
    return id;
  }

  @override
  Future<void> discussTopic(int id, String takeaway, String? document) =>
      _db.transaction(() async {
        final topic = await (_db.select(
          _db.sponsorTopics,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (topic == null) throw StateError('A téma már nem található.');
        if (topic.discussedAtUtc != null) return;
        final period = await (_db.select(
          _db.recoveryPeriods,
        )..where((p) => p.closedAtUtc.isNull())).getSingleOrNull();
        if (period == null) throw StateError('Nincs aktív időszak.');
        final now = _now().toUtc();
        await (_db.update(
          _db.sponsorTopics,
        )..where((t) => t.id.equals(id) & t.discussedAtUtc.isNull())).write(
          SponsorTopicsCompanion(
            takeaway: Value(takeaway),
            takeawayDocument: Value(document),
            discussedAtUtc: Value(now),
            discussedPeriodId: Value(period.id),
            updatedAtUtc: Value(now),
          ),
        );
      });

  @override
  Future<void> updateTakeaway(
    int id,
    String title,
    String takeaway,
    String? document,
  ) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError('A téma címe kötelező.');
    final count =
        await (_db.update(
          _db.sponsorTopics,
        )..where((t) => t.id.equals(id) & t.discussedAtUtc.isNotNull())).write(
          SponsorTopicsCompanion(
            title: Value(trimmed),
            takeaway: Value(takeaway),
            takeawayDocument: Value(document),
            updatedAtUtc: Value(_now().toUtc()),
          ),
        );
    if (count != 1) throw StateError('Az útravaló már nem található.');
  }

  @override
  Future<void> deleteTopic(int id) async {
    final count = await (_db.delete(
      _db.sponsorTopics,
    )..where((t) => t.id.equals(id))).go();
    if (count != 1) throw StateError('A téma már nem található.');
  }

  @override
  Future<void> clearTopics() async {
    await _db.delete(_db.sponsorTopics).go();
  }

  Future<void> deleteDiscussedForPeriod(int periodId) async {
    await (_db.delete(
      _db.sponsorTopics,
    )..where((t) => t.discussedPeriodId.equals(periodId))).go();
  }
}
