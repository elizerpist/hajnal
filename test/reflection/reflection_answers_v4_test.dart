import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';

void main() {
  test(
    'A/B keep bound answers across SQLite reopen, deletion and history',
    () async {
      final dir = await Directory.systemTemp.createTemp('v4-answers-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/test.sqlite');
      var db = HajnalDatabase(NativeDatabase(file));
      final firstDb = db;
      addTearDown(firstDb.close);
      final now = DateTime.now();
      final period = await RecoveryRepository(
        db,
      ).initialize(now.subtract(const Duration(days: 2)), now);
      var cards = PracticeRepository(db);
      var repo = ReflectionRepository(db, cards);
      final yesterday = await repo.open(
        period.id,
        now.subtract(const Duration(days: 1)),
      );
      await repo.finish(yesterday.copyWith(text: 'Yesterday'));
      final yesterdayBefore =
          (await db.customSelect('SELECT * FROM daily_reflections').get())
              .where((r) => r.data['id'] == yesterday.id);
      // Capture the complete old row rather than comparing just the displayed text.
      final oldRow = Map<String, Object?>.from(yesterdayBefore.single.data);
      await cards.add(
        const PracticeContent(title: 'Same title', text: 'Same text'),
        activate: true,
      );
      final a = (await cards.watch().first).single;
      final controller = ReflectionController(repo);
      addTearDown(controller.dispose);
      await controller.open(period.id, now);
      await controller.navigateTo(2);
      expect(controller.practiceAnswer!.cardId, a.id);
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'attempted',
          note: 'Answer A',
        ),
      );
      // Activate B before A's delayed write; saving must retain the captured A id.
      await cards.add(
        const PracticeContent(title: 'Same title', text: 'Same text'),
        activate: true,
      );
      final b = (await cards.watch().first).singleWhere(
        (c) => c.status == 'active',
      );
      await controller.navigateTo(1);
      await controller.navigateTo(2);
      expect(controller.practiceAnswer!.cardId, a.id);
      expect(controller.practiceAnswer!.note, 'Answer A');
      expect(await controller.selectPractice(b), isTrue);
      expect(controller.practiceAnswer!.cardId, b.id);
      expect(controller.practiceAnswer!.observation, isNull);
      expect(controller.practiceView!.answers.single.note, 'Answer A');
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'remembered',
          note: 'Answer B',
        ),
      );
      expect(await controller.finish(), isTrue);
      final id = controller.entry!.id;
      await controller.close();
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      addTearDown(db.close);
      cards = PracticeRepository(db);
      repo = ReflectionRepository(db, cards);
      final reopened = ReflectionController(repo);
      addTearDown(reopened.dispose);
      await reopened.openById(id);
      await reopened.navigateTo(2);
      expect(reopened.practiceView!.answers.map((a) => a.note), [
        'Answer A',
        'Answer B',
      ]);
      expect(reopened.practiceAnswer!.note, 'Answer B');
      await cards.activate(a.id);
      await reopened.navigateTo(1);
      await reopened.navigateTo(2);
      expect(reopened.practiceAnswer!.note, 'Answer B');
      expect(await reopened.selectPractice(a), isFalse);
      expect(reopened.practiceError, isA<StateError>());
      expect(reopened.practiceAnswer!.note, 'Answer B');
      expect(
        reopened.practiceView!.answers
            .singleWhere((value) => value.cardId == a.id)
            .note,
        'Answer A',
      );
      await cards.remove(a.id);
      expect((await repo.loadPractice(id)).answers, hasLength(2));
      expect(await repo.afterVoiceDeletion(id), isFalse);
      final history = (await HistoryRepository(db).watch().first).single;
      expect(history.reflections, hasLength(1));
      expect(history.reflections.single.text, 'Yesterday');
      expect(history.practices, hasLength(1));
      expect(history.practices.single.answer, 'remembered');
      expect(history.practices.single.note, 'Answer B');
      expect(
        (await db.customSelect('SELECT * FROM daily_reflections').get())
            .singleWhere((r) => r.data['id'] == yesterday.id)
            .data,
        oldRow,
      );
      // The global daily owner remains in its original closed period.
      await (db.update(db.recoveryPeriods)
            ..where((p) => p.id.equals(period.id)))
          .write(RecoveryPeriodsCompanion(closedAtUtc: Value(now.toUtc())));
      expect((await repo.loadPractice(id)).live, isTrue);
      await repo.savePracticeAnswer(id, reopened.practiceAnswer!);
      final published = (await db.select(db.practiceEntries).get())
          .where((entry) => entry.completed)
          .single;
      expect(published.cardId, b.id);
      expect(published.periodId, period.id);
      expect(published.note, 'Answer B');
      await reopened.close();
    },
  );

  test(
    'unknown-ID legacy is never inferred or duplicated into stable answers',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final period = await RecoveryRepository(db).initialize(now, now);
      final cards = PracticeRepository(db);
      await cards.add(
        const PracticeContent(title: 'Legacy', text: 'Same text'),
        activate: true,
      );
      final repo = ReflectionRepository(db, cards);
      final entry = await repo.open(period.id, now);
      await (db.update(
        db.dailyReflections,
      )..where((r) => r.id.equals(entry.id))).write(
        const DailyReflectionsCompanion(
          practiceSnapshot: Value('{"title":"Legacy","text":"Same text"}'),
          observation: Value('attempted'),
          note: Value('Old answer'),
        ),
      );
      final before = (await db.select(db.dailyReflections).getSingle())
          .toJson();
      final view = await repo.loadPractice(entry.id);
      expect(view.activeCard, isNotNull);
      expect(view.answers, isEmpty);
      expect((await repo.openById(entry.id)).note, 'Old answer');
      expect(
        (await db.select(db.dailyReflections).getSingle()).toJson(),
        before,
      );
    },
  );
}
