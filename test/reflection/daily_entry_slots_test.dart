import 'package:drift/native.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/domain/calendar.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/data/practice_entry_repository.dart';

void main() {
  late HajnalDatabase db;
  late ReflectionRepository store;
  late String day;
  setUp(() async {
    db = HajnalDatabase(NativeDatabase.memory());
    day = validatedStartDate(DateTime.now(), DateTime.now());
    await db.customStatement(
      "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(8,'2026-01-01',1,2),(9,'2026-01-02',3,NULL)",
    );
    await db.customStatement(
      "INSERT INTO practice_cards(id,card_text,title,status,created_at_utc,updated_at_utc) VALUES(10,'New definition','New card title','active',1,1),(11,'Other card','Other','paused',1,1)",
    );
    store = ReflectionRepository(db, PracticeRepository(db));
  });
  tearDown(() => db.close());

  test(
    'one local day publishes three independent slots without duplicates',
    () async {
      final now = DateTime.now();
      final reflection = await store.open(9, now);
      final view = await store.loadPractice(reflection.id);
      final card = view.activeCard!;
      await store.selectPractice(reflection.id, card);
      await store.savePracticeAnswer(
        reflection.id,
        ReflectionPracticeAnswer(
          reflectionId: reflection.id,
          cardId: card.id,
          cardText: card.text,
          observation: 'applied',
          note: 'Practice',
        ),
      );
      await store.finish(reflection.copyWith(text: 'Reflection'));
      final panic = PanicRepository(db);
      final noteId = await panic.saveNote('Panic', now);
      expect(await panic.saveNote('Updated panic', now), noteId);
      await store.finish(
        (await store.open(9, now)).copyWith(text: 'Updated reflection'),
      );
      final reflections = await db.select(db.dailyReflections).get();
      final practices = await db.select(db.practiceEntries).get();
      final notes = await db.select(db.survivalNotes).get();
      expect(reflections, hasLength(1));
      expect(reflections.single.completed, isTrue);
      expect(practices, hasLength(1));
      expect(practices.single.completed, isTrue);
      expect(notes, hasLength(1));
      expect(notes.single.published, isTrue);
      expect(
        {
          reflections.single.localDate,
          practices.single.localDate,
          notes.single.localDate,
        },
        {day},
      );
    },
  );

  test(
    'daily reflection resumes original period and legacy duplicates remain exact-ID editable',
    () async {
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,body,completed) VALUES(21,8,?,'Original',1),(22,9,?,'Legacy duplicate',1)",
        [day, day],
      );
      final resumed = await store.open(9, DateTime.now());
      expect(resumed.id, 21);
      expect(resumed.periodId, 8);
      await store.saveWriting(resumed.copyWith(text: 'Updated original'));
      final duplicate = await store.openById(22);
      await store.saveWriting(duplicate.copyWith(title: 'Exact old duplicate'));
      expect((await store.openById(21)).text, 'Updated original');
      expect((await store.openById(22)).text, 'Legacy duplicate');
      expect(await db.select(db.dailyReflections).get(), hasLength(2));
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final older = await store.open(9, yesterday);
      expect(older.id, isNot(21));
      expect(older.date.day, yesterday.day);
    },
  );

  test(
    'concurrent daily opens and repeat completion have one stable reflection ID',
    () async {
      final opened = await Future.wait([
        store.open(9, DateTime.now()),
        store.open(9, DateTime.now()),
      ]);
      expect(opened[0].id, opened[1].id);
      await Future.wait([
        store.finish(opened[0].copyWith(text: 'One')),
        store.finish(opened[1].copyWith(text: 'Two')),
      ]);
      expect(await db.select(db.dailyReflections).get(), hasLength(1));
    },
  );

  test(
    'practice continues its original global owner and refuses a different published card',
    () async {
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_title,card_text,answer,note,completed) VALUES(31,8,?,10,'Original title','Original snapshot','applied','Original note',1)",
        [day],
      );
      final reflection = await store.open(9, DateTime.now());
      final view = await store.loadPractice(reflection.id);
      expect(view.selectedCardId, 10);
      final answer = view.answers.singleWhere((a) => a.entryId == 31);
      expect(answer.cardText, 'Original snapshot');
      await expectLater(
        store.selectPractice(
          reflection.id,
          view.cards.singleWhere((c) => c.id == 11),
        ),
        throwsStateError,
      );
      await store.savePracticeAnswer(
        reflection.id,
        answer.copyWith(note: 'Continued'),
      );
      await store.finish(reflection);
      final entries = await db.select(db.practiceEntries).get();
      expect(entries, hasLength(1));
      expect(entries.single.id, 31);
      expect(entries.single.periodId, 8);
      expect(entries.single.cardTitle, 'Original title');
      expect(entries.single.cardText, 'Original snapshot');
      expect(entries.single.note, 'Continued');
    },
  );

  test(
    'concurrent different-card publication keeps one event and the other private draft',
    () async {
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,practice_selected_card_id) VALUES(21,8,?,10),(22,9,?,11)",
        [day, day],
      );
      for (final (id, card) in [(21, 10), (22, 11)]) {
        await store.savePracticeAnswer(
          id,
          ReflectionPracticeAnswer(
            reflectionId: id,
            cardId: card,
            cardText: 'Snapshot $card',
            observation: 'applied',
            note: 'Private $card',
          ),
        );
      }
      Future<bool> publish(int id) async {
        try {
          await store.finish(await store.openById(id));
          return true;
        } on StateError {
          return false;
        }
      }

      final results = await Future.wait([publish(21), publish(22)]);
      expect(results.where((value) => value), hasLength(1));
      final rows = await db.select(db.practiceEntries).get();
      expect(rows.where((row) => row.completed), hasLength(1));
      expect(
        rows.where((row) => !row.completed).single.note,
        startsWith('Private'),
      );
      expect(
        (await db.select(db.dailyReflections).get()).every(
          (row) => !row.completed,
        ),
        isTrue,
      );
    },
  );

  test(
    'a legacy same-card draft does not replace or merge into the published snapshot',
    () async {
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,body,completed,practice_selected_card_id) VALUES(21,9,?,'Current core',1,10)",
        [day],
      );
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,note,completed) VALUES(31,8,?,10,'Original snapshot','not_applied','',1),(32,9,?,10,'Other private snapshot','applied','Unrelated private text',0)",
        [day, day],
      );
      await db.customStatement(
        "INSERT INTO reflection_practice_answers(reflection_id,card_id,card_text,note) VALUES(21,10,'Other private snapshot','Unrelated private text')",
      );
      final view = await store.loadPractice(21);
      final selected = view.answers.singleWhere(
        (answer) => answer.cardId == 10,
      );
      expect(selected.entryId, 31);
      expect(selected.cardText, 'Original snapshot');
      expect(selected.note, isEmpty);
      await store.savePracticeAnswer(
        21,
        selected.copyWith(observation: 'applied', note: 'New explicit text'),
      );
      final entries = PracticeEntryRepository(db);
      expect((await entries.openById(31)).note, 'New explicit text');
      expect((await entries.openById(32)).note, 'Unrelated private text');
      expect((await entries.openById(32)).completed, isFalse);
    },
  );

  test(
    'an old-day reflection keeps its original practice selection despite another global legacy owner',
    () async {
      const oldDay = '2025-01-02';
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,body,completed,practice_selected_card_id) VALUES(21,8,?,'First core',1,10),(22,9,?,'Original second core',1,11)",
        [oldDay, oldDay],
      );
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,note,completed) VALUES(31,8,?,10,'First legacy snapshot','remembered','First answer',1),(32,9,?,11,'Original second snapshot','attempted','Original second answer',1)",
        [oldDay, oldDay],
      );
      final view = await store.loadPractice(22);
      expect(view.live, isFalse);
      expect(view.selectedCardId, 11);
      expect(view.cards, isEmpty);
      final answer = view.answers.single;
      expect(answer.entryId, 32);
      expect(answer.cardId, 11);
      expect(answer.cardText, 'Original second snapshot');
      expect(answer.observation, 'attempted');
      expect(answer.note, 'Original second answer');
      expect(await db.select(db.practiceEntries).get(), hasLength(2));
    },
  );

  test(
    'legacy practice duplicates remain exact-ID editable without relabelling',
    () async {
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,completed) VALUES(31,8,?,10,'First old','remembered',1),(32,9,?,11,'Second old','attempted',1)",
        [day, day],
      );
      final entries = PracticeEntryRepository(db);
      final old = await entries.openById(32);
      await entries.save(
        old.copyWith(note: 'Exact second', title: 'Own title'),
      );
      expect((await entries.openById(31)).cardText, 'First old');
      expect((await entries.openById(32)).answer, 'attempted');
      expect((await entries.openById(32)).periodId, 9);
      expect(await db.select(db.practiceEntries).get(), hasLength(2));
    },
  );

  test(
    'deleting a global owner clears alias drafts but preserves another legacy owner cache',
    () async {
      await db.customStatement(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(10,'2026-01-03',4,5)",
      );
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,body) VALUES(21,8,?,'Keep core A'),(22,9,?,'Keep core B'),(23,10,?,'Keep core C')",
        [day, day, day],
      );
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_text,answer,completed) VALUES(31,8,?,10,'First owner','applied',1),(32,9,?,10,'Other legacy owner','remembered',1)",
        [day, day],
      );
      await db.customStatement(
        "INSERT INTO reflection_practice_answers(reflection_id,card_id,card_text,note) VALUES(21,10,'First owner','A'),(22,10,'Other legacy owner','B'),(23,10,'Alias of first owner','C')",
      );
      await PracticeEntryRepository(db).delete(31);
      final drafts = await db.select(db.reflectionPracticeAnswers).get();
      expect(drafts, hasLength(1));
      expect(drafts.single.reflectionId, 22);
      expect(drafts.single.note, 'B');
      expect((await db.select(db.practiceEntries).getSingle()).id, 32);
      expect(await db.select(db.dailyReflections).get(), hasLength(3));
    },
  );
}
