import 'dart:convert';
import 'dart:math';
import 'package:drift/drift.dart';
import '../../features/milestones/domain/forest_choice.dart';
import '../../features/milestones/domain/water_view_data.dart';
import '../../features/milestones/domain/path_rules.dart';
import '../../features/milestones/domain/milestone_definition.dart';

part 'hajnal_database.g.dart';

const hajnalDatabaseSchemaVersion = 25;
const voiceMemoCleanupTriggerSql =
    'CREATE TRIGGER IF NOT EXISTS voice_memo_cleanup AFTER DELETE ON voice_memos '
    'BEGIN INSERT OR IGNORE INTO voice_cleanup(memo_id) VALUES (OLD.memo_id); END';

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
  TextColumn get name => text().nullable()();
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
  TextColumn get sinceLocalDate => text().nullable()();
  BoolColumn get anytime => boolean().withDefault(const Constant(true))();
  @override
  Set<Column> get primaryKey => {id};
}

class SponsorAvailability extends Table {
  IntColumn get weekday => integer()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  @override
  Set<Column> get primaryKey => {weekday};
  @override
  List<String> get customConstraints => [
    'CHECK (weekday BETWEEN 1 AND 7)',
    'CHECK (start_minute >= 0 AND end_minute <= 1440 AND start_minute < end_minute)',
  ];
}

class SponsorBackupContacts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
}

class SponsorAppointments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get localDate => text()();
  IntColumn get minute => integer()();
  @override
  List<String> get customConstraints => [
    'CHECK (minute >= 0 AND minute < 1440)',
  ];
}

@TableIndex.sql(
  'CREATE INDEX sponsor_topic_list ON sponsor_topics(discussed_at_utc, created_at_utc, id)',
)
@TableIndex.sql(
  'CREATE INDEX sponsor_topic_period ON sponsor_topics(discussed_period_id, discussed_at_utc)',
)
class SponsorTopics extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get takeaway => text().withDefault(const Constant(''))();
  TextColumn get takeawayDocument => text().nullable()();
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  Column<DateTime> get updatedAtUtc => dateTime().map(const UtcInstant())();
  Column<DateTime> get discussedAtUtc =>
      dateTime().map(const UtcInstant()).nullable()();
  IntColumn get discussedPeriodId =>
      integer().nullable().references(RecoveryPeriods, #id)();
  @override
  List<String> get customConstraints => [
    'CHECK ((discussed_at_utc IS NULL) = (discussed_period_id IS NULL))',
  ];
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
  TextColumn get title => text().nullable()();
  BoolColumn get published => boolean().withDefault(const Constant(true))();
  TextColumn get localDate => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant(0))();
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
  TextColumn get title => text().nullable()();
  IntColumn get practiceSelectedCardId => integer().nullable()();
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX practice_entry_day_card ON practice_entries(period_id, local_date, card_id)',
)
@DataClassName('PracticeEntryData')
class PracticeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get periodId => integer().references(RecoveryPeriods, #id)();
  TextColumn get localDate => text()();
  // Nullable only when an older saved snapshot did not retain its source ID.
  IntColumn get cardId => integer().nullable()();
  TextColumn get cardTitle => text().nullable()();
  TextColumn get cardText => text()();
  TextColumn get answer => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get noteDocument => text().nullable()();
  TextColumn get title => text().nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
}

@DataClassName('ReflectionPracticeAnswerData')
class ReflectionPracticeAnswers extends Table {
  IntColumn get reflectionId => integer().references(
    DailyReflections,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get cardId => integer()();
  TextColumn get title => text().nullable()();
  TextColumn get cardText => text()();
  TextColumn get observation => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get noteDocument => text().nullable()();

  @override
  Set<Column> get primaryKey => {reflectionId, cardId};
}

@TableIndex.sql('CREATE INDEX meeting_start_day ON meetings(start_local_date)')
class Meetings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get startLocalDate => text()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  TextColumn get weekdays => text().withDefault(const Constant(''))();
  BoolColumn get online => boolean().withDefault(const Constant(false))();
  TextColumn get location => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get link => text().withDefault(const Constant(''))();
  BoolColumn get closed => boolean().withDefault(const Constant(false))();
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX meeting_occurrence_day ON meeting_occurrences(meeting_id, local_date)',
)
@TableIndex.sql(
  'CREATE INDEX meeting_occurrence_date ON meeting_occurrences(local_date)',
)
class MeetingOccurrences extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get meetingId => integer().references(Meetings, #id)();
  TextColumn get localDate => text()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
}

