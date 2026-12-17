import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/application/daily_entry_conflict.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import 'reflection_widget_test.dart' show MemoryReflection;

const _message =
    'Erre a napra már van mentett gyakorlat. A korábbi bejegyzést szerkesztheted; a másik kártya piszkozata megmarad.';

class _DailyConflictStore extends MemoryReflection {
  bool refuseSelection = false, refuseFinish = false;
  @override
  Future<void> selectPractice(int reflectionId, PracticeCard card) async {
    if (refuseSelection) throw DailyEntryConflict(_message);
    await super.selectPractice(reflectionId, card);
  }

  @override
  Future<void> finish(ReflectionEntry entry) async {
    if (refuseFinish) throw DailyEntryConflict(_message);
    await super.finish(entry);
  }
}

void main() {
  for (final selecting in [true, false]) {
    testWidgets(
      'daily slot conflict explains the refusal and keeps the editor: selecting=$selecting',
      (tester) async {
        tester.view.physicalSize = const Size(412, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = _DailyConflictStore()
          ..useActive(const PracticeSnapshot(text: 'Eredeti kártya'));
        final now = DateTime.now();
        final controller = ReflectionController(store);
        // These memory futures stay in the widget test's zone, including cleanup.
        await controller.open(1, now);
        await controller.navigateTo(2);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: ReflectionPage(controller: controller),
          ),
        );
        await tester.pumpAndSettle();
        if (selecting) {
          store.refuseSelection = true;
          expect(
            await controller.selectPractice(
              PracticeCard(
                id: 2,
                text: 'Másik kártya',
                status: 'paused',
                createdAt: now,
                updatedAt: now,
              ),
            ),
            isFalse,
          );
        } else {
          store.refuseFinish = true;
          await tester.tap(find.text('Befejezés'));
        }
        await tester.pumpAndSettle();
        expect(find.text(_message), findsOneWidget);
        expect(find.byType(ReflectionPage), findsOneWidget);
        expect(controller.entry!.id, 1);
        expect(controller.practiceAnswer!.cardId, 1);
        expect(store.selectedCardId, 1);
        await controller.close();
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await store.enabled.close();
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );
  }
}
