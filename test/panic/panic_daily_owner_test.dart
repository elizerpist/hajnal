import 'dart:convert';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide SurvivalSession;
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/application/panic_note_editing_store.dart';
import 'package:hajnal/features/panic/application/panic_recovery_editing_store.dart';
import 'package:hajnal/features/panic/application/panic_store.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import '../voice/voice_coordinator_test.dart' show FakePlatform;
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';

void main() {
  late HajnalDatabase db;
  setUp(() async {
    db = HajnalDatabase(NativeDatabase.memory());
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-12-01',1)",
    );
  });
  tearDown(() => db.close());

  test(
    'deleting a legacy daily duplicate resumes the remaining owner without resurrecting deleted content',
    () async {
      final now = DateTime(2026, 12, 17, 10);
      final ids = <int>[];
      for (final body in ['Delete me', 'Remaining note']) {
        ids.add(
          await db
              .into(db.survivalNotes)
              .insert(
                SurvivalNotesCompanion.insert(
                  body: body,
                  createdAtUtc: now.toUtc(),
                  periodId: const Value(1),
                  localDate: const Value('2026-12-17'),
                  title: Value(body),
                ),
              ),
        );
      }
      for (var i = 0; i < ids.length; i++) {
        await db.customStatement(
          "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,state,duration_ms,byte_length) VALUES (?, ?, 1, 'ready', 1000, 512)",
          [(i == 0 ? 'c' : 'd') * 32, ids[i]],
        );
      }
      final repo = PanicRepository(db);
      final old = await repo.openDailySession(now);
      expect(old.savedNoteId, ids.first);
      await HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      ).deleteEvent(
        HistoryEvent(
          HistoryEventType.note,
          now,
          'Delete me',
          noteId: ids.first,
        ),
      );
      await expectLater(
        repo.saveSession(old.copyWith(note: 'Deleted stale callback')),
        throwsA(isA<PanicDraftConflict>()),
      );
      final next = await repo.openDailySession(
        now.add(const Duration(minutes: 1)),
      );
      expect(next.savedNoteId, ids.last);
      expect(next.note, 'Remaining note');
      expect(next.title, 'Remaining note');
      expect(
        await repo.saveNote(
          next.note,
          now,
          existingId: next.savedNoteId,
          session: next,
        ),
        ids.last,
      );
      expect((await db.select(db.survivalNotes).getSingle()).periodId, 1);
      expect(
        (await db.select(db.survivalNotes).getSingle()).createdAtUtc,
        now.toUtc(),
      );
      expect(
        (await db.select(db.voiceMemos).getSingle()).survivalNoteId,
        ids.last,
      );
      expect((await db.select(db.voiceCleanup).getSingle()).memoId, 'c' * 32);
      expect(
        await repo.recoveryDrafts(),
        isEmpty,
        reason:
            'Explicitly deleted content must not reappear as a recovered draft',
      );
    },
  );

  test(
    'late callbacks preserve a claimed recovery and concurrent recovery edits',
    () async {
      final now = DateTime(2026, 12, 17);
      final first = PanicRepository(db),
          second = PanicRepository(db, variant: SurvivalVariant.v2);
      final old = await first.openDailySession(now);
      final current = await second.openDailySession(now);
      await second.saveSession(current.copyWith(note: 'Current daily draft'));
      await expectLater(
        first.saveSession(old.copyWith(note: 'Late first')),
        throwsA(isA<PanicDraftConflict>()),
      );
      final key = (await first.recoveryDrafts()).single.id;
      final editing = (await first.openRecovery(key))!;
      await first.saveRecovery(
        key,
        editing.copyWith(note: 'Explicit recovered edit'),
      );
      await expectLater(
        first.saveSession(old.copyWith(note: 'Late second')),
        throwsA(isA<PanicDraftConflict>()),
      );
      var recoveries = await first.recoveryDrafts();
      expect(
        recoveries.singleWhere((r) => r.id == key).session.note,
        'Explicit recovered edit',
      );
      expect(recoveries.any((r) => r.session.note == 'Late second'), isTrue);
      final a = (await first.openRecovery(key))!;
      final b = (await first.openRecovery(key))!;
      await first.saveRecovery(key, b.copyWith(note: 'New recovery editor'));
      await expectLater(
        first.saveRecovery(key, a.copyWith(note: 'Old recovery editor')),
        throwsA(isA<PanicDraftConflict>()),
      );
      recoveries = await first.recoveryDrafts();
      expect(
        recoveries.singleWhere((r) => r.id == key).session.note,
        'New recovery editor',
      );
      expect(
        recoveries.any((r) => r.session.note == 'Old recovery editor'),
        isTrue,
      );
      expect((await second.openDailySession(now)).note, 'Current daily draft');
    },
  );

  test(
    'real reentry resets route and shares only the opened local day draft',
    () async {
      var now = DateTime(2026, 12, 17, 23, 58);
      final old = SurvivalController(PanicRepository(db), () => now);
      await old.open();
      old.next();
      old.setTitle('Own title');
      old.setNote('Private text', document: '[{"insert":"Private text\\n"}]');
      await old.close();
      old.dispose();
      now = now.add(const Duration(minutes: 1));
      final next = SurvivalController(
        PanicRepository(db, variant: SurvivalVariant.v2),
        () => now,
        variant: SurvivalVariant.v2,
      );
      await next.open();
      expect(next.session!.step, 0);
      expect(next.session!.startedAt, now);
      expect(next.session!.note, 'Private text');
      expect(next.session!.title, 'Own title');
      expect(next.session!.noteDocument, '[{"insert":"Private text\\n"}]');
      expect(next.resumed, isFalse);
      expect(await db.select(db.survivalNotes).get(), isEmpty);
      now = now.add(const Duration(minutes: 2));
      next.setNote('Still yesterday');
      expect(await next.saveNote(), isTrue);
      expect(
        (await db.select(db.survivalNotes).getSingle()).localDate,
        '2026-12-17',
      );
      await next.close();
      next.dispose();
      final tomorrow = SurvivalController(PanicRepository(db), () => now);
      await tomorrow.open();
      expect(tomorrow.session!.note, isEmpty);
      expect(tomorrow.session!.localDate, '2026-12-18');
      await tomorrow.close();
      tomorrow.dispose();
    },
  );

  test(
    'same day across variants and periods updates the existing published owner',
    () async {
      final now = DateTime(2026, 12, 17);
      final legacy = PanicRepository(db);
      var session = await legacy.openDailySession(now);
      session = session.copyWith(note: 'First');
      await legacy.saveSession(session);
      final id = await legacy.saveNote(session.note, now, session: session);
      await db.customStatement(
        'UPDATE recovery_periods SET closed_at_utc=2 WHERE id=1',
      );
      await db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (2,'2026-12-17',3)",
      );
      final other = PanicRepository(db, variant: SurvivalVariant.v2);
      final reopened = await other.openDailySession(
        now.add(const Duration(hours: 1)),
      );
      expect(reopened.savedNoteId, id);
      await other.saveSession(reopened.copyWith(note: 'Updated'));
      expect(
        await other.saveNote(
          'Updated',
          now,
          existingId: id,
          session: reopened.copyWith(note: 'Updated'),
        ),
        id,
      );
      final rows = await db.select(db.survivalNotes).get();
      expect(rows, hasLength(1));
      expect(rows.single.periodId, 1);
      expect(rows.single.body, 'Updated');
    },
  );

  test(
    'late stale autosave is rejected and its content is recoverable',
    () async {
      final now = DateTime(2026, 12, 17);
      final first = PanicRepository(db);
      final second = PanicRepository(db, variant: SurvivalVariant.v2);
      final a = await first.openDailySession(now);
      final b = await second.openDailySession(now);
      await second.saveSession(b.copyWith(note: 'Newer'));
      await expectLater(
        first.saveSession(a.copyWith(note: 'Stale but valuable')),
        throwsStateError,
      );
      final recoveries = await first.recoveryDrafts();
      expect(
        recoveries.any((r) => r.session.note == 'Stale but valuable'),
        isTrue,
      );
      final latest = await second.openDailySession(now);
      expect(latest.note, 'Newer');
    },
  );

  test(
    'two old variant drafts stay separately recoverable without arbitrary merge',
    () async {
      final now = DateTime.utc(2026, 12, 17, 10);
      for (final pair in [(1, 'Legacy'), (2, 'V2')]) {
        await db
            .into(db.survivalSessions)
            .insert(
              SurvivalSessionsCompanion.insert(
                id: Value(pair.$1),
                payload: jsonEncode(
                  SurvivalSession(
                    startedAt: now,
                    step: 2,
                    note: pair.$2,
                  ).toJson(),
                ),
              ),
            );
      }
      final repo = PanicRepository(db);
      final fresh = await repo.openDailySession(now);
      expect(fresh.note, isEmpty);
      final recovered = await repo.recoveryDrafts();
      expect(
        recovered.map((r) => r.session.note),
        containsAll(['Legacy', 'V2']),
      );
      expect(recovered.map((r) => r.variant).toSet(), {
        SurvivalVariant.legacy,
        SurvivalVariant.v2,
      });
      expect(await db.select(db.survivalNotes).get(), isEmpty);
    },
  );
  test(
    'autosave and skip preserve a published body and the same audio owner',
    () async {
      final now = DateTime(2026, 12, 17);
      final first = PanicRepository(db, variant: SurvivalVariant.v2);
      final flow = SurvivalController(
        first,
        () => now,
        variant: SurvivalVariant.v2,
      );
      await flow.open();
      flow.setNote('Published');
      expect(await flow.saveNote(), isTrue);
      final id = flow.session!.savedNoteId!;
      await db.customStatement(
        "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,state,duration_ms,byte_length) VALUES ('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',?,1,'ready',1000,512)",
        [id],
      );
      flow.setTitle('Private title');
      flow.setNote('Private replacement');
      await flow.navigateTo(2);
      expect(await flow.skipWrite(), isTrue);
      expect((await db.select(db.survivalNotes).getSingle()).body, 'Published');
      await flow.close();
      flow.dispose();
      final legacy = SurvivalController(
        PanicRepository(db),
        () => now.add(const Duration(minutes: 2)),
      );
      await legacy.open();
      expect(legacy.session!.note, 'Private replacement');
      expect(legacy.session!.title, 'Private title');
      expect(legacy.voiceOwner!.id, id);
      expect((await db.select(db.voiceMemos).getSingle()).survivalNoteId, id);
      await legacy.close();
      legacy.dispose();
    },
  );

  test(
    'recovered draft edits stay private and retain their original variant',
    () async {
      final now = DateTime.utc(2026, 12, 17);
      await PanicRepository(
        db,
      ).saveSession(SurvivalSession(startedAt: now, note: 'Old draft'));
      final store = PanicRepository(db);
      final recovery = (await store.recoveryDrafts()).single;
      final loaded = (await store.openRecovery(recovery.id))!;
      final edit = SurvivalController(
        PanicRecoveryEditingStore(store, recovery.id, loaded),
        () => now,
        variant: SurvivalVariant.v2,
        editingRecovery: true,
      );
      await edit.open();
      expect(edit.session!.step, 2);
      edit.setNote('Recovered changes');
      edit.setTitle('Recovered title');
      expect(await edit.saveNote(), isTrue);
      await edit.close();
      edit.dispose();
      final reopened = (await store.recoveryDrafts()).single;
      expect(reopened.variant, SurvivalVariant.legacy);
      expect(reopened.session.note, 'Recovered changes');
      expect(reopened.session.title, 'Recovered title');
      expect(await db.select(db.survivalNotes).get(), isEmpty);
    },
  );

  test(
    'stale historical edit preserves its unsaved text without changing either duplicate',
    () async {
      final now = DateTime(2026, 12, 17);
      for (final body in ['First historical', 'Second historical']) {
        await db
            .into(db.survivalNotes)
            .insert(
              SurvivalNotesCompanion.insert(
                body: body,
                createdAtUtc: now.toUtc(),
                periodId: const Value(1),
                localDate: const Value('2026-12-17'),
              ),
            );
      }
      final rows = await db.select(db.survivalNotes).get();
      final store = PanicRepository(db, variant: SurvivalVariant.v2);
      final a = (await store.loadPublishedNote(rows.last.id))!;
      final b = (await store.loadPublishedNote(rows.last.id))!;
      await store.updatePublishedNote(
        b.copyWith(note: 'New exact-ID value'),
        now,
      );
      await expectLater(
        store.updatePublishedNote(a.copyWith(note: 'Old editor value'), now),
        throwsA(isA<PanicDraftConflict>()),
      );
      final remaining = await db.select(db.survivalNotes).get();
      expect(remaining, hasLength(2));
      expect(remaining.first.body, 'First historical');
      expect(remaining.last.body, 'New exact-ID value');
      expect(remaining.last.periodId, rows.last.periodId);
      expect(remaining.last.createdAtUtc, rows.last.createdAtUtc);
      expect(
        (await store.recoveryDrafts()).any(
          (r) => r.session.note == 'Old editor value',
        ),
        isTrue,
      );
    },
  );

  test(
    'historical adapter advances its CAS revision on sequential autosaves',
    () async {
      final now = DateTime(2026, 12, 17);
      final store = PanicRepository(db);
      final id = await store.saveNote('Published', now);
      final value = (await store.loadPublishedNote(id))!;
      final adapter = PanicNoteEditingStore(store, value);
      await adapter.saveSession(value.copyWith(note: 'One'));
      await adapter.saveSession(value.copyWith(note: 'Two'));
      expect((await db.select(db.survivalNotes).getSingle()).body, 'Two');
    },
  );

  test(
    'failed private commit rolls back its lease so a real retry succeeds',
    () async {
      final store = PanicRepository(db);
      final s = await store.openDailySession(DateTime(2026, 12, 17));
      await db.customStatement(
        "CREATE TRIGGER reject_route BEFORE UPDATE ON survival_sessions WHEN NEW.id=1 BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
      );
      await expectLater(
        store.saveSession(s.copyWith(note: 'Retry me')),
        throwsA(anything),
      );
      await db.customStatement('DROP TRIGGER reject_route');
      await store.saveSession(s.copyWith(note: 'Retry me'));
      expect(
        (await store.openDailySession(DateTime(2026, 12, 17))).note,
        'Retry me',
      );
    },
  );

  test(
    'audio-only legacy V2 reentry retains title document owner without publication',
    () async {
      var now = DateTime(2026, 12, 17, 10);
      final oldStore = PanicRepository(db);
      final newStore = PanicRepository(db, variant: SurvivalVariant.v2);
      final voices = VoiceRepository(
        db,
        (_) async => true,
        afterPanicDelete: oldStore.afterVoiceDeletion,
      );
      final audio = VoiceCoordinator(
        voices,
        FakePlatform(),
        newId: () => 'b' * 32,
      );
      addTearDown(audio.close);
      var modern = SurvivalController(
        newStore,
        () => now,
        variant: SurvivalVariant.v2,
        voice: audio,
      );
      await modern.open();
      final firstStart = modern.session!.startedAt;
      await modern.navigateTo(2);
      modern.setTitle('Only voice');
      modern.setNote('', document: '[{"insert":"\\n"}]');
      await modern.startVoice();
      await modern.stopVoice();
      final owner = modern.voiceOwner!;
      expect(await voices.watchOwner(owner).first, hasLength(1));
      final document = modern.session!.noteDocument;
      await modern.close();
      modern.dispose();
      now = now.add(const Duration(minutes: 2));
      final legacy = SurvivalController(oldStore, () => now, voice: audio);
      await legacy.open();
      expect(legacy.session!.step, 0);
      expect(legacy.session!.startedAt, now);
      expect(legacy.session!.startedAt, isNot(firstStart));
      expect(legacy.session!.note, isEmpty);
      expect(legacy.session!.title, 'Only voice');
      expect(legacy.session!.noteDocument, document);
      expect(legacy.voiceOwner, owner);
      expect(await voices.watchOwner(legacy.voiceOwner!).first, hasLength(1));
      expect(
        (await db.select(db.survivalNotes).getSingle()).published,
        isFalse,
      );
      await legacy.close();
      legacy.dispose();
      now = now.add(const Duration(minutes: 2));
      modern = SurvivalController(
        newStore,
        () => now,
        variant: SurvivalVariant.v2,
        voice: audio,
      );
      await modern.open();
      expect(modern.session!.step, 0);
      expect(modern.session!.startedAt, now);
      expect(modern.voiceOwner, owner);
      expect(modern.session!.title, 'Only voice');
      expect(modern.session!.noteDocument, document);
      expect(
        (await db.select(db.survivalNotes).getSingle()).published,
        isFalse,
      );
      await modern.close();
      modern.dispose();
    },
  );

  test(
    'controller can close after its stale version was durably recovered',
    () async {
      final now = DateTime(2026, 12, 17);
      final repo = PanicRepository(db);
      final a = SurvivalController(repo, () => now);
      final b = SurvivalController(
        PanicRepository(db, variant: SurvivalVariant.v2),
        () => now,
        variant: SurvivalVariant.v2,
      );
      await a.open();
      await b.open();
      b.setNote('New canonical');
      expect(await b.flush(), isTrue);
      a.setNote('Recovered stale');
      expect(await a.flush(), isTrue);
      expect(a.error, isA<PanicDraftConflict>());
      await a.close();
      a.dispose();
      expect(
        (await repo.recoveryDrafts()).any(
          (r) => r.session.note == 'Recovered stale',
        ),
        isTrue,
      );
      expect((await repo.openDailySession(now)).note, 'New canonical');
      await b.close();
      b.dispose();
    },
  );
}
