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
      'a mai ${answered ? 'megválaszolt' : 'még megválaszolatlan'} snapshot ${answered ? 'nem változik' : 'követi az új aktív gyakorlatot'}',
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
        await practice.add(
          const PracticeContent(
            title: 'Új aktív',
            text: 'Új gyakorlat szövege',
          ),
          activate: true,
        );
        final reloaded = await reflection.openById(draft.id);
        expect(reloaded.snapshot?.title, answered ? 'Eredeti' : 'Új aktív');
        expect(
          reloaded.snapshot?.text,
          answered ? 'Eredeti szöveg' : 'Új gyakorlat szövege',
        );
        expect(reloaded.observation, answered ? 'attempted' : null);
        expect(reloaded.text, 'Piszkozat');
        expect(reloaded.completed, isFalse);
      },
    );
  }

  for (final answered in [false, true]) {
    test(
      'aktív kártya eltűnése ${answered ? 'megtartja a választ' : 'üres gyakorlati állapotot ad'}',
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
        final card = (await practice.watch().first).single;
        await practice.remove(card.id);
        final reloaded = await reflection.openById(draft.id);
        expect(reloaded.snapshot?.text, answered ? 'Eredeti szöveg' : null);
        expect(
          reloaded.note,
          answered ? 'A gyakorlathoz fűzött megjegyzés' : '',
        );
      },
    );
  }
}
