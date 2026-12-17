import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/presentation/practice_manager.dart';
import 'practice_widget_test.dart' show MemoryPracticeStore;

void main() {
  for (final selected in ['First card', 'Second card']) {
    testWidgets('selection $selected returns with one tap without activation', (
      tester,
    ) async {
      final store = MemoryPracticeStore();
      final controller = PracticeController(store);
      await store.add(
        const PracticeContent(text: 'First card'),
        activate: true,
      );
      await store.add(
        const PracticeContent(text: 'Second card'),
        activate: false,
      );
      PracticeCard? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showDialog<PracticeCard>(
                    context: context,
                    builder: (_) => PracticeManager(
                      controller: controller,
                      selectionMode: true,
                    ),
                  );
                },
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(find.byIcon(Icons.pause), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      await tester.tap(
        find.byKey(
          ValueKey('practice-card-${selected == 'First card' ? 1 : 2}'),
        ),
      );
      await tester.pumpAndSettle();
      expect(result?.text, selected);
      expect(find.byType(PracticeManager), findsNothing);
      expect(store.cards.map((c) => c.status), ['active', 'paused']);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(controller.close);
      controller.dispose();
      await tester.runAsync(store.events.close);
    });
  }
}