class MeetingAttendances extends Table {
  IntColumn get occurrenceId => integer().references(
    MeetingOccurrences,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get periodId =>
      integer().nullable().references(RecoveryPeriods, #id)();
  @override
  Set<Column> get primaryKey => {occurrenceId};
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX meeting_memory_occurrence ON meeting_memories(occurrence_id)',
)
class MeetingMemories extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get occurrenceId => integer().references(
    MeetingOccurrences,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get periodId =>
      integer().nullable().references(RecoveryPeriods, #id)();
  BoolColumn get periodResolved =>
      boolean().withDefault(const Constant(false))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get bodyDocument => text().nullable()();
}

@TableIndex.sql(
  'CREATE INDEX IF NOT EXISTS voice_meeting_order ON voice_memos (meeting_memory_id, created_at_utc, memo_id)',
)
@TableIndex.sql(
  'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos (reflection_id, created_at_utc, memo_id)',
)
@TableIndex.sql(
  'CREATE INDEX IF NOT EXISTS voice_panic_order ON voice_memos(survival_note_id, created_at_utc, memo_id)',
)
class VoiceMemos extends Table {
  TextColumn get memoId => text()();
  IntColumn get reflectionId => integer().nullable().references(
    DailyReflections,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get meetingMemoryId => integer().nullable().references(
    MeetingMemories,
    #id,
    onDelete: KeyAction.cascade,
  )();
  @override
  List<String> get customConstraints => [
    'CHECK ((reflection_id IS NOT NULL) + (meeting_memory_id IS NOT NULL) + (survival_note_id IS NOT NULL) = 1)',
  ];
  Column<DateTime> get createdAtUtc => dateTime().map(const UtcInstant())();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get byteLength => integer().withDefault(const Constant(0))();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  TextColumn get displayTitle => text().nullable()();
  IntColumn get survivalNoteId => integer().nullable().references(
    SurvivalNotes,
    #id,
    onDelete: KeyAction.cascade,
  )();
  @override
  Set<Column> get primaryKey => {memoId};
}

class VoiceCleanup extends Table {
  TextColumn get memoId => text()();
  @override
  Set<Column> get primaryKey => {memoId};
}

class WaterInventory extends Table {
  TextColumn get type => text()();
  IntColumn get count => integer().withDefault(const Constant(0))();
  @override
  Set<Column> get primaryKey => {type};
  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('straight', 'curve', 'tee'))",
    'CHECK (count >= 0)',
  ];
}

class WaterTiles extends Table {
  IntColumn get column => integer()();
  IntColumn get row => integer()();
  TextColumn get type => text()();
  IntColumn get turns => integer()();
  TextColumn get variantId => text()();
  IntColumn get visualSeed => integer()();
  IntColumn get artVersion => integer().withDefault(const Constant(1))();
  @override
  Set<Column> get primaryKey => {column, row};
  @override
  List<String> get customConstraints => [
    'CHECK ("column" >= 0)',
    'CHECK ("row" >= 0)',
    "CHECK (type IN ('straight', 'curve', 'tee'))",
    'CHECK (turns BETWEEN 0 AND 3)',
    'CHECK (visual_seed BETWEEN 0 AND 4294967295)',
    'CHECK (art_version = 1)',
    "CHECK ((type = 'straight' AND variant_id IN ('straight_meadow', 'straight_gorge', 'straight_pines')) OR (type = 'curve' AND variant_id IN ('curve_meadow', 'curve_reeds', 'curve_fern')) OR (type = 'tee' AND variant_id IN ('tee_glade', 'tee_spring', 'tee_waypost')))",
  ];
}

class WaterGame extends Table {
  IntColumn get id => integer()();
  IntColumn get revision => integer().withDefault(const Constant(0))();
  BoolColumn get perspective => boolean().withDefault(const Constant(false))();
  IntColumn get boardSeed => integer().withDefault(const Constant(0))();
  IntColumn get placementSerial => integer().withDefault(const Constant(0))();
  BoolColumn get showStationCards =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get legacyRecoveryRequired =>
      boolean().withDefault(const Constant(false))();
  TextColumn get tileEngine => text().withDefault(const Constant('extended'))();
  @override
  Set<Column> get primaryKey => {id};
  @override
  List<String> get customConstraints => [
    'CHECK (id = 1)',
    'CHECK (board_seed BETWEEN 0 AND 4294967295)',
    'CHECK (placement_serial >= 0)',
    "CHECK (tile_engine IN ('basic', 'extended'))",
  ];
}

class WaterMilestones extends Table {
  TextColumn get key => text()();
  IntColumn get column => integer()();
  IntColumn get row => integer()();
  BoolColumn get reached => boolean().withDefault(const Constant(false))();
  IntColumn get size => integer()
      .withDefault(const Constant(1))
      .customConstraint(
        'NOT NULL DEFAULT 1 CHECK (size IN (1, 2, 3) AND "column" >= 0 AND "row" >= 0 AND "column" + size <= 16 AND "row" + size <= 16)',
      )();
  @override
  Set<Column> get primaryKey => {key};
  @override
  List<Set<Column>> get uniqueKeys => [
    {column, row},
  ];
}

class WaterRewards extends Table {
  TextColumn get key => text()();
  BoolColumn get shown => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    RecoveryPeriods,
    ArtworkOverrides,
    LockSettings,
    OnboardingProfiles,
    SponsorContacts,
    SponsorAvailability,
    SponsorBackupContacts,
    SponsorAppointments,
    SponsorTopics,
    OnboardingDrafts,
    StyleSettings,
    SurvivalSessions,
    SurvivalNotes,
    PracticeCards,
    DailyReflections,
    ReflectionPracticeAnswers,
    PracticeEntries,
    Meetings,
    MeetingOccurrences,
    MeetingAttendances,
    MeetingMemories,
    VoiceMemos,
    VoiceCleanup,
    WaterInventory,
    WaterTiles,
    WaterGame,
    WaterMilestones,
    WaterRewards,
  ],
)
class HajnalDatabase extends _$HajnalDatabase {
  HajnalDatabase(super.executor);

