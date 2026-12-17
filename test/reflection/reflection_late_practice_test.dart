import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

void main() {
  test(
    'a mai piszkozat élő nézetben mutatja a később aktivált gyakorlatot',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final period = await RecoveryRepository(db).initialize(today, today);
      final practice = PracticeRepository(db);
      final reflection = ReflectionRepository(db, practice);
      final draft = await reflection.open(period.id, today);
      expect(draft.snapshot, isNull);
      await reflection.saveDraft(draft.copyWith(mood: 3, text: 'Piszkozat'));
      await practice.add(
        const PracticeContent(title: 'Aktív', text: 'Valódi gyakorlat'),
        activate: true,
      );

      final reopened = await reflection.open(period.id, today);
      expect(reopened.id, draft.id);
      expect(reopened.date, today);
      expect(reopened.mood, 3);
      expect(reopened.text, 'Piszkozat');
      expect(reopened.completed, isFalse);
      expect(reopened.snapshot, isNull);
      final live = await reflection.loadPractice(draft.id);
      expect(live.live, isTrue);
      expect(live.activeCard?.title, 'Aktív');
      expect(live.activeCard?.text, 'Valódi gyakorlat');
      expect(
        (await HistoryRepository(db).watch().first).single.reflections,
        isEmpty,
      );

      final card = (await practice.watch().first).single;
      await practice.saveChanges(card.id, const PracticeContent(text: 'Átírt'));
      final refreshed = await reflection.open(period.id, today);
      expect(refreshed.snapshot, isNull);
      expect(
        (await reflection.loadPractice(draft.id)).activeCard?.text,
        'Átírt',
      );
      final controller = ReflectionController(reflection);
      await controller.openById(draft.id);
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(observation: 'attempted'),
      );
      await controller.idle;
      await practice.saveChanges(
        card.id,
        const PracticeContent(text: 'Másodszor átírt'),
      );
      final afterEdit = await reflection.loadPractice(draft.id);
      expect(afterEdit.activeCard?.text, 'Másodszor átírt');
      expect(afterEdit.answers.single.cardId, card.id);
      expect(afterEdit.answers.single.cardText, 'Átírt');
      expect(afterEdit.answers.single.observation, 'attempted');
      expect((await reflection.open(period.id, today)).snapshot, isNull);
      await controller.close();
      controller.dispose();
    },
  );

  test(
    'a korábbi sor változatlan, a befejezett mai élő nézete mutatja az aktívat',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final period = await RecoveryRepository(db).initialize(yesterday, today);
      final practice = PracticeRepository(db);
      final reflection = ReflectionRepository(db, practice);
      final previous = await reflection.open(period.id, yesterday);
      final completed = await reflection.open(period.id, today);
      await reflection.finish(completed.copyWith(mood: 2));
      await practice.add(const PracticeContent(text: 'Aktív'), activate: true);
      expect((await reflection.open(period.id, yesterday)).snapshot, isNull);
      expect((await reflection.open(period.id, today)).snapshot, isNull);
      final historical = await reflection.loadPractice(previous.id);
      expect(historical.live, isFalse);
      expect(historical.activeCard, isNull);
      final live = await reflection.loadPractice(completed.id);
      expect(live.live, isTrue);
      expect(live.activeCard?.text, 'Aktív');
      expect((await reflection.openById(completed.id)).completed, isTrue);
    },
  );

  test('új időszak mellett az eredeti napi piszkozat folytatódik', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final recovery = RecoveryRepository(db);
    final period = await recovery.initialize(today, today);
    final practice = PracticeRepository(db);
    final reflection = ReflectionRepository(db, practice);
    final draft = await reflection.open(period.id, today);
    await reflection.saveDraft(draft.copyWith(text: 'Korábbi időszak'));
    final active = await recovery.restart(period.id, now);
    await practice.add(const PracticeContent(text: 'Aktív'), activate: true);
    final reopened = await reflection.open(active.id, today);
    expect(reopened.id, draft.id);
    expect(reopened.periodId, period.id);
    expect(reopened.snapshot, isNull);
    expect(reopened.text, 'Korábbi időszak');
    final continued = await reflection.loadPractice(draft.id);
    expect(continued.live, isTrue);
    expect(continued.activeCard?.text, 'Aktív');
    expect(await db.select(db.dailyReflections).get(), hasLength(1));
    expect(
      (await (db.select(
        db.recoveryPeriods,
      )..where((p) => p.id.equals(period.id))).getSingle()).closedAtUtc,
      DateTime.fromMillisecondsSinceEpoch(
        now.millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: true,
      ),
    );
  });
}
