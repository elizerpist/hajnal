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
  @override
  Future<ReflectionEntry> openById(int id) async =>
      throw StateError('gyakorlat olvasási hiba');
}

class DelayedPracticeReflection extends MemoryReflection {
  final pending = Completer<ReflectionEntry>();
  @override
  Future<ReflectionEntry> openById(int id) => pending.future;
}

void main() {
  test(
    'betöltési hiba nem látszik valódi üres gyakorlatként és nem vált lapot',
    () async {
      final store = FailingPracticeReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      expect(await controller.navigateTo(1), isTrue);
      expect(await controller.navigateTo(2), isFalse);
      expect(controller.step, 1);
      expect(controller.practiceError, isA<StateError>());
      expect(controller.error, isNull);
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );

  test(
    'a frissítés alatt beírt szöveg és a betöltött snapshot együtt megmarad',
    () async {
      final store = DelayedPracticeReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime.now());
      final change = controller.navigateTo(2);
      await Future<void>.delayed(Duration.zero);
      controller.update(controller.entry!.copyWith(text: 'Friss gépelés'));
      store.pending.complete(
        store.entry.copyWith(
          snapshot: const PracticeSnapshot(text: 'Friss gyakorlat'),
        ),
      );
      expect(await change, isTrue);
      expect(controller.entry!.text, 'Friss gépelés');
      expect(controller.entry!.snapshot?.text, 'Friss gyakorlat');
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
      expect(controller.step, 1);
      expect(
        find.text('A gyakorlat nem tölthető be. Próbáld újra.'),
        findsOneWidget,
      );
      expect(find.text('Nincs aktív gyakorlatod.').hitTestable(), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      await store.enabled.close();
    },
  );
}
