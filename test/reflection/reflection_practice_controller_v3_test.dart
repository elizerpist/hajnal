import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

class FailingPracticeReflection extends MemoryReflection {
  bool failing = false;
  @override
  Future<ReflectionPracticeView> loadPractice(int reflectionId) async {
    if (failing) throw StateError('gyakorlat olvasási hiba');
    return const ReflectionPracticeView(live: true);
  }
}

class DelayedPracticeReflection extends MemoryReflection {
  bool delay = false;
  final pending = Completer<ReflectionPracticeView>();
  @override
  Future<ReflectionPracticeView> loadPractice(int reflectionId) => delay
      ? pending.future
      : Future.value(const ReflectionPracticeView(live: true));
}

void main() {
  test(
    'betöltési hiba a gyakorlatoldalon külön újrapróbálható állapot',
    () async {
      final store = FailingPracticeReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      store.failing = true;
      expect(await controller.navigateTo(1), isTrue);
      expect(await controller.navigateTo(2), isTrue);
      expect(controller.step, 2);
      expect(controller.practiceError, isA<StateError>());
      expect(controller.error, isNull);
      store.failing = false;
      await controller.reloadPractice();
      expect(controller.step, 2);
      expect(controller.practiceError, isNull);
      expect(controller.practiceView!.live, isTrue);
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );

  test(
    'a frissítés alatt beírt szöveg és az élő gyakorlat együtt megmarad snapshotírás nélkül',
    () async {
      final store = DelayedPracticeReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      store.delay = true;
      final change = controller.navigateTo(2);
      await Future<void>.delayed(Duration.zero);
      controller.update(controller.entry!.copyWith(text: 'Friss gépelés'));
      store.pending.complete(
        ReflectionPracticeView(
          live: true,
          activeCard: PracticeCard(
            id: 7,
            text: 'Friss gyakorlat',
            status: 'active',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        ),
      );
      expect(await change, isTrue);
      expect(controller.entry!.text, 'Friss gépelés');
      expect(controller.entry!.snapshot, isNull);
      expect(controller.practiceView!.activeCard?.text, 'Friss gyakorlat');
      expect(controller.practiceAnswer!.cardId, 7);
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );

  testWidgets(
    'a sikertelen gyakorlatbetöltés magyarázata megjelenik az oldalon',
    (tester) async {
      final store = FailingPracticeReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      store.failing = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: controller),
        ),
      );
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mentés és tovább'));
      await tester.pumpAndSettle();
      expect(controller.step, 2);
      expect(
        find.text('A gyakorlat nem tölthető be. Próbáld újra.'),
        findsOneWidget,
      );
      expect(
        find
            .text('Még nincs gyakorlatkártyád. Ezt a lépést kihagyhatod.')
            .hitTestable(),
        findsNothing,
      );
      store.failing = false;
      await tester.tap(find.text('Újrapróbálás'));
      await tester.pumpAndSettle();
      expect(controller.practiceError, isNull);
      expect(controller.step, 2);
      expect(
        find
            .text('Még nincs gyakorlatkártyád. Ezt a lépést kihagyhatod.')
            .hitTestable(),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );
}
