import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/practice_entry_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

class _ReflectionStore extends MemoryReflection {
  int finishes = 0, writingSaves = 0;
  @override
  Future<void> finish(ReflectionEntry value) async {
    finishes++;
    await super.finish(value);
  }

  @override
  Future<void> saveWriting(ReflectionEntry value) async {
    writingSaves++;
    await super.saveWriting(value);
  }
}

class _EntryStore implements PracticeEntryStore {
  PracticeEntry entry = PracticeEntry(
    id: 81,
    periodId: 7,
    date: DateTime(2026, 12, 14),
    cardId: 3,
    snapshotTitle: 'Régi kártyacím',
    cardText: 'Régi kártyaszöveg',
    answer: 'applied',
    note: 'Eredeti válasz',
    completed: true,
  );
  int saves = 0;
  @override
  Future<PracticeEntry> openById(int id) async => entry;
  @override
  Future<void> saveDraft(PracticeEntry value) async => entry = value;
  @override
  Future<void> save(PracticeEntry value) async {
    saves++;
    entry = value;
  }

  @override
  Future<void> rename(int id, String title) async => throw UnimplementedError();
  @override
  Future<void> delete(int id) async => throw UnimplementedError();
}

void main() {
  test(
    'wizard rejects blank applied finish but retains draft and writing-only exit',
    () async {
      final store = _ReflectionStore()
        ..useActive(const PracticeSnapshot(title: 'Cím', text: 'Gyakorlat'));
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      final id = controller.entry!.id;
      controller.update(controller.entry!.copyWith(text: 'Napi saját írás'));
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'applied',
          note: ' \n ',
        ),
      );
      expect(controller.practiceCompletionAllowed, isFalse);
      expect(await controller.finish(), isFalse);
      expect(controller.error, isA<PracticeAnswerRequired>());
      expect(controller.practiceError, isA<PracticeAnswerRequired>());
      expect(store.finishes, 0);
      expect(controller.entry!.id, id);
      expect(await controller.flush(), isTrue);
      expect(store.answers.values.single.note, ' \n ');
      expect(await controller.saveWriting(), isTrue);
      expect(store.finishes, 0);
      expect(store.writingSaves, 1);
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          note: ' Sikerült szünetet tartanom. ',
        ),
      );
      expect(controller.practiceCompletionAllowed, isTrue);
      expect(controller.practiceError, isNull);
      expect(await controller.finish(), isTrue);
      expect(store.finishes, 1);
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );

  test(
    'switching away from applied permits finish while preserving positive draft',
    () async {
      final store = _ReflectionStore()
        ..useActive(const PracticeSnapshot(text: 'Gyakorlat'));
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(observation: 'applied', note: ''),
      );
      expect(await controller.finish(), isFalse);
      controller.updatePractice(
        controller.practiceAnswer!.copyWith(
          observation: 'not_applied',
          note: 'Privát pozitív piszkozat',
        ),
      );
      expect(controller.practiceCompletionAllowed, isTrue);
      expect(controller.practiceError, isNull);
      expect(await controller.finish(), isTrue);
      expect(store.finishes, 1);
      expect(store.answers.values.single.note, 'Privát pozitív piszkozat');
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );

  test(
    'historical practice save rejects blank without retargeting its owner',
    () async {
      final store = _EntryStore();
      final original = store.entry;
      final controller = PracticeEntryController(store);
      await controller.openById(original.id);
      controller.update(controller.entry!.copyWith(note: '\n\t '));
      expect(await controller.save(), isFalse);
      expect(controller.error, isA<PracticeAnswerRequired>());
      expect(store.saves, 0);
      expect(controller.entry!.id, original.id);
      expect(controller.entry!.periodId, original.periodId);
      expect(controller.entry!.date, original.date);
      expect(await controller.flush(), isTrue);
      controller.update(controller.entry!.copyWith(note: 'Javított válasz'));
      expect(await controller.save(), isTrue);
      expect(store.saves, 1);
      expect(store.entry.id, original.id);
      expect(store.entry.cardId, original.cardId);
      expect(store.entry.cardText, original.cardText);
      expect(store.entry.snapshotTitle, original.snapshotTitle);
      await controller.close();
      controller.dispose();
    },
  );
}
