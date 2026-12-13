import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

void main() {
  test('a mai piszkozat megkapja a később aktivált gyakorlatot', () async {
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
    expect(reopened.snapshot?.title, 'Aktív');
    expect(reopened.snapshot?.text, 'Valódi gyakorlat');
    expect(
      (await HistoryRepository(db).watch().first).single.reflections,
      isEmpty,
    );

    final card = (await practice.watch().first).single;
    await practice.saveChanges(card.id, const PracticeContent(text: 'Átírt'));
    final refreshed = await reflection.open(period.id, today);
    expect(refreshed.snapshot?.text, 'Átírt');
    await reflection.saveDraft(refreshed.copyWith(observation: 'attempted'));
    await practice.saveChanges(
      card.id,
      const PracticeContent(text: 'Másodszor átírt'),
    );
    expect((await reflection.open(period.id, today)).snapshot?.text, 'Átírt');
  });

  test('korábbi vagy befejezett reflexió nem kap utólag gyakorlatot', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final period = await RecoveryRepository(db).initialize(yesterday, today);
    final practice = PracticeRepository(db);
    final reflection = ReflectionRepository(db, practice);
    await reflection.open(period.id, yesterday);
    final completed = await reflection.open(period.id, today);
    await reflection.finish(completed.copyWith(mood: 2));
    await practice.add(const PracticeContent(text: 'Aktív'), activate: true);
    expect((await reflection.open(period.id, yesterday)).snapshot, isNull);
    expect((await reflection.open(period.id, today)).snapshot, isNull);
  });

  test('lezárt időszak mai piszkozata sem módosul utólag', () async {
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
    await recovery.restart(period.id, now);
    await practice.add(const PracticeContent(text: 'Aktív'), activate: true);
    final reopened = await reflection.open(period.id, today);
    expect(reopened.snapshot, isNull);
    expect(reopened.text, 'Korábbi időszak');
  });
}