  @override
  int get schemaVersion => hajnalDatabaseSchemaVersion;

  Future<void> _copyLegacyWaterTiles(String table, int offset) async {
    final tiles = await customSelect(
      'SELECT "column", "row", type, turns FROM $table',
    ).get();
    for (final tile in tiles) {
      final column = tile.read<int>('column') + offset;
      final row = tile.read<int>('row') + offset;
      final type = TileType.values.byName(tile.read<String>('type'));
      final turns = tile.read<int>('turns');
      final choice = ForestChoice.legacy(column, row, type, turns);
      await customStatement(
        'INSERT INTO water_tiles ("column", "row", type, turns, variant_id, visual_seed, art_version) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          column,
          row,
          type.name,
          turns,
          choice.variantId,
          choice.seed,
          ForestChoice.artVersion,
        ],
      );
    }
  }

  Future<void> _voiceTrigger() => customStatement(voiceMemoCleanupTriggerSql);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'INSERT INTO water_game (id, revision, board_seed) VALUES (1, 0, ?)',
        [Random.secure().nextInt(0x100000000)],
      );
      await customStatement(
        'INSERT INTO lock_settings (id, mode) VALUES (1, 0)',
      );
      await _voiceTrigger();
    },
    onUpgrade: (m, from, to) => transaction(() async {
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
      }
      if (from < 11) {
        await m.createTable(meetings);
        await m.createTable(meetingOccurrences);
        await m.createTable(meetingAttendances);
        await m.createTable(meetingMemories);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS meeting_start_day ON meetings(start_local_date)',
        );
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS meeting_occurrence_day ON meeting_occurrences(meeting_id, local_date)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS meeting_occurrence_date ON meeting_occurrences(local_date)',
        );
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS meeting_memory_occurrence ON meeting_memories(occurrence_id)',
        );
        if (from >= 10) {
          await customStatement('DROP TRIGGER IF EXISTS voice_memo_cleanup');
          await customStatement('DROP INDEX IF EXISTS voice_reflection_order');
          await customStatement(
            'ALTER TABLE voice_memos RENAME TO old_voice_memos',
          );
        }
        await m.createTable(voiceMemos);
        if (from >= 10) {
          await customStatement(
            'INSERT INTO voice_memos(memo_id, reflection_id, created_at_utc, duration_ms, byte_length, state) SELECT memo_id, reflection_id, created_at_utc, duration_ms, byte_length, state FROM old_voice_memos',
          );
          await customStatement('DROP TABLE old_voice_memos');
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos (reflection_id, created_at_utc, memo_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_meeting_order ON voice_memos (meeting_memory_id, created_at_utc, memo_id)',
        );
        await _voiceTrigger();
      }
      if (from < 13) {
        await m.createTable(waterInventory);
        await m.createTable(waterTiles);
      }
      if (from < 12) {
        final tables = (await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get()).map((row) => row.read<String>('name')).toSet();
        if (!tables.contains('sponsor_contacts')) {
          await m.createTable(sponsorContacts);
        } else {
          final columns = (await customSelect(
            'PRAGMA table_info(sponsor_contacts)',
          ).get()).map((row) => row.read<String>('name')).toSet();
          if (!columns.contains('since_local_date')) {
            await m.addColumn(sponsorContacts, sponsorContacts.sinceLocalDate);
          }
          if (!columns.contains('anytime')) {
            await m.addColumn(sponsorContacts, sponsorContacts.anytime);
          }
        }
        if (!tables.contains('sponsor_availability')) {
          await m.createTable(sponsorAvailability);
        }
        if (!tables.contains('sponsor_backup_contacts')) {
          await m.createTable(sponsorBackupContacts);
        }
        if (!tables.contains('sponsor_appointments')) {
          await m.createTable(sponsorAppointments);
        }
        if (!tables.contains('sponsor_topics')) {
          await m.createTable(sponsorTopics);
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS sponsor_topic_list ON sponsor_topics(discussed_at_utc, created_at_utc, id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS sponsor_topic_period ON sponsor_topics(discussed_period_id, discussed_at_utc)',
        );
      }
      if (from < 14) {
        await transaction(() async {
          await customStatement(
            'ALTER TABLE water_tiles RENAME TO old_water_tiles_v13',
          );
          await m.createTable(waterTiles);
          await _copyLegacyWaterTiles('old_water_tiles_v13', 3);
          await customStatement('DROP TABLE old_water_tiles_v13');
          await m.createTable(waterGame);
          await m.createTable(waterMilestones);
          await m.createTable(waterRewards);
          await customStatement(
            "INSERT INTO water_game (id, revision, tile_engine) VALUES (1, 0, 'basic')",
          );
          // Commit the version with the coordinate shift so retry cannot shift twice.
        });
      }
      if (from >= 14 && from < 16) {
        await transaction(() async {
          if (from == 14) {
            await m.addColumn(waterGame, waterGame.perspective);
            await m.addColumn(waterMilestones, waterMilestones.size);
          }
          await customStatement(
            'ALTER TABLE water_tiles RENAME TO old_water_tiles_v15',
          );
          await m.createTable(waterTiles);
          await _copyLegacyWaterTiles('old_water_tiles_v15', 0);
          await customStatement('DROP TABLE old_water_tiles_v15');
          await customStatement(
            'ALTER TABLE water_game RENAME TO old_water_game_v15',
          );
          await m.createTable(waterGame);
          await customStatement(
            "INSERT INTO water_game (id, revision, perspective, tile_engine) SELECT id, revision, perspective, 'basic' FROM old_water_game_v15",
          );
          await customStatement('DROP TABLE old_water_game_v15');
        });
      }
      if (from < 17) {
        final columns = (await customSelect(
          'PRAGMA table_info(water_game)',
        ).get()).map((row) => row.read<String>('name')).toSet();
        if (!columns.contains('show_station_cards')) {
          await m.addColumn(waterGame, waterGame.showStationCards);
        }
        if (!columns.contains('legacy_recovery_required')) {
          await m.addColumn(waterGame, waterGame.legacyRecoveryRequired);
        }
        final roads = await select(waterTiles).get();
        final stations = await select(waterMilestones).get();
        if (roads.isNotEmpty || stations.isNotEmpty) {
          final valid =
              stations.every(
                (s) =>
                    stationDefinitions.containsKey(s.key) &&
                    s.key != 'lookout' &&
                    (s.size == 1 || s.size == 2),
              ) &&
              roads.every(
                (t) => TileType.values.any((type) => type.name == t.type),
              ) &&
              PathRules.legacyUpgradeable(
                [
                  for (final t in roads)
                    (
                      column: t.column,
                      row: t.row,
                      type: TileType.values.byName(t.type),
                      turns: t.turns,
                    ),
                ],
                stations: [
                  for (final s in stations)
                    StationFootprint(Cell(s.column, s.row), s.size, key: s.key),
                ],
              );
          if (valid) {
            await customStatement(
              'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, 4, 6, 1, 1)',
              [lookoutStation.key],
            );
          } else {
            await (update(waterGame)..where((t) => t.id.equals(1))).write(
              const WaterGameCompanion(legacyRecoveryRequired: Value(true)),
            );
          }
        }
      }
      if (from < 18) {
        await customStatement(
          'ALTER TABLE water_milestones RENAME TO old_water_milestones_v17',
        );
        // Preserve the original v18 validation before upgrading older saves.
        await customStatement('''CREATE TABLE water_milestones (
          "key" TEXT NOT NULL PRIMARY KEY,
          "column" INTEGER NOT NULL,
          "row" INTEGER NOT NULL,
          "reached" INTEGER NOT NULL DEFAULT 0 CHECK ("reached" IN (0, 1)),
          "size" INTEGER NOT NULL DEFAULT 1 CHECK (
            size IN (1, 2, 3) AND "column" >= 0 AND "row" >= 0 AND
            "column" + size <= 14 AND "row" + size <= 14
          ),
          UNIQUE ("column", "row")
        )''');
        await customStatement(
          'INSERT INTO water_milestones (rowid, key, "column", "row", reached, size) SELECT rowid, key, "column", "row", reached, size FROM old_water_milestones_v17',
        );
        await customStatement('DROP TABLE old_water_milestones_v17');
      }
      if (from < 19) {
        await customStatement(
          'ALTER TABLE water_milestones RENAME TO old_water_milestones_v18',
        );
        await m.createTable(waterMilestones);
        await customStatement(
          'INSERT INTO water_milestones (rowid, key, "column", "row", reached, size) SELECT rowid, key, "column", "row", reached, size FROM old_water_milestones_v18',
        );
        await customStatement('DROP TABLE old_water_milestones_v18');
      }
      // Earlier versions create the current voice table during their upgrade.
      if (from >= 11 && from < 20) {
        await m.addColumn(voiceMemos, voiceMemos.displayTitle);
      }
      // Earlier versions create the current reflection table during their upgrade.
      if (from >= 8 && from < 21) {
        await m.addColumn(dailyReflections, dailyReflections.title);
      }
      if (from < 22) {
        await m.createTable(reflectionPracticeAnswers);
      }
      if (from < 23) {
        // Earlier versions create the current note/voice tables during upgrade.
        if (from >= 5) {
          await m.addColumn(survivalNotes, survivalNotes.title);
          await m.addColumn(survivalNotes, survivalNotes.published);
        }
        if (from >= 11) {
          await customStatement('DROP TRIGGER IF EXISTS voice_memo_cleanup');
          await customStatement('DROP INDEX IF EXISTS voice_reflection_order');
          await customStatement('DROP INDEX IF EXISTS voice_meeting_order');
          await customStatement(
            'ALTER TABLE voice_memos RENAME TO old_voice_memos_v22',
          );
          await m.createTable(voiceMemos);
          await customStatement(
            'INSERT INTO voice_memos(rowid, memo_id, reflection_id, meeting_memory_id, created_at_utc, duration_ms, byte_length, state, display_title) '
            'SELECT rowid, memo_id, reflection_id, meeting_memory_id, created_at_utc, duration_ms, byte_length, state, display_title FROM old_voice_memos_v22',
          );
          await customStatement('DROP TABLE old_voice_memos_v22');
        }
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_reflection_order ON voice_memos (reflection_id, created_at_utc, memo_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_meeting_order ON voice_memos (meeting_memory_id, created_at_utc, memo_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS voice_panic_order ON voice_memos(survival_note_id, created_at_utc, memo_id)',
        );
        await _voiceTrigger();
      }
      if (from < 24) {
        if (from >= 8) {
          await m.addColumn(
            dailyReflections,
            dailyReflections.practiceSelectedCardId,
          );
        }
        await m.createTable(practiceEntries);
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS practice_entry_day_card ON practice_entries(period_id, local_date, card_id)',
        );
        // Legacy answer titles describe the card, never the user's entry title.
        await customStatement('''
          INSERT INTO practice_entries(period_id,local_date,card_id,card_title,card_text,answer,note,note_document,completed)
          SELECT r.period_id,r.local_date,a.card_id,a.title,a.card_text,a.observation,a.note,a.note_document,
                 CASE WHEN r.completed=1 AND (a.observation IS NOT NULL OR trim(a.note)<>'') THEN 1 ELSE 0 END
          FROM reflection_practice_answers a JOIN daily_reflections r ON r.id=a.reflection_id
        ''');
        // Pre-v22 snapshots lack a card ID. Retain the snapshot honestly, without guessing.
        final legacy = await customSelect('''
          SELECT r.* FROM daily_reflections r WHERE r.practice_snapshot IS NOT NULL
          AND (r.observation IS NOT NULL OR trim(r.note)<>'')
        ''').get();
        for (final row in legacy) {
          final snapshot =
              jsonDecode(row.read<String>('practice_snapshot')) as Map;
          await customStatement(
            '''
            INSERT INTO practice_entries(period_id,local_date,card_title,card_text,answer,note,note_document,completed)
            VALUES(?,?,?,?,?,?,?,?)
          ''',
            [
              row.read<int>('period_id'),
              row.read<String>('local_date'),
              snapshot['title'],
              snapshot['text'],
              row.readNullable<String>('observation'),
              row.read<String>('note'),
              row.readNullable<String>('note_document'),
              row.read<bool>('completed') ? 1 : 0,
            ],
          );
          // Move the legacy practice fields, rather than retaining a private
          // shadow in the daily entry. Mood, writing, title and voice stay there.
          await customStatement(
            "UPDATE daily_reflections SET practice_snapshot=NULL,observation=NULL,note='',note_document=NULL WHERE id=?",
            [row.read<int>('id')],
          );
        }
        // Practice-only history is now an independent event. Voice-only remains a reflection.
        await customStatement('''
          UPDATE daily_reflections SET completed=0
          WHERE completed=1 AND mood IS NULL AND trim(body)=''
          AND NOT EXISTS(SELECT 1 FROM voice_memos m WHERE m.reflection_id=daily_reflections.id AND m.state='ready')
          AND EXISTS(SELECT 1 FROM practice_entries p WHERE p.period_id=daily_reflections.period_id AND p.local_date=daily_reflections.local_date AND p.completed=1)
        ''');
        await customStatement('''
          UPDATE daily_reflections SET practice_selected_card_id=(
            SELECT card_id FROM practice_entries p WHERE p.period_id=daily_reflections.period_id AND p.local_date=daily_reflections.local_date ORDER BY p.id DESC LIMIT 1)
        ''');
      }
      if (from < 25) {
        await m.addColumn(recoveryPeriods, recoveryPeriods.name);
        if (from >= 5) {
          await m.addColumn(survivalNotes, survivalNotes.localDate);
          await m.addColumn(survivalNotes, survivalNotes.revision);
        }
        // Historical timezone is unknown. Freeze its UTC calendar date once;
        // current writes supply their opening local day and never rederive it.
        await customStatement(
          "UPDATE survival_notes SET local_date=date(created_at_utc,'unixepoch') WHERE local_date IS NULL",
        );
      }
      // Version and transformed rows commit together, including old coordinate shifts.
      await customStatement('PRAGMA user_version = 25');
    }),
    beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
  );
}
