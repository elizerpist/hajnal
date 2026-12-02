import 'package:drift/drift.dart';

part 'hajnal_database.g.dart';

class UtcInstant extends TypeConverter<DateTime, DateTime> {
  const UtcInstant();
  @override
  DateTime fromSql(DateTime fromDb) => fromDb.toUtc();
  @override
  DateTime toSql(DateTime value) => value.toUtc();
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX one_active_period ON recovery_periods ((1)) WHERE closed_at_utc IS NULL',
)
class RecoveryPeriods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get startLocalDate => text()();
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  Column<DateTime> get closedAtUtc =>
      dateTime().map(const UtcInstant()).nullable()();
}

class ArtworkOverrides extends Table {
  TextColumn get role => text()();
  TextColumn get filename => text()();
  TextColumn get revision => text()();
  @override
  Set<Column> get primaryKey => {role};
}

class LockSettings extends Table {
  IntColumn get id => integer()();
  IntColumn get mode => integer()();
  TextColumn get credentialSlot => text().nullable()();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  IntColumn get retryDeadline => integer().withDefault(const Constant(0))();
  TextColumn get retryBoot => text().withDefault(const Constant(''))();
  @override
  Set<Column> get primaryKey => {id};
}

class OnboardingProfiles extends Table {
  IntColumn get id => integer()();
  TextColumn get motivation => text().withDefault(const Constant(''))();
  IntColumn get modules => integer().withDefault(const Constant(0))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {id};
}

class SponsorContacts extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  @override
  Set<Column> get primaryKey => {id};
}

class OnboardingDrafts extends Table {
  IntColumn get id => integer()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {id};
}

class StyleSettings extends Table {
  IntColumn get id => integer()();
  IntColumn get revision => integer()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {id};
}

class SurvivalSessions extends Table {
  IntColumn get id => integer()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {id};
}

class SurvivalNotes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get body => text()();
  TextColumn get bodyDocument => text().nullable()();
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  IntColumn get periodId =>
      integer().nullable().references(RecoveryPeriods, #id)();
}

@TableIndex.sql(
  "CREATE UNIQUE INDEX one_active_practice ON practice_cards(status) WHERE status = 'active'",
)
@DataClassName('PracticeCardData')
class PracticeCards extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get cardText => text()();
  TextColumn get title => text().nullable()();
  TextColumn get promptKind => text().nullable()();
  TextColumn get status => text()();
  TextColumn get sourceReference => text().nullable()();
  TextColumn get sourceName => text().nullable()();
  TextColumn get sourceText => text().nullable()();
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  Column<DateTime> get updatedAtUtc => dateTime().map(const UtcInstant())();
  Column<DateTime> get activatedAtUtc =>
      dateTime().map(const UtcInstant()).nullable()();
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX reflection_period_day ON daily_reflections(period_id, local_date)',
)
class DailyReflections extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get periodId => integer().references(RecoveryPeriods, #id)();
  TextColumn get localDate => text()();
  IntColumn get mood => integer().nullable()();
  TextColumn get prompt => text().withDefault(const Constant('best'))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get bodyDocument => text().nullable()();
  TextColumn get noteDocument => text().nullable()();
  TextColumn get practiceSnapshot => text().nullable()();
  TextColumn get observation => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
}

@TableIndex.sql(
  'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos(reflection_id, created_at_utc, memo_id)',
)
class VoiceMemos extends Table {
  TextColumn get memoId => text()();
  IntColumn get reflectionId => integer().references(
    DailyReflections,
    #id,
    onDelete: KeyAction.cascade,
  )();
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get byteLength => integer().withDefault(const Constant(0))();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  @override
  Set<Column> get primaryKey => {memoId};
}

class VoiceCleanup extends Table {
  TextColumn get memoId => text()();
  @override
  Set<Column> get primaryKey => {memoId};
}

class DictationSettings extends Table {
  IntColumn get id => integer()();
  TextColumn get engine => text()();
  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    RecoveryPeriods,
    ArtworkOverrides,
    LockSettings,
    OnboardingProfiles,
    SponsorContacts,
    OnboardingDrafts,
    StyleSettings,
    SurvivalSessions,
    SurvivalNotes,
    PracticeCards,
    DailyReflections,
    VoiceMemos,
    VoiceCleanup,
    DictationSettings,
  ],
)
class HajnalDatabase extends _$HajnalDatabase {
  HajnalDatabase(super.executor);

  @override
  int get schemaVersion => 11;

  Future<void> _voiceTrigger() => customStatement(
    'CREATE TRIGGER IF NOT EXISTS voice_memo_cleanup AFTER DELETE ON voice_memos '
    'BEGIN INSERT OR IGNORE INTO voice_cleanup(memo_id) VALUES (OLD.memo_id); END',
  );

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'INSERT INTO lock_settings (id, mode) VALUES (1, 0)',
      );
      await _voiceTrigger();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(lockSettings);
        await customStatement(
          'INSERT INTO lock_settings (id, mode) VALUES (1, 0)',
        );
      }
      if (from < 3) {
        await m.createTable(onboardingProfiles);
        await m.createTable(sponsorContacts);
        await m.createTable(onboardingDrafts);
      }
      if (from < 4) {
        await m.createTable(styleSettings);
      }
      if (from < 5) {
        await m.createTable(survivalSessions);
        await m.createTable(survivalNotes);
      }
      if (from < 7) {
        await m.createTable(practiceCards);
        await customStatement(
          "CREATE UNIQUE INDEX one_active_practice ON practice_cards(status) WHERE status = 'active'",
        );
      }
      if (from >= 5 && from < 6) {
        await m.addColumn(survivalNotes, survivalNotes.periodId);
      }
      if (from < 8) {
        await m.createTable(dailyReflections);
        await customStatement(
          'CREATE UNIQUE INDEX reflection_period_day ON daily_reflections(period_id, local_date)',
        );
      }
      if (from >= 5 && from < 9) {
        await m.addColumn(survivalNotes, survivalNotes.bodyDocument);
      }
      if (from >= 8 && from < 9) {
        await m.addColumn(dailyReflections, dailyReflections.bodyDocument);
        await m.addColumn(dailyReflections, dailyReflections.noteDocument);
      }
      if (from < 10) {
        await m.createTable(voiceCleanup);
        await m.createTable(voiceMemos);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos(reflection_id, created_at_utc, memo_id)',
        );
        await _voiceTrigger();
      }
      if (from < 11) {
        await m.createTable(dictationSettings);
      }
    },
    beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
  );
}
