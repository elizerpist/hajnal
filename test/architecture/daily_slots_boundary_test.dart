import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'daily slots share one read policy without merging historical owners',
    () {
      final schema = File(
        'lib/core/database/hajnal_database.dart',
      ).readAsStringSync();
      expect(schema, contains('schemaVersion => hajnalDatabaseSchemaVersion'));
      expect(schema, contains('TextColumn get name => text().nullable()'));
      final notes = schema
          .split('class SurvivalNotes extends Table')
          .last
          .split('\n}')
          .first;
      expect(notes, contains('TextColumn get localDate => text().nullable()'));
      expect(notes, contains('IntColumn get revision'));
      expect(schema, isNot(contains('CREATE UNIQUE INDEX daily_entry_day')));
      final policy = File(
        'lib/core/database/daily_entry_slots.dart',
      ).readAsStringSync();
      expect(policy, contains('dailyEntryOwnerId'));
      expect(policy, contains('ORDER BY'));
      for (final forbidden in [
        'customUpdate(',
        'customStatement(',
        '.into(',
        '.delete(',
      ]) {
        expect(policy, isNot(contains(forbidden)), reason: forbidden);
      }
      for (final file in [
        'lib/features/reflection/data/reflection_repository.dart',
        'lib/features/reflection/data/practice_entry_repository.dart',
        'lib/features/panic/data/panic_repository.dart',
      ]) {
        expect(
          File(file).readAsStringSync(),
          contains('daily_entry_slots.dart'),
          reason: file,
        );
      }
      final history = File(
        'lib/features/history/data/history_repository.dart',
      ).readAsStringSync();
      expect(history, contains('HistoryPeriodRenaming'));
      expect(history, contains('RecoveryRepository.renamePeriod'));
    },
  );
}
