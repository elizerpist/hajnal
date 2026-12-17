import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide SurvivalSession;
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/application/panic_note_editing_store.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import '../voice/voice_coordinator_test.dart' show FakePlatform;

class _FailingPublish extends PanicRepository {
  _FailingPublish(super.db) : super(variant: SurvivalVariant.v2);
  bool fail = true;
  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) {
    if (fail) {
      throw StateError('synthetic disk failure');
    }
    return super.saveNote(
      body,
      now,
      document: document,
      existingId: existingId,
      session: session,
    );
  }
}

Future<void> _period(HajnalDatabase db) => db.customStatement(
  "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (9,'2026-01-02',1)",
);

void main() {
  test(
    'two variants share daily writing but reopen fresh separate routes',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      var now = DateTime.utc(2026);
      final legacyStore = PanicRepository(db);
      final v2Store = PanicRepository(db, variant: SurvivalVariant.v2);
      var legacy = SurvivalController(legacyStore, () => now);
      var v2 = SurvivalController(
        v2Store,
        () => now,
        variant: SurvivalVariant.v2,
      );
      await legacy.open();
      legacy.next();
      legacy.setNote('legacy draft');
      expect(await legacy.saveNote(), isTrue);
      now = now.add(const Duration(minutes: 2));
      await v2.open();
      await v2.navigateTo(SurvivalV2Station.writing.storageId);
      v2.setTitle('My panic');
      v2.setNote('new draft');
      expect(await v2.saveNote(), isTrue);
      expect(v2.session!.savedNoteId, legacy.session!.savedNoteId);
      await legacy.close();
      await v2.close();
      legacy.dispose();
      v2.dispose();
      now = now.add(const Duration(minutes: 14));
      legacy = SurvivalController(legacyStore, () => now);
      v2 = SurvivalController(v2Store, () => now, variant: SurvivalVariant.v2);
      await legacy.open();
      await v2.open();
      expect(legacy.stepCount, 7);
      expect(v2.stepCount, 6);
      expect(legacy.session!.note, 'new draft');
      expect(v2.session!.note, 'new draft');
      expect(v2.session!.title, 'My panic');
      expect(legacy.session!.step, 0);
      expect(v2.session!.step, 0);
      expect(legacy.remaining, const Duration(minutes: 15));
      expect(v2.remaining, const Duration(minutes: 15));
      final oldStarted = legacy.session!.startedAt;
      await v2.restart();
      await v2.flush();
      expect(legacy.session!.startedAt, oldStarted);
      expect((await legacyStore.loadSession())!.note, 'new draft');
      expect(await db.select(db.survivalNotes).get(), hasLength(1));
      await legacy.close();
      await v2.close();
      legacy.dispose();
      v2.dispose();
    },
  );

  test('V2 clock emits alone and expires without advancing editor', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var now = DateTime.utc(2026);
    final flow = SurvivalController(
      PanicRepository(db, variant: SurvivalVariant.v2),
      () => now,
      variant: SurvivalVariant.v2,
    );
    await flow.open();
    await flow.navigateTo(SurvivalV2Station.writing.storageId);
    flow.setNote('keep');
    await flow.flush();
    var pageNotifications = 0;
    flow.addListener(() => pageNotifications++);
    final tick = Completer<void>();
    flow.remainingListenable.addListener(() {
      if (!tick.isCompleted) tick.complete();
    });
    now = now.add(const Duration(minutes: 20));
    await tick.future.timeout(const Duration(seconds: 5));
    expect(flow.remainingListenable.value, Duration.zero);
    expect(pageNotifications, 0);
    expect(flow.session!.step, 2);
    expect(flow.session!.note, 'keep');
    await flow.close();
    flow.dispose();
  });

  test(
    'publish failure stays put; retry updates one note and one history event',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final store = _FailingPublish(db);
      final flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.navigateTo(SurvivalV2Station.writing.storageId);
      flow.setTitle('Panic title');
      flow.setNote('keep on error');
      expect(await flow.saveAndNext(), isFalse);
      expect(flow.session!.step, 2);
      expect(flow.error, isNotNull);
      expect(flow.session!.note, 'keep on error');
      store.fail = false;
      expect(await flow.saveAndNext(), isTrue);
      expect(flow.session!.step, 3);
      await flow.moveV2(-1);
      flow.setNote('updated');
      expect(await flow.saveAndNext(), isTrue);
      final notes = await db.select(db.survivalNotes).get();
      expect(notes, hasLength(1));
      expect(notes.single.body, 'updated');
      final history = await HistoryRepository(db).watch().first;
      expect(history.single.notes, hasLength(1));
      expect(history.single.notes.single.title, 'Panic title');
      expect(await flow.answerV2(Reassessment.stillHard), isTrue);
      expect(flow.station, SurvivalV2Station.connect);
      expect(flow.complete, isFalse);
      expect(await flow.moveV2(-1), isTrue);
      expect(flow.station, SurvivalV2Station.feeling);
      expect(await flow.answerV2(Reassessment.stronger), isFalse);
      expect(await flow.answerV2(Reassessment.relieved), isTrue);
      expect(flow.complete, isTrue);
      await flow.close();
      flow.dispose();
    },
  );

  test(
    'panic audio draft stays private on skip; explicit save publishes same owner',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final voices = VoiceRepository(
        db,
        (_) async => true,
        afterPanicDelete: PanicRepository(db).afterVoiceDeletion,
      );
      final platform = FakePlatform();
      final audio = VoiceCoordinator(voices, platform, newId: () => 'a' * 32);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      var flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        voice: audio,
      );
      await flow.open();
      await flow.navigateTo(SurvivalV2Station.writing.storageId);
      await flow.startVoice();
      await flow.stopVoice();
      final owner = flow.voiceOwner!;
      expect(owner.kind, VoiceOwnerKind.panic);
      expect(await voices.watchOwner(owner).first, hasLength(1));
      expect(await db.select(db.dailyReflections).get(), isEmpty);
      await flow.skipWrite();
      expect((await HistoryRepository(db).watch().first).single.notes, isEmpty);
      await flow.close();
      flow.dispose();
      flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        voice: audio,
      );
      await flow.open();
      await flow.moveV2(-1);
      expect(flow.voiceOwner, owner);
      expect(await flow.saveAndNext(), isTrue);
      expect(flow.session!.savedNoteId, owner.id);
      expect(
        (await HistoryRepository(db).watch().first).single.notes.single.id,
        owner.id,
      );
      final deletion = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      );
      await deletion.deleteEvent(
        HistoryEvent(
          HistoryEventType.note,
          DateTime.utc(2026),
          '',
          noteId: owner.id,
        ),
      );
      expect(await voices.watchOwner(owner).first, isEmpty);
      expect(await voices.cleanupTasks(), ['a' * 32]);
      final retained = (await store.loadSession())!;
      expect(retained.savedNoteId, isNull);
      expect(retained.draftNoteId, isNull);
      expect(retained.note, isEmpty);
      await flow.close();
      flow.dispose();
      await audio.close();
    },
  );

  test(
    'history note editing preserves active session and original period',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      final id = await store.saveNote(
        'published',
        DateTime.utc(2026),
        session: SurvivalSession(
          startedAt: DateTime.utc(2026),
          title: 'Old title',
        ),
      );
      final unfinished = SurvivalSession(
        startedAt: DateTime.utc(2026, 1, 2),
        step: 1,
        note: 'unfinished',
      );
      await store.saveSession(unfinished);
      await db.customStatement(
        'UPDATE recovery_periods SET closed_at_utc=2 WHERE id=9',
      );
      await db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc,closed_at_utc) VALUES (10,'2026-01-03',3,NULL)",
      );
      final saved = (await store.loadPublishedNote(id))!;
      final editing = SurvivalController(
        PanicNoteEditingStore(store, saved),
        () => DateTime.utc(2026, 1, 4),
        variant: SurvivalVariant.v2,
      );
      await editing.open();
      editing.setTitle('New title');
      editing.setNote('edited');
      expect(await editing.saveNote(), isTrue);
      expect((await store.loadSession())!.toJson(), unfinished.toJson());
      final note = (await db.select(db.survivalNotes).get()).single;
      expect(note.id, id);
      expect(note.periodId, 9);
      expect(note.title, 'New title');
      expect(note.body, 'edited');
      await editing.close();
      editing.dispose();
    },
  );

  test(
    'history editor autosave survives back without replacing active V2 session',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      final id = await store.saveNote('published', DateTime.utc(2026));
      final unfinished = SurvivalSession(
        startedAt: DateTime.utc(2026),
        note: 'separate draft',
      );
      await store.saveSession(unfinished);
      var saved = (await store.loadPublishedNote(id))!;
      var flow = SurvivalController(
        PanicNoteEditingStore(store, saved),
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        editingPublished: true,
      );
      await flow.open();
      flow.setNote('autosaved update');
      flow.setTitle('Title');
      await flow.close();
      flow.dispose();
      saved = (await store.loadPublishedNote(id))!;
      expect(saved.note, 'autosaved update');
      expect(saved.title, 'Title');
      expect((await store.loadSession())!.toJson(), unfinished.toJson());
      flow = SurvivalController(
        PanicNoteEditingStore(store, saved),
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        editingPublished: true,
      );
      await flow.open();
      flow.setNote('');
      await flow.flush();
      expect((await HistoryRepository(db).watch().first).single.notes, isEmpty);
      flow.setNote('same original owner');
      await flow.flush();
      expect(
        (await HistoryRepository(db).watch().first).single.notes.single.id,
        id,
      );
      expect(await db.select(db.survivalNotes).get(), hasLength(1));
      await flow.close();
      flow.dispose();
    },
  );

  test(
    'history audio-only replacement autosaves on stop while fresh drafts stay private',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      final voices = VoiceRepository(
        db,
        (_) async => true,
        afterPanicDelete: PanicRepository(db).afterVoiceDeletion,
      );
      var attempt = 0;
      final audio = VoiceCoordinator(
        voices,
        FakePlatform(),
        newId: () => ++attempt == 1 ? 'a' * 32 : 'b' * 32,
      );
      var flow = SurvivalController(
        store,
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        voice: audio,
      );
      await flow.open();
      await flow.startVoice();
      await flow.stopVoice();
      expect(await flow.saveNote(), isTrue);
      final id = flow.session!.savedNoteId!;
      await flow.close();
      flow.dispose();
      final saved = (await store.loadPublishedNote(id))!;
      flow = SurvivalController(
        PanicNoteEditingStore(store, saved),
        () => DateTime.utc(2026),
        variant: SurvivalVariant.v2,
        voice: audio,
        editingPublished: true,
      );
      await flow.open();
      expect(await flow.deleteVoice('a' * 32), isTrue);
      expect((await HistoryRepository(db).watch().first).single.notes, isEmpty);
      await flow.startVoice();
      await flow.stopVoice();
      expect(
        (await HistoryRepository(db).watch().first).single.notes.single.id,
        id,
      );
      await flow.close();
      flow.dispose();
      await audio.close();
    },
  );

  test(
    'completed V2 reopens fresh clock and retains the daily draft',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var now = DateTime.utc(2026);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      var flow = SurvivalController(
        store,
        () => now,
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await flow.navigateTo(SurvivalV2Station.writing.storageId);
      flow.setNote('not published');
      await flow.skipWrite();
      flow.markRelieved();
      final started = flow.session!.startedAt;
      await flow.close();
      flow.dispose();
      now = now.add(const Duration(minutes: 10));
      flow = SurvivalController(store, () => now, variant: SurvivalVariant.v2);
      await flow.open();
      expect(flow.session!.startedAt, now);
      expect(flow.session!.startedAt, isNot(started));
      expect(flow.session!.note, 'not published');
      expect(flow.complete, isFalse);
      expect(flow.session!.step, 0);
      expect(flow.remaining, const Duration(minutes: 15));
      await flow.restart();
      expect(flow.session!.startedAt, now);
      expect(flow.session!.note, 'not published');
      await flow.close();
      flow.dispose();
    },
  );

  test('removing last panic voice leaves no empty published event', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await _period(db);
    final voices = VoiceRepository(
      db,
      (_) async => true,
      afterPanicDelete: PanicRepository(db).afterVoiceDeletion,
    );
    final audio = VoiceCoordinator(
      voices,
      FakePlatform(),
      newId: () => 'a' * 32,
    );
    final flow = SurvivalController(
      PanicRepository(db, variant: SurvivalVariant.v2),
      () => DateTime.utc(2026),
      variant: SurvivalVariant.v2,
      voice: audio,
    );
    await flow.open();
    await flow.startVoice();
    await flow.stopVoice();
    expect(await flow.saveNote(), isTrue);
    expect(
      (await HistoryRepository(db).watch().first).single.notes,
      hasLength(1),
    );
    expect(await flow.deleteVoice('a' * 32), isTrue);
    expect((await HistoryRepository(db).watch().first).single.notes, isEmpty);
    expect(await flow.saveNote(), isFalse);
    await flow.close();
    flow.dispose();
    await audio.close();
  });

  test(
    'failed explicit restart retains draft and audio backing record',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      final draft = SurvivalSession(
        startedAt: DateTime.utc(2026),
        note: 'keep',
      );
      await store.ensureDraft(draft, DateTime.utc(2026));
      var now = DateTime.utc(2026, 1, 1, 0, 1);
      final flow = SurvivalController(
        store,
        () => now,
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      await db.customStatement(
        "CREATE TRIGGER reject_new_session BEFORE UPDATE ON survival_sessions WHEN json_extract(NEW.payload,'\$.startedAt') != json_extract(OLD.payload,'\$.startedAt') BEGIN SELECT RAISE(ABORT,'synthetic restart failure'); END",
      );
      now = now.add(const Duration(minutes: 1));
      await flow.restart();
      expect(flow.session!.note, 'keep');
      expect(flow.error, isNotNull);
      expect(await db.select(db.survivalNotes).get(), hasLength(1));
      expect((await store.loadSession())!.note, 'keep');
      await flow.close();
      flow.dispose();
    },
  );
  test(
    'history rename and editor title clearing remain canonical when V2 session resumes',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final repository = PanicRepository(db, variant: SurvivalVariant.v2);
      final session = SurvivalSession(
        startedAt: DateTime.utc(2026),
        step: 2,
        note: 'Published',
        title: 'Old title',
      );
      final id = await repository.saveNote(
        session.note,
        DateTime.utc(2026),
        session: session,
      );
      await repository.renameNote(id, '  New title  ');
      final resumed = await repository.loadSession();
      expect(resumed!.savedNoteId, id);
      expect(resumed.title, 'New title');
      final saved = await repository.loadPublishedNote(id);
      await repository.updatePublishedNote(
        saved!.copyWith(title: '  ', note: 'Revised'),
        DateTime.utc(2027),
      );
      final reedited = await repository.loadSession();
      expect(reedited!.title, isNull);
      expect(reedited.note, 'Revised');
      expect(
        (await db.select(db.survivalNotes).getSingle()).createdAtUtc,
        DateTime.utc(2026),
      );
      expect(await db.select(db.survivalNotes).get(), hasLength(1));
    },
  );
  test(
    'published note session retains later unsaved writing draft on reopen',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _period(db);
      final repository = PanicRepository(db, variant: SurvivalVariant.v2);
      final session = SurvivalSession(
        startedAt: DateTime.utc(2026),
        step: 2,
        note: 'Published',
        title: 'Saved title',
      );
      final id = await repository.saveNote(
        session.note,
        DateTime.utc(2026),
        session: session,
      );
      await repository.saveSession(
        session.copyWith(
          savedNoteId: id,
          note: 'Later private draft',
          title: 'Draft title',
        ),
      );
      final resumed = await repository.loadSession();
      expect(resumed!.note, 'Later private draft');
      expect(resumed.title, 'Draft title');
      expect((await db.select(db.survivalNotes).getSingle()).body, 'Published');
    },
  );
}
