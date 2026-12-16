import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/practice_entry_controller.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';

void main() {
  test('historical answer labels preserve their original meaning', () {
    expect(practiceAnswerLabel('remembered'), 'Eszembe jutott');
    expect(practiceAnswerLabel('attempted'), 'Megpróbáltam');
    expect(practiceAnswerLabel('no_opportunity'), 'Ma nem volt rá alkalom');
    expect(practiceAnswerLabel('applied'), 'Sikerült alkalmaznom');
    expect(practiceAnswerLabel('not_applied'), 'Ma nem alkalmaztam');
  });
  late HajnalDatabase db;
  late ReflectionRepository store;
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
    store = ReflectionRepository(db, PracticeRepository(db));
    await db.customStatement(
      "INSERT INTO practice_cards(id,card_text,title,status,created_at_utc,updated_at_utc) VALUES (10,'First card','Original','active',1,1),(11,'Second card','Other','paused',1,1)",
    );
  });
  tearDown(() => db.close());

  test('selected card and separate per-card drafts survive reopen', () async {
    final controller = ReflectionController(store);
    await controller.open(period, DateTime.now());
    final first = controller.practiceAnswer!;
    controller.updatePractice(
      first.copyWith(observation: 'applied', note: 'First situation'),
    );
    await controller.selectPractice(
      controller.practiceView!.cards.singleWhere((c) => c.id == 11),
    );
    controller.updatePractice(
      controller.practiceAnswer!.copyWith(observation: 'not_applied'),
    );
    expect(await controller.flush(), isTrue);
    await controller.close();
    controller.dispose();
    final reopened = ReflectionController(store);
    addTearDown(reopened.dispose);
    await reopened.open(period, DateTime.now());
    expect(reopened.practiceView!.selectedCardId, 11);
    expect(reopened.practiceAnswer!.observation, 'not_applied');
    await reopened.selectPractice(
      reopened.practiceView!.cards.singleWhere((c) => c.id == 10),
    );
    expect(reopened.practiceAnswer!.note, 'First situation');
    expect(reopened.practiceAnswer!.entryId, isNotNull);
    await reopened.close();
  });

  test(
    'practice-only publishes one independent event and deletion stays independent',
    () async {
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'not_applied',
          note: 'hidden positive draft',
        ),
      );
      expect(await controller.finish(), isTrue);
      final rows = await db
          .customSelect('SELECT * FROM practice_entries')
          .get();
      expect(rows.single.read<String>('answer'), 'not_applied');
      expect(rows.single.read<String>('note'), '');
      expect((await store.openById(controller.entry!.id)).completed, isFalse);
      final history = HistoryRepository(db);
      final periodView = (await history.watch().first).single;
      expect(periodView.practices, hasLength(1));
      expect(periodView.reflections, isEmpty);
      final id = rows.single.read<int>('id');
      await db.customStatement('DELETE FROM daily_reflections WHERE id = ?', [
        controller.entry!.id,
      ]);
      expect(
        await db
            .customSelect(
              'SELECT id FROM practice_entries WHERE id = ?',
              variables: [Variable(id)],
            )
            .get(),
        hasLength(1),
      );
      await controller.close();
    },
  );

  test(
    'combined publish is idempotent and historical title is own source',
    () async {
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      controller.update(controller.entry!.copyWith(mood: 3, text: 'Daily'));
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'applied',
          note: 'Practice',
          ownTitle: 'Own entry',
        ),
      );
      expect(await controller.finish(), isTrue);
      expect(await controller.finish(), isTrue);
      final history = HistoryRepository(db);
      var view = (await history.watch().first).single;
      expect(view.reflections, hasLength(1));
      expect(view.practices, hasLength(1));
      expect(view.practices.single.title, 'Own entry');
      final hc = HistoryController(history, DateTime.now, renaming: history);
      addTearDown(hc.dispose);
      await Future<void>.delayed(Duration.zero);
      final event = hc
          .events(view)
          .singleWhere((e) => e.type == HistoryEventType.practice);
      await hc.renameEvent(event, '   ');
      await db.customStatement(
        "UPDATE practice_cards SET title='Renamed definition',card_text='New content' WHERE id=10",
      );
      view = (await history.watch().first).single;
      expect(view.practices.single.title, isNull);
      expect(view.practices.single.cardTitle, 'Original');
      expect(view.practices.single.cardText, 'First card');
      final deletion = HistoryDeletionRepository(
        db,
        resolveDueMemoriesForPeriod: (_) async {},
        deleteDiscussedForPeriod: (_) async {},
      );
      await deletion.deleteEvent(event);
      expect((await history.watch().first).single.reflections, hasLength(1));
      await controller.close();
    },
  );
  test(
    'all skipped has no events; mood-only has exactly a reflection',
    () async {
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      expect(await controller.finish(), isTrue);
      var view = (await HistoryRepository(db).watch().first).single;
      expect(view.reflections, isEmpty);
      expect(view.practices, isEmpty);
      controller.update(controller.entry!.copyWith(mood: 4));
      expect(await controller.finish(), isTrue);
      view = (await HistoryRepository(db).watch().first).single;
      expect(view.reflections, hasLength(1));
      expect(view.practices, isEmpty);
      await controller.close();
    },
  );

  test(
    'publish failure rolls back both outputs and retry keeps stable practice ID',
    () async {
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      controller.update(controller.entry!.copyWith(text: 'Daily'));
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'applied',
          note: 'Situation',
        ),
      );
      expect(await controller.flush(), isTrue);
      final id = (await db.select(db.practiceEntries).getSingle()).id;
      await db.customStatement(
        "CREATE TRIGGER reject_practice_publish BEFORE UPDATE OF completed ON practice_entries BEGIN SELECT RAISE(ABORT,'synthetic publication failure'); END",
      );
      expect(await controller.finish(), isFalse);
      var view = (await HistoryRepository(db).watch().first).single;
      expect(view.reflections, isEmpty);
      expect(view.practices, isEmpty);
      await db.customStatement('DROP TRIGGER reject_practice_publish');
      expect(await controller.finish(), isTrue);
      view = (await HistoryRepository(db).watch().first).single;
      expect(view.reflections, hasLength(1));
      expect(view.practices.single.id, id);
      await controller.close();
    },
  );

  test(
    'historical practice edits exact own ID without changing answer or snapshot',
    () async {
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'applied',
          note: 'Original situation',
        ),
      );
      expect(await controller.finish(), isTrue);
      final original = (await db.select(db.practiceEntries).getSingle());
      final editor = PracticeEntryController(store.practiceEntries);
      addTearDown(editor.dispose);
      await editor.openById(original.id);
      editor.update(
        editor.entry!.copyWith(
          note: 'Revised situation',
          title: 'Own title',
          answer: 'not_applied',
        ),
      );
      expect(await editor.save(), isTrue);
      final edited = await store.practiceEntries.openById(original.id);
      expect(edited.id, original.id);
      expect(edited.date, DateTime.parse(original.localDate));
      expect(edited.answer, 'applied');
      expect(edited.cardText, 'First card');
      expect(edited.title, 'Own title');
      expect(edited.note, 'Revised situation');
      editor.update(edited.copyWith(title: '  '));
      expect(await editor.flush(), isTrue);
      expect((await store.practiceEntries.openById(original.id)).title, isNull);
      expect(await db.select(db.dailyReflections).get(), hasLength(1));
      await editor.close();
      await controller.close();
    },
  );

  test(
    'negative history keeps no positive text while positive wizard draft survives reopen',
    () async {
      var controller = ReflectionController(store);
      await controller.open(period, DateTime.now());
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'applied',
          note: 'Private positive draft',
        ),
      );
      expect(await controller.flush(), isTrue);
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(observation: 'not_applied'),
      );
      expect(await controller.finish(), isTrue);
      final negative = (await HistoryRepository(
        db,
      ).watch().first).single.practices.single;
      expect(negative.answer, 'not_applied');
      expect(negative.note, isEmpty);
      final id = negative.id;
      await controller.close();
      controller.dispose();
      controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period, DateTime.now());
      expect(controller.practiceAnswer!.note, 'Private positive draft');
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(observation: 'applied'),
      );
      expect(await controller.finish(), isTrue);
      final applied = (await HistoryRepository(
        db,
      ).watch().first).single.practices.single;
      expect(applied.id, id);
      expect(applied.answer, 'applied');
      expect(applied.note, 'Private positive draft');
      await controller.close();
    },
  );

  test(
    'historical wizard reads its original saved source without consulting today card',
    () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final day =
          '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      await db.customStatement(
        "INSERT INTO daily_reflections(id,period_id,local_date,practice_selected_card_id) VALUES(81,?,?,11)",
        [period, day],
      );
      await db.customStatement(
        "INSERT INTO practice_entries(id,period_id,local_date,card_id,card_title,card_text,answer,note,completed) VALUES(82,?,?,11,'Original saved name','Original saved content','attempted','Historical note',1)",
        [period, day],
      );
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.openById(81);
      expect(controller.practiceView!.live, isFalse);
      expect(controller.practiceView!.cards, isEmpty);
      expect(controller.practiceAnswer!.cardId, 11);
      expect(controller.practiceAnswer!.snapshotTitle, 'Original saved name');
      expect(controller.practiceAnswer!.cardText, 'Original saved content');
      expect(controller.practiceAnswer!.observation, 'attempted');
      expect(controller.practiceAnswer!.entryId, 82);
      await controller.close();
    },
  );
  for (final throughHistory in [false, true]) {
    test(
      'practice deletion scrubs only its private draft cache (history=$throughHistory)',
      () async {
        var controller = ReflectionController(store);
        await controller.open(period, DateTime.now());
        controller.update(
          controller.entry!.copyWith(
            mood: 3,
            text: 'Independent daily writing',
          ),
        );
        controller.updatePractice(
          controller.practiceAnswer!.copyWith(
            observation: 'applied',
            note: 'Delete this private practice text',
          ),
        );
        expect(await controller.finish(), isTrue);
        final id = (await db.select(db.practiceEntries).getSingle()).id;
        final reflectionId = controller.entry!.id;
        await controller.close();
        controller.dispose();
        if (throughHistory) {
          final deletion = HistoryDeletionRepository(
            db,
            resolveDueMemoriesForPeriod: (_) async {},
            deleteDiscussedForPeriod: (_) async {},
          );
          await deletion.deleteEvent(
            HistoryEvent(
              HistoryEventType.practice,
              DateTime.now(),
              '',
              practiceEntryId: id,
            ),
          );
        } else {
          await store.practiceEntries.delete(id);
        }
        expect(await db.select(db.reflectionPracticeAnswers).get(), isEmpty);
        final reflection = await store.openById(reflectionId);
        expect(reflection.text, 'Independent daily writing');
        expect(reflection.mood, 3);
        controller = ReflectionController(store);
        addTearDown(controller.dispose);
        await controller.open(period, DateTime.now());
        expect(controller.practiceAnswer!.observation, isNull);
        expect(controller.practiceAnswer!.note, isEmpty);
        expect(await controller.finish(), isTrue);
        final history = (await HistoryRepository(db).watch().first).single;
        expect(history.practices, isEmpty);
        expect(history.reflections, hasLength(1));
        await controller.close();
      },
    );
  }
}
