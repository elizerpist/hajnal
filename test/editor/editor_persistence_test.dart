import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'dart:async';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart' as session;

void main() {
  const payload =
      '{"version":1,"format":"quill-delta","ops":[{"insert":"szöveg\\n"}]}';
  test(
    'reflection and panic save text and documents in their records',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      final reflection = ReflectionRepository(db, PracticeRepository(db));
      final entry = await reflection.open(period.id, DateTime(2026, 1, 2));
      await reflection.saveDraft(
        entry.copyWith(
          text: 'szöveg',
          textDocument: payload,
          note: 'szöveg',
          noteDocument: payload,
        ),
      );
      final reread = await reflection.openById(entry.id);
      expect(reread.textDocument, payload);
      expect(reread.noteDocument, payload);
      final panic = PanicRepository(db);
      final state = session.SurvivalSession(
        startedAt: DateTime.utc(2026),
        note: 'szöveg',
        noteDocument: payload,
      );
      await panic.saveSession(state);
      expect((await panic.loadSession())!.noteDocument, payload);
      await panic.saveNote('szöveg', DateTime.utc(2026), document: payload);
      expect(
        (await db.select(db.survivalNotes).getSingle()).bodyDocument,
        payload,
      );
      await db.close();
    },
  );

  test('unreadable document survives an unrelated draft update', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final period = await RecoveryRepository(
      db,
    ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
    final repository = ReflectionRepository(db, PracticeRepository(db));
    final entry = await repository.open(period.id, DateTime(2026, 1, 2));
    await db.customStatement(
      'UPDATE daily_reflections SET body = ?, body_document = ? WHERE id = ?',
      ['régi', '{broken', entry.id],
    );
    final opened = await repository.openById(entry.id);
    expect(opened.textDocument, '{broken');
    await repository.saveDraft(opened.copyWith(mood: 2));
    final reread = await repository.openById(entry.id);
    expect(reread.text, 'régi');
    expect(reread.textDocument, '{broken');
    await db.close();
  });

  test('a stale draft cannot overwrite a completed reflection', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final period = await RecoveryRepository(
      db,
    ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
    final repository = ReflectionRepository(db, PracticeRepository(db));
    final stale = await repository.open(period.id, DateTime(2026, 1, 2));
    await repository.finish(stale.copyWith(text: 'végleges'));
    await expectLater(
      repository.saveDraft(stale.copyWith(text: 'régi')),
      throwsStateError,
    );
    final result = await repository.openById(stale.id);
    expect(result.completed, isTrue);
    expect(result.text, 'végleges');
    await db.close();
  });

  test(
    'saving the same panic session again updates its existing timeline note',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      final panic = PanicRepository(db);
      var state = session.SurvivalSession(
        startedAt: DateTime.utc(2026),
        note: 'első',
      );
      final history = StreamIterator(HistoryRepository(db).watch());
      await history.moveNext();
      expect(history.current.single.notes, isEmpty);
      final added = history.moveNext();
      final id = await panic.saveNote(
        'első',
        DateTime.utc(2026),
        session: state,
      );
      expect(await added, isTrue);
      expect(history.current.single.notes.single.id, id);
      state = (await panic.loadSession())!;
      expect(state.savedNoteId, id);
      final changed = history.moveNext();
      await panic.saveNote(
        'második',
        DateTime.utc(2026),
        existingId: id,
        session: state.copyWith(note: 'második'),
      );
      expect(await changed, isTrue);
      expect(history.current.single.notes.single.text, 'második');
      final notes = await db.select(db.survivalNotes).get();
      expect(notes, hasLength(1));
      expect(notes.single.id, id);
      expect(notes.single.body, 'második');
      await history.cancel();
      await db.close();
    },
  );

  test(
    'formatted reflection and panic session survive database reopen',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-editor-reopen-',
      );
      final file = File('${directory.path}/data.db');
      var db = HajnalDatabase(NativeDatabase(file));
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      var reflection = ReflectionRepository(db, PracticeRepository(db));
      final entry = await reflection.open(period.id, DateTime(2026, 1, 2));
      await reflection.saveDraft(
        entry.copyWith(text: 'szöveg', textDocument: payload),
      );
      var panic = PanicRepository(db);
      await panic.saveSession(
        session.SurvivalSession(
          startedAt: DateTime.utc(2026),
          note: 'szöveg',
          noteDocument: payload,
        ),
      );
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      reflection = ReflectionRepository(db, PracticeRepository(db));
      panic = PanicRepository(db);
      final reopened = await reflection.openById(entry.id);
      expect(reopened.text, 'szöveg');
      expect(reopened.textDocument, payload);
      expect((await panic.loadSession())!.noteDocument, payload);
      await db.close();
      await directory.delete(recursive: true);
    },
  );

  test('panic note and session id commit atomically on failure', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await RecoveryRepository(
      db,
    ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
    await db.customStatement(
      "CREATE TRIGGER reject_session BEFORE INSERT ON survival_sessions BEGIN SELECT RAISE(ABORT, 'blocked'); END",
    );
    final state = session.SurvivalSession(
      startedAt: DateTime.utc(2026),
      note: 'szöveg',
    );
    await expectLater(
      PanicRepository(
        db,
      ).saveNote('szöveg', DateTime.utc(2026), session: state),
      throwsA(anything),
    );
    expect(await db.select(db.survivalNotes).get(), isEmpty);
    await db.close();
  });
}
