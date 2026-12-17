import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('practice entry is independent and historical editing uses neutral store', () {
    final schema = File(
      'lib/core/database/hajnal_database.dart',
    ).readAsStringSync();
    expect(schema, contains('class PracticeEntries extends Table'));
    final entity = schema
        .split('class PracticeEntries extends Table')
        .last
        .split('\n}')
        .first;
    expect(entity, isNot(contains('DailyReflections')));
    expect(entity, isNot(contains('PracticeCards')));
    final controller = File(
      'lib/features/reflection/application/practice_entry_controller.dart',
    ).readAsStringSync();
    expect(controller, contains('DraftSaver<PracticeEntry>'));
    expect(controller, isNot(contains('BuildContext')));
    expect(controller, isNot(contains('/data/')));
    expect(controller, isNot(contains('HajnalDatabase')));
    final canonical =
        'lib/features/reflection/data/practice_entry_repository.dart';
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') ||
          file.path.endsWith('.g.dart') ||
          // Only the canonical schema owner may perform forward migrations.
          file.path == 'lib/core/database/hajnal_database.dart') {
        continue;
      }
      final source = file.readAsStringSync();
      final writes = RegExp(
        r'(into|update|delete)\s*\(\s*_db\.(practiceEntries|reflectionPracticeAnswers)',
      ).allMatches(source);
      final rawWrites = RegExp(
        r'\b(INSERT\s+INTO|UPDATE|DELETE\s+FROM)\s+(practice_entries|reflection_practice_answers)\b',
        caseSensitive: false,
      ).allMatches(source);
      // This owner redacts only its VACUUM INTO copy, never live entry rows.
      // Remove with the backup snapshot worker; inserts/updates stay forbidden.
      if (file.path == 'lib/features/backup/data/backup_snapshot_worker.dart') {
        expect(writes, isEmpty);
        expect(rawWrites.map((m) => m.group(1)!.toUpperCase()).toSet(), {
          'DELETE FROM',
        });
        expect(
          source,
          contains('sqlite3.open(sourcePath, mode: OpenMode.readOnly)'),
        );
        expect(
          source,
          contains('sqlite3.open(p.join(outputDirectory, backupDatabaseName))'),
        );
        continue;
      }
      expect(
        (writes.isEmpty && rawWrites.isEmpty) || file.path == canonical,
        isTrue,
        reason: 'Practice entry writes have one canonical owner: ${file.path}',
      );
    }
    final repository = File(
      'lib/features/reflection/data/reflection_repository.dart',
    ).readAsStringSync();
    expect(
      File(canonical).readAsStringSync(),
      isNot(contains('customStatement(')),
    );
    expect(repository, contains('PracticeEntryStore'));
    expect(repository, isNot(contains('hasPractice:')));
  });
  test(
    'practice card intents keep one transactional writer and shared menu',
    () {
      final manager = File(
        'lib/features/practice/presentation/practice_manager.dart',
      ).readAsStringSync();
      expect(manager, contains('HajnalContextMenu<'));
      expect(manager, isNot(contains('PopupMenuButton<')));
      expect(manager, isNot(contains('.where((c) => c.id != active?.id)')));
      final editor = File(
        'lib/features/practice/presentation/practice_editor.dart',
      ).readAsStringSync();
      expect(editor, isNot(contains('Cím (opcionális)')));
      expect(editor, isNot(contains('Cím hozzáadása')));
      expect(editor, isNot(contains('controller.remove(')));
      for (final file in Directory(
        'lib/features/practice/application',
      ).listSync().whereType<File>()) {
        final source = file.readAsStringSync();
        for (final forbidden in [
          'BuildContext',
          '/data/',
          'core/database/',
          'package:drift/',
        ]) {
          expect(source, isNot(contains(forbidden)), reason: file.path);
        }
      }
      final repository = File(
        'lib/features/practice/data/practice_repository.dart',
      ).readAsStringSync();
      expect(repository, contains('Future<void> pause(int id)'));
      expect(
        repository,
        contains('Future<void> renameTitle(int id, String title)'),
      );
      expect(repository, contains('OrderingTerm.desc(t.createdAtUtc)'));
      expect(repository, isNot(contains('OrderingTerm.desc(t.updatedAtUtc)')));
    },
  );
}
