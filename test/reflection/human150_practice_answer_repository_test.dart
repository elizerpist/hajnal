import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/data/practice_entry_repository.dart';

void main() {
  late HajnalDatabase db;
  late ReflectionRepository reflection;
  late PracticeEntryRepository practice;
  late int period;
  setUp(() async {
    db = HajnalDatabase(NativeDatabase.memory());
    period = await db
        .into(db.recoveryPeriods)
        .insert(
          RecoveryPeriodsCompanion.insert(
            startLocalDate: '2026-01-01',
            createdAtUtc: DateTime.utc(2026),
          ),
        );
    await db.customStatement(
      "INSERT INTO practice_cards(id,card_text,title,status,created_at_utc,updated_at_utc) VALUES (10,'Original card','Original title','active',1,1)",
    );
    reflection = ReflectionRepository(db, PracticeRepository(db));
    practice = PracticeEntryRepository(db);
  });
  tearDown(() => db.close());

  test(
    'repository finish cannot publish blank applied; correction keeps draft ID',
    () async {
      final writing = await reflection.open(period, DateTime.now());
      final card = (await reflection.loadPractice(writing.id)).activeCard!;
      await reflection.selectPractice(writing.id, card);
      final answer = ReflectionPracticeAnswer(
        reflectionId: writing.id,
        cardId: card.id,
        cardText: card.text,
        title: card.title,
        observation: 'applied',
        note: '\n ',
      );
      await reflection.savePracticeAnswer(writing.id, answer);
      final before = await db.select(db.practiceEntries).getSingle();
      await expectLater(
        reflection.finish(writing.copyWith(text: 'Napi írás')),
        throwsA(isA<PracticeAnswerRequired>()),
      );
      expect(
        (await db.select(db.practiceEntries).getSingle()).completed,
        isFalse,
      );
      expect((await reflection.openById(writing.id)).completed, isFalse);
      await reflection.savePracticeAnswer(
        writing.id,
        answer.copyWith(note: ' Megálltam, és kérdeztem. '),
      );
      await reflection.finish(writing.copyWith(text: 'Napi írás'));
      final saved = await db.select(db.practiceEntries).getSingle();
      expect(saved.id, before.id);
      expect(saved.completed, isTrue);
      expect(saved.note, ' Megálltam, és kérdeztem. ');
      expect((await reflection.openById(writing.id)).completed, isTrue);
    },
  );

  test(
    'already published applied cannot bypass validation on repeat finish',
    () async {
      final writing = await reflection.open(period, DateTime.now());
      final card = (await reflection.loadPractice(writing.id)).activeCard!;
      await reflection.selectPractice(writing.id, card);
      final answer = ReflectionPracticeAnswer(
        reflectionId: writing.id,
        cardId: card.id,
        cardText: card.text,
        observation: 'applied',
        note: 'Válasz',
        noteDocument: 'Valid document',
      );
      await reflection.savePracticeAnswer(writing.id, answer);
      await reflection.finish(writing);
      final id = (await db.select(db.practiceEntries).getSingle()).id;
      await reflection.savePracticeAnswer(
        writing.id,
        answer.copyWith(note: ' ', noteDocument: 'Invalid document'),
      );
      await expectLater(
        reflection.finish(writing),
        throwsA(isA<PracticeAnswerRequired>()),
      );
      final retained = await db.select(db.practiceEntries).getSingle();
      expect(retained.id, id);
      expect(retained.completed, isTrue);
      expect(retained.answer, 'applied');
      expect(retained.note, 'Válasz');
      expect(retained.noteDocument, 'Valid document');
      final cached = await db.select(db.reflectionPracticeAnswers).getSingle();
      expect(cached.observation, 'applied');
      expect(cached.note, ' ');
      expect(cached.noteDocument, 'Invalid document');
    },
  );

  test(
    'negative result never publishes inactive positive text or document',
    () async {
      final writing = await reflection.open(period, DateTime.now());
      final card = (await reflection.loadPractice(writing.id)).activeCard!;
      await reflection.selectPractice(writing.id, card);
      await reflection.savePracticeAnswer(
        writing.id,
        ReflectionPracticeAnswer(
          reflectionId: writing.id,
          cardId: card.id,
          cardText: card.text,
          observation: 'not_applied',
          note: 'Privát pozitív piszkozat',
          noteDocument: '{"private":"positive"}',
        ),
      );
      await reflection.finish(writing);
      final saved = await db.select(db.practiceEntries).getSingle();
      expect(saved.answer, 'not_applied');
      expect(saved.completed, isTrue);
      expect(saved.note, isEmpty);
      expect(saved.noteDocument, isNull);
      final cached = await db.select(db.reflectionPracticeAnswers).getSingle();
      expect(cached.note, 'Privát pozitív piszkozat');
      expect(cached.noteDocument, '{"private":"positive"}');
    },
  );

  test(
    'historical exact-ID save uses original answer and immutable source',
    () async {
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_title,card_text,answer,note,completed) VALUES(82,?,'2026-12-01',NULL,'Historical name','Historical source','applied','Original note',1)",
        [period],
      );
      final original = await practice.openById(82);
      await expectLater(
        practice.save(original.copyWith(note: '\n ')),
        throwsA(isA<PracticeAnswerRequired>()),
      );
      expect((await practice.openById(82)).note, original.note);
      // A caller cannot turn the immutable original answer into a bypass.
      await expectLater(
        practice.save(original.copyWith(answer: 'not_applied', note: ' ')),
        throwsA(isA<PracticeAnswerRequired>()),
      );
      await practice.save(original.copyWith(note: 'Szerkesztett válasz'));
      final edited = await practice.openById(82);
      expect(edited.id, original.id);
      expect(edited.periodId, original.periodId);
      expect(edited.date, original.date);
      expect(edited.cardId, isNull);
      expect(edited.snapshotTitle, original.snapshotTitle);
      expect(edited.cardText, original.cardText);
      expect(edited.answer, 'applied');
      expect(edited.note, 'Szerkesztett válasz');
      expect(await db.select(db.practiceEntries).get(), hasLength(1));
      expect(await db.select(db.dailyReflections).get(), isEmpty);
    },
  );

  test(
    'completed historical blank autosave preserves valid published body',
    () async {
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,note,note_document,completed) VALUES(88,?,'2026-12-01',NULL,'Historical source','applied','Valid published note','Original document',1)",
        [period],
      );
      final original = await practice.openById(88);
      final candidate = original.copyWith(
        note: '\n ',
        noteDocument: 'Blank document',
        title: 'Updated own title',
      );
      await practice.saveDraft(candidate);
      final retained = await practice.openById(88);
      expect(retained.note, original.note);
      expect(retained.noteDocument, original.noteDocument);
      expect(retained.title, 'Updated own title');
      expect(retained.completed, isTrue);
      await expectLater(
        practice.save(candidate),
        throwsA(isA<PracticeAnswerRequired>()),
      );
      expect((await practice.openById(88)).note, original.note);
      expect(await db.select(db.practiceEntries).get(), hasLength(1));
      expect(await db.select(db.dailyReflections).get(), isEmpty);
    },
  );

  test('legacy and negative historical saves retain answer semantics', () async {
    await db.customStatement(
      "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,note,completed) VALUES(91,?,'2026-11-01',NULL,'Old source','attempted','',1),(92,?,'2026-11-02',NULL,'Other source','not_applied','',1)",
      [period, period],
    );
    final legacy = await practice.openById(91);
    await practice.save(legacy.copyWith(title: 'Régi esemény'));
    final negative = await practice.openById(92);
    await practice.save(
      negative.copyWith(note: 'Hidden', noteDocument: 'Hidden'),
    );
    expect((await practice.openById(91)).answer, 'attempted');
    expect((await practice.openById(92)).note, isEmpty);
    expect((await practice.openById(92)).noteDocument, isNull);
    expect(await db.select(db.practiceEntries).get(), hasLength(2));
  });
}
