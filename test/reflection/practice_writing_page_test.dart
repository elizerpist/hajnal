import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/editor/presentation/writing_editor_pane.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/practice/presentation/practice_manager.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

void main() {
  for (final skipAnswer in ['applied', 'not_applied']) {
    testWidgets(
      'Gyakorlás selects without activation and skips $skipAnswer without publishing its draft',
      (tester) async {
        final db = HajnalDatabase(NativeDatabase.memory());
        final store = PracticeRepository(db);
        late PracticeController cards;
        late ReflectionController reflection;
        await tester.runAsync(() async {
          await db.customStatement(
            "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (9,'2026-01-01',1)",
          );
          await store.add(
            const PracticeContent(
              text: 'First personal practice',
              title: 'First card',
            ),
            activate: true,
          );
          await store.add(
            const PracticeContent(
              text: 'Second personal practice',
              title: 'Second card',
            ),
            activate: false,
          );
          cards = PracticeController(store);
          reflection = ReflectionController(ReflectionRepository(db, store));
          await reflection.open(9, DateTime.now());
          await reflection.navigateTo(2);
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReflectionPage(
                      controller: reflection,
                      practiceController: cards,
                    ),
                  ),
                ),
                child: const Text('Open wizard'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open wizard'));
        await tester.pumpAndSettle();
        expect(find.text('Gyakorlás'), findsOneWidget);
        expect(find.text('Melyik gyakorlatról írsz ma?'), findsOneWidget);
        expect(reflection.practiceAnswer!.observation, isNull);
        await tester.tap(find.text('Sikerült alkalmaznom'));
        await tester.pumpAndSettle();
        expect(find.byType(WritingEditorPane), findsOneWidget);
        expect(find.text('Mikor sikerült, és mit tettél?'), findsOneWidget);
        tester
            .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
            .controller
            .replaceText(
              0,
              0,
              'First private draft',
              const TextSelection.collapsed(offset: 19),
            );
        await tester.pump();
        expect(reflection.practiceAnswer!.note, 'First private draft');
        await tester.tap(find.byKey(const Key('practice-selected-card')));
        await tester.pumpAndSettle();
        expect(find.byType(PracticeManager), findsOneWidget);
        await tester.tap(find.text('Second card'));
        await tester.pumpAndSettle();
        await _waitForSelection(tester, reflection);
        expect(find.byType(PracticeManager), findsNothing);
        expect(reflection.practiceAnswer!.title, 'Second card');
        expect(reflection.practiceAnswer!.note, isEmpty);
        await tester.tap(find.byKey(const Key('practice-selected-card')));
        await tester.pumpAndSettle();
        final firstId = cards.cards
            .singleWhere((c) => c.title == 'First card')
            .id;
        await tester.tap(find.byKey(ValueKey('practice-card-$firstId')));
        await tester.pumpAndSettle();
        await _waitForSelection(tester, reflection);
        expect(reflection.practiceAnswer!.note, 'First private draft');
        expect(
          tester
              .widget<quill.QuillEditor>(find.byType(quill.QuillEditor))
              .controller
              .document
              .toPlainText()
              .trim(),
          'First private draft',
        );
        expect(cards.active!.title, 'First card');
        if (skipAnswer == 'not_applied') {
          await tester.ensureVisible(find.text('Ma nem alkalmaztam'));
          await tester.tap(find.text('Ma nem alkalmaztam').hitTestable());
          await tester.pumpAndSettle();
          expect(reflection.practiceAnswer!.observation, 'not_applied');
        }
        await tester.tap(find.text('Kihagyom').hitTestable());
        for (
          var i = 0;
          i < 100 && find.byType(ReflectionPage).evaluate().isNotEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 20));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        expect(find.byType(ReflectionPage), findsNothing);
        await tester.runAsync(() async {
          final entries = await db.select(db.practiceEntries).get();
          expect(entries, isNotEmpty);
          expect(entries.where((entry) => entry.completed), isEmpty);
          expect(
            (await db.select(db.dailyReflections).get()).single.completed,
            isFalse,
          );
          final reopened = ReflectionController(
            ReflectionRepository(db, store),
          );
          await reopened.open(9, DateTime.now());
          expect(reopened.practiceAnswer!.observation, skipAnswer);
          expect(reopened.practiceAnswer!.note, 'First private draft');
          await reopened.close();
          reopened.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(reflection.close);
        reflection.dispose();
        await tester.runAsync(cards.close);
        cards.dispose();
        await tester.runAsync(db.close);
      },
    );
  }
}

Future<void> _waitForSelection(
  WidgetTester tester,
  ReflectionController controller,
) async {
  for (var i = 0; i < 100 && controller.navigationBlocked; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(controller.navigationBlocked, isFalse);
  await tester.pumpAndSettle();
}
