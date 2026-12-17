import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_repository.dart';

void main() {
  test(
    'closed period exact ID name survives closing and reopening SQLite',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-period-name-',
      );
      final file = File('${directory.path}/history.sqlite');
      var db = HajnalDatabase(NativeDatabase(file));
      try {
        await db.customStatement(
          "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(8,'2026-01-01',1,2),(9,'2026-01-02',3,NULL)",
        );
        await HistoryRepository(db).renamePeriod(8, '  A korábbi fejezetem  ');
        await db.close();
        db = HajnalDatabase(NativeDatabase(file));
        final periods = await HistoryRepository(db).watch().first;
        expect(
          periods.firstWhere((period) => period.id == 8).name,
          'A korábbi fejezetem',
        );
        expect(periods.firstWhere((period) => period.id == 8).active, isFalse);
        expect(periods.firstWhere((period) => period.id == 9).name, isNull);
      } finally {
        await db.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'period name watches exact active/closed IDs and clears without changing selection',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.customStatement(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc,closed_at_utc) VALUES(8,'2026-01-01',1,2),(9,'2026-01-02',3,NULL)",
      );
      final store = HistoryRepository(db);
      final controller = HistoryController(
        store,
        DateTime.now,
        periodRenaming: store,
      );
      addTearDown(controller.dispose);
      final loaded = Completer<void>();
      controller.addListener(() {
        if (!controller.loading && !loaded.isCompleted) loaded.complete();
      });
      final changes = StreamIterator(store.watch());
      addTearDown(changes.cancel);
      await changes.moveNext();
      await loaded.future;
      final original = changes.current.first;
      expect(original.name, isNull);
      controller.select(8);
      controller.toggleFilter(HistoryEventType.practice);
      final renamed = changes.moveNext();
      await controller.renamePeriod(8, '  Saját időszak  ');
      await renamed;
      expect(changes.current.first.name, 'Saját időszak');
      expect(changes.current.last.name, isNull);
      expect(changes.current.first.start, original.start);
      expect(changes.current.first.closedAt, original.closedAt);
      expect(controller.selectedId, 8);
      expect(controller.filter, HistoryEventType.practice);
      final active = changes.moveNext();
      await controller.renamePeriod(9, 'Aktív név');
      await active;
      expect(changes.current.last.name, 'Aktív név');
      final cleared = changes.moveNext();
      await controller.renamePeriod(8, ' \n ');
      await cleared;
      expect(changes.current.first.name, isNull);
      await expectLater(
        controller.renamePeriod(1234, 'Hiányzó'),
        throwsStateError,
      );
    },
  );

  test(
    'panic history uses its frozen local day rather than converting UTC again',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.customStatement(
        "INSERT INTO recovery_periods(id,start_local_date,created_at_utc) VALUES(8,'2026-01-01',1)",
      );
      final instant =
          DateTime.utc(2026, 1, 2, 23, 45).millisecondsSinceEpoch ~/ 1000;
      await db.customStatement(
        "INSERT INTO survival_notes(id,body,created_at_utc,period_id,local_date) VALUES(91,'Frozen day',?,8,'2026-01-03')",
        [instant],
      );
      final store = HistoryRepository(db);
      final controller = HistoryController(store, DateTime.now);
      addTearDown(controller.dispose);
      final loaded = Completer<void>();
      controller.addListener(() {
        if (!controller.loading && !loaded.isCompleted) loaded.complete();
      });
      await loaded.future;
      final period = controller.periods.single;
      expect(period.notes.single.createdAt, DateTime.utc(2026, 1, 2, 23, 45));
      expect(period.notes.single.localDate, DateTime(2026, 1, 3));
      final event = controller
          .events(period)
          .singleWhere((event) => event.noteId == 91);
      expect(event.date, DateTime(2026, 1, 3));
    },
  );
}
