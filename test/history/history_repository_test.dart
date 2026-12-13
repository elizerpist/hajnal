import 'dart:io';
import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/database/history_scroll_fixture.dart';
import 'package:hajnal/core/reset/data/reset_data.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('reflection title is loaded with completed history records', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final period = await RecoveryRepository(
      db,
    ).initialize(DateTime(2025), DateTime(2025, 1, 3));
    await db.customStatement(
      "INSERT INTO daily_reflections (period_id, local_date, body, title, completed) "
      "VALUES (${period.id}, '2025-01-03', 'A jegyzet tartalma', '  Egyéni cím  ', 1), "
      "(${period.id}, '2025-01-04', 'Korábbi feljegyzés', NULL, 1)",
    );
    final reflections = (await HistoryRepository(
      db,
    ).watch().first).single.reflections;
    expect(reflections.first.title, '  Egyéni cím  ');
    expect(reflections.last.title, isNull);
    expect(reflections.first.text, 'A jegyzet tartalma');
  });

  test(
    'seeded chapter has two hundred events without affecting real periods or reset',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-history-scroll',
      );
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(() => directory.delete(recursive: true));
      addTearDown(db.close);
      final initial = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026), DateTime(2026, 2));
      await HistoryScrollFixture.install(db, directory);
      await HistoryScrollFixture.install(db, directory);
      final chapters = await HistoryRepository(
        db,
        includeScrollFixture: true,
      ).watch().first;
      expect(chapters.length, 2);
      final fixture = chapters.first;
      expect(fixture.isScrollFixture, isTrue);
      expect(fixture.active, isFalse);
      expect(fixture.start, DateTime(2025));
      expect(fixture.closedAt, DateTime(2026).toUtc());
      expect(fixture.notes, hasLength(100));
      expect(fixture.reflections, hasLength(100));
      expect(
        fixture.reflections.map((entry) => entry.date).toSet(),
        hasLength(100),
      );
      expect(
        fixture.notes.map((entry) => entry.createdAt.toLocal().year).toSet(),
        {2025},
      );
      expect(
        fixture.notes
            .map(
              (entry) =>
                  entry.createdAt.toLocal().day +
                  32 * entry.createdAt.toLocal().month,
            )
            .toSet(),
        hasLength(100),
      );
      expect(chapters.last.id, initial.id);
      expect((await HistoryRepository(db).watch().first).single.id, initial.id);
      final afterReset = HajnalDatabase(NativeDatabase.memory());
      addTearDown(afterReset.close);
      await HistoryScrollFixture.install(afterReset, directory);
      expect(
        await HistoryRepository(
          afterReset,
          includeScrollFixture: true,
        ).watch().first,
        isEmpty,
      );
    },
  );

  test('fixture survives a reopen but not a real full reset', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hajnal-seed-reset',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/hajnal.sqlite');
    var db = HajnalDatabase(NativeDatabase(file));
    final recovery = RecoveryRepository(db);
    final active = await recovery.initialize(DateTime(2026), DateTime(2026, 2));
    await PanicRepository(db).saveNote('Valódi jegyzet', DateTime.utc(2026, 2));
    await HistoryScrollFixture.install(db, directory);
    await db.close();
    db = HajnalDatabase(NativeDatabase(file));
    await HistoryScrollFixture.install(db, directory);
    final chapters = await HistoryRepository(
      db,
      includeScrollFixture: true,
    ).watch().first;
    expect(chapters, hasLength(2));
    expect(chapters.last.id, active.id);
    expect(chapters.last.notes.single.text, 'Valódi jegyzet');
    expect(chapters.first.notes, hasLength(100));
    expect(chapters.first.reflections, hasLength(100));
    await db.close();
    await ResetData(directory, clearPins: () async {}).erase();
    db = HajnalDatabase(NativeDatabase(file));
    await HistoryScrollFixture.install(db, directory);
    expect(
      await HistoryRepository(db, includeScrollFixture: true).watch().first,
      isEmpty,
    );
    await db.close();
  });

  test(
    'v5 migration retains unlinked notes and links new notes to the active period',
    () async {
      final dir = await Directory.systemTemp.createTemp('hajnal-history-v5');
      final file = File('${dir.path}/data.sqlite');
      final old = sqlite.sqlite3.open(file.path);
      old.execute(
        'CREATE TABLE recovery_periods (id INTEGER PRIMARY KEY AUTOINCREMENT, start_local_date TEXT NOT NULL, created_at_utc INTEGER NOT NULL, closed_at_utc INTEGER)',
      );
      old.execute(
        'CREATE TABLE survival_notes (id INTEGER PRIMARY KEY AUTOINCREMENT, body TEXT NOT NULL, created_at_utc INTEGER NOT NULL)',
      );
      old.execute(
        'CREATE TABLE onboarding_profiles (id INTEGER PRIMARY KEY, motivation TEXT NOT NULL, modules INTEGER NOT NULL, completed INTEGER NOT NULL)',
      );
      old.execute(
        "INSERT INTO onboarding_profiles VALUES (1, 'Megőrzött szöveg', 3, 1)",
      );
      old.execute(
        "INSERT INTO recovery_periods VALUES (1, '2024-01-01', 1704067200, NULL)",
      );
      old.execute("INSERT INTO survival_notes VALUES (1, 'régi', 1704067200)");
      old.execute('PRAGMA user_version = 5');
      old.dispose();
      final db = HajnalDatabase(NativeDatabase(file));
      final notes = await db.select(db.survivalNotes).get();
      expect(notes.single.body, 'régi');
      expect(notes.single.periodId, isNull);
      expect(await PanicRepository(db).motivation(), 'Megőrzött szöveg');
      await PanicRepository(db).saveNote('új', DateTime.utc(2024, 2));
      final updated = await db.select(db.survivalNotes).get();
      expect(updated.last.periodId, 1);
      expect(updated.first.body, 'régi');
      await db.close();
      await dir.delete(recursive: true);
    },
  );

  test('one live snapshot observes notes and the atomic restart', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final recovery = RecoveryRepository(db);
    final initial = await recovery.initialize(
      DateTime(2024, 1, 1),
      DateTime(2024, 1, 3),
    );
    final stream = HistoryRepository(db).watch();
    final iterator = StreamIterator(stream);
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.id, initial.id);
    await PanicRepository(
      db,
    ).saveNote('teljes jegyzet', DateTime.utc(2024, 1, 3));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.notes.single.text, 'teljes jegyzet');
    final reflection = ReflectionRepository(db, PracticeRepository(db));
    final draft = await reflection.open(initial.id, DateTime(2024, 1, 3));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.reflections, isEmpty);
    await reflection.finish(draft.copyWith(text: 'Elmentett reflexió'));
    expect(await iterator.moveNext(), isTrue);
    expect(
      iterator.current.single.reflections.single.text,
      'Elmentett reflexió',
    );
    final next = await recovery.restart(initial.id, DateTime(2024, 1, 4));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.length, 2);
    expect(iterator.current.first.closedAt, isNotNull);
    expect(iterator.current.last.id, next.id);
    expect(iterator.current.first.notes.single.text, 'teljes jegyzet');
    await expectLater(
      recovery.restart(initial.id, DateTime(2024, 1, 4)),
      throwsStateError,
    );
    await iterator.cancel();
    await db.close();
  });

  test('no period means note save fails without inserting an orphan', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await expectLater(
      PanicRepository(db).saveNote('x', DateTime.now()),
      throwsStateError,
    );
    expect(await db.select(db.survivalNotes).get(), isEmpty);
    await db.close();
  });
}
