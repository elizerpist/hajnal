import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

void main() {
  for (final answered in [false, true]) {
    test(
      'a mai ${answered ? 'megválaszolt' : 'még megválaszolatlan'} legacy snapshot megmarad az élő gyakorlat mellett',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final now = DateTime.now();
        final period = await RecoveryRepository(db).initialize(now, now);
        final practice = PracticeRepository(db);
        final reflection = ReflectionRepository(db, practice);
        await practice.add(
          const PracticeContent(title: 'Eredeti', text: 'Eredeti szöveg'),
          activate: true,
        );
        final draft = await reflection.open(period.id, now);
        await reflection.saveDraft(
          draft.copyWith(
            text: 'Piszkozat',
            observation: answered ? 'attempted' : null,
          ),
        );
        // A v21 row had no provable card ID; keep that snapshot as legacy.
        await (db.update(
          db.dailyReflections,
        )..where((row) => row.id.equals(draft.id))).write(
          const DailyReflectionsCompanion(
            practiceSnapshot: Value(
              '{"title":"Eredeti","text":"Eredeti szöveg"}',
            ),
          ),
        );
        final before = (await db.select(db.dailyReflections).getSingle())
            .toJson();
        await practice.add(
          const PracticeContent(
            title: 'Új aktív',
            text: 'Új gyakorlat szövege',
          ),
          activate: true,
        );
        final reloaded = await reflection.openById(draft.id);
        final view = await reflection.loadPractice(draft.id);
        expect(reloaded.snapshot?.title, 'Eredeti');
        expect(reloaded.snapshot?.text, 'Eredeti szöveg');
        expect(view.live, isTrue);
        expect(view.activeCard?.title, 'Új aktív');
        expect(view.activeCard?.text, 'Új gyakorlat szövege');
        expect(view.answers, isEmpty);
        expect(reloaded.observation, answered ? 'attempted' : null);
        expect(reloaded.text, 'Piszkozat');
        expect(reloaded.completed, isFalse);
        expect(
          (await db.select(db.dailyReflections).getSingle()).toJson(),
          before,
        );
      },
    );
  }

  for (final answered in [false, true]) {
    test(
      'aktív kártya eltűnése üres élő nézetet ad és megtartja a ${answered ? 'megválaszolt' : 'válaszolatlan'} legacy állapotot',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final now = DateTime.now();
        final period = await RecoveryRepository(db).initialize(now, now);
        final practice = PracticeRepository(db);
        final reflection = ReflectionRepository(db, practice);
        await practice.add(
          const PracticeContent(title: 'Eredeti', text: 'Eredeti szöveg'),
          activate: true,
        );
        final draft = await reflection.open(period.id, now);
        await reflection.saveDraft(
          draft.copyWith(
            note: answered ? 'A gyakorlathoz fűzött megjegyzés' : '',
          ),
        );
        await (db.update(
          db.dailyReflections,
        )..where((row) => row.id.equals(draft.id))).write(
          const DailyReflectionsCompanion(
            practiceSnapshot: Value(
              '{"title":"Eredeti","text":"Eredeti szöveg"}',
            ),
          ),
        );
        final before = (await db.select(db.dailyReflections).getSingle())
            .toJson();
        final card = (await practice.watch().first).single;
        await practice.remove(card.id);
        final reloaded = await reflection.openById(draft.id);
        final view = await reflection.loadPractice(draft.id);
        expect(reloaded.snapshot?.title, 'Eredeti');
        expect(reloaded.snapshot?.text, 'Eredeti szöveg');
        expect(view.live, isTrue);
        expect(view.activeCard, isNull);
        expect(view.answers, isEmpty);
        expect(
          reloaded.note,
          answered ? 'A gyakorlathoz fűzött megjegyzés' : '',
        );
        expect(
          (await db.select(db.dailyReflections).getSingle()).toJson(),
          before,
        );
      },
    );
  }
}
