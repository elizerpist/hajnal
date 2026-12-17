import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

class FailingPractice implements PracticeStore {
  int reads = 0;
  @override
  Stream<List<PracticeCard>> watch() {
    reads++;
    return Stream.error(StateError('synthetic read failure'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'live today read works for completed null snapshot without any row write',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final period = await RecoveryRepository(db).initialize(now, now);
      final practice = PracticeRepository(db);
      final store = ReflectionRepository(db, practice);
      final entry = await store.open(period.id, now);
      await store.finish(entry.copyWith(text: 'Already completed'));
      await practice.add(
        const PracticeContent(title: 'Real active', text: 'Practice question'),
        activate: true,
      );
      final card = (await practice.watch().first).single;
      final before =
          (await db.customSelect('SELECT * FROM daily_reflections').get())
              .single
              .data;
      final view = await store.loadPractice(entry.id);
      expect(view.live, isTrue);
      expect(view.activeCard!.id, card.id);
      expect(view.activeCard!.text, 'Practice question');
      final byId = await store.openById(entry.id);
      expect((await store.loadPractice(byId.id)).activeCard!.id, card.id);
      expect(
        (await db.customSelect('SELECT * FROM daily_reflections').get())
            .single
            .data,
        before,
      );
      expect(before['practice_snapshot'], isNull);
      expect(before['completed'], 1);
    },
  );

  test(
    'yesterday is historical; the same daily owner stays live after period close',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final period = await RecoveryRepository(
        db,
      ).initialize(now.subtract(const Duration(days: 3)), now);
      final real = ReflectionRepository(db, PracticeRepository(db));
      final yesterday = await real.open(
        period.id,
        now.subtract(const Duration(days: 1)),
      );
      final today = await real.open(period.id, now);
      expect((await real.loadPractice(today.id)).activeCard, isNull);
      final failed = FailingPractice();
      final store = ReflectionRepository(db, failed);
      expect((await store.loadPractice(yesterday.id)).live, isFalse);
      expect(failed.reads, 0);
      await expectLater(
        store.loadPractice(today.id),
        throwsA(isA<StateError>()),
      );
      expect(failed.reads, 1);
      await (db.update(db.recoveryPeriods)
            ..where((p) => p.id.equals(period.id)))
          .write(RecoveryPeriodsCompanion(closedAtUtc: Value(now.toUtc())));
      await expectLater(
        store.loadPractice(today.id),
        throwsA(isA<StateError>()),
      );
      expect(failed.reads, 2);
      expect((await store.openById(today.id)).periodId, period.id);
    },
  );
}
