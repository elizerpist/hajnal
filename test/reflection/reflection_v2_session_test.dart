import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';

void main() {
  test(
    'direct steps preserve stored session; only explicit finish adds history',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final period = await RecoveryRepository(
        db,
      ).initialize(DateTime(2026, 1, 1), DateTime(2026, 1, 2));
      final practice = PracticeRepository(db);
      await practice.add(
        const PracticeContent(text: 'Gyakorlat'),
        activate: true,
      );
      final store = ReflectionRepository(db, practice);
      final controller = ReflectionController(store);
      addTearDown(controller.dispose);
      await controller.open(period.id, DateTime(2026, 1, 2));
      final id = controller.entry!.id;
      final voices = VoiceRepository(db, store.afterVoiceDeletion);
      final owner = VoiceOwner.reflection(id);
      await voices.createPendingFor('a' * 32, owner, DateTime.utc(2026));
      await voices.confirmStarted('a' * 32);
      await voices.markReady(
        'a' * 32,
        const VoiceMedia(Duration(seconds: 24), 512),
      );
      final memos = await db.select(db.voiceMemos).get();
      final rewards = await db.select(db.waterRewards).get();
      final inventory = await db.select(db.waterInventory).get();
      const document =
          '[{"insert":"Piszkozat","attributes":{"bold":true}},{"insert":"\\n"}]';
      const noteDocument = '[{"insert":"Megőrzött megjegyzés\\n"}]';
      controller.update(
        controller.entry!.copyWith(
          mood: 5,
          text: 'Piszkozat',
          textDocument: document,
          observation: 'attempted',
          note: 'Megőrzött megjegyzés',
          noteDocument: noteDocument,
        ),
      );
      for (final step in [2, 1, 0, 2]) {
        expect(await controller.navigateTo(step), isTrue);
        expect(
          (await HistoryRepository(db).watch().first).single.reflections,
          isEmpty,
        );
      }
      final reopened = await store.openById(id);
      expect(reopened.date, DateTime(2026, 1, 2));
      expect(reopened.completed, isFalse);
      expect(reopened.mood, 5);
      expect(reopened.text, 'Piszkozat');
      expect(reopened.textDocument, document);
      expect(reopened.snapshot!.text, 'Gyakorlat');
      expect(reopened.observation, 'attempted');
      expect(reopened.note, 'Megőrzött megjegyzés');
      expect(reopened.noteDocument, noteDocument);
      expect(await db.select(db.voiceMemos).get(), memos);
      expect(await controller.finish(), isTrue);
      final complete = await store.openById(id);
      expect(complete.completed, isTrue);
      await store.finish(complete);
      final history = (await HistoryRepository(
        db,
      ).watch().first).single.reflections;
      expect(history, hasLength(1));
      expect(history.single.id, id);
      expect(await db.select(db.voiceMemos).get(), memos);
      expect(await db.select(db.waterRewards).get(), rewards);
      expect(await db.select(db.waterInventory).get(), inventory);
    },
  );
}
