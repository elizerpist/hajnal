import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/artwork/practice_artwork.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/editor/presentation/writing_editor_pane.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/presentation/practice_snapshot_surface.dart';
import 'package:hajnal/features/reflection/application/practice_entry_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/practice_entry_page.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../editor/writing_visual_fixture.dart';
import '../practice/practice_widget_test.dart' show MemoryPracticeStore;
import 'reflection_widget_test.dart' show MemoryReflection;

const _cardTitle = 'Egy lélegzetnyi szünet';
const _cardText = 'Hagyok magamnak egy pillanatot, mielőtt válaszolok.';
const _note =
    'Szintetikus íráspróba: ma megálltam egy lélegzetvételre.\nUtána nyugodtabban válaszoltam.';

Future<void> _readyCardArtwork(WidgetTester tester) async {
  final surface = find.byType(PracticeSnapshotSurface);
  await tester.runAsync(
    () => precacheImage(
      AssetImage(PracticeArtwork.forId(1).decoration),
      tester.element(surface),
    ),
  );
  await tester.pumpAndSettle();
  expect(
    tester
        .widget<RawImage>(
          find.descendant(of: surface, matching: find.byType(RawImage)),
        )
        .image,
    isNotNull,
  );
}

class _HistoricalPracticeStore implements PracticeEntryStore {
  PracticeEntry entry = PracticeEntry(
    id: 31,
    periodId: 1,
    date: DateTime(2025, 12, 4),
    cardId: 1,
    snapshotTitle: _cardTitle,
    cardText: _cardText,
    answer: 'applied',
    note: _note,
    title: 'Egy korábbi gyakorlásom',
    completed: true,
  );
  @override
  Future<PracticeEntry> openById(int id) async {
    if (id != entry.id) throw StateError('Unknown synthetic entry');
    return entry;
  }

  @override
  Future<void> saveDraft(PracticeEntry value) async => entry = value;
  @override
  Future<void> save(PracticeEntry value) async => entry = value;
  @override
  Future<void> rename(int id, String title) async =>
      throw UnsupportedError('Not used by this rendering fixture');
  @override
  Future<void> delete(int id) async =>
      throw UnsupportedError('Not used by this rendering fixture');
}

void main() {
  for (final scenario in [
    (width: 412.0, bottom: 24.0, scale: 1.0, reduced: false),
    (width: 320.0, bottom: 48.0, scale: 1.5, reduced: true),
  ]) {
    testWidgets(
      'real Gyakorlás choices ${scenario.width} preserve card artwork and positive/negative endpoints',
      (tester) async {
        tester.view.physicalSize = Size(scenario.width, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        await loadWritingVisualFonts(tester);
        final samples = StreamController<Object?>();
        final store = MemoryReflection()
          ..useActive(
            const PracticeSnapshot(title: _cardTitle, text: _cardText),
          );
        store.answers[1] = const ReflectionPracticeAnswer(
          reflectionId: 1,
          cardId: 1,
          cardText: _cardText,
          title: _cardTitle,
          ownTitle: 'Mai gyakorlásom',
          note: _note,
        );
        final cardsStore = MemoryPracticeStore()..cards.add(store.activeCard!);
        final cards = PracticeController(cardsStore);
        cardsStore.emit();
        final reflection = ReflectionController(store);
        await reflection.open(1, store.entry.date);
        await reflection.navigateTo(2);
        await tester.pumpWidget(
          writingVisualFrame(
            ReflectionPage(controller: reflection, practiceController: cards),
            insets: samples.stream,
            bottom: scenario.bottom,
            textScale: scenario.scale,
            reduced: scenario.reduced,
          ),
        );
        await tester.pumpAndSettle();
        await _readyCardArtwork(tester);
        final surface = find.byType(PracticeSnapshotSurface);
        expect(tester.widget<PracticeSnapshotSurface>(surface).cardId, 1);
        final image = tester.widget<Image>(
          find.descendant(of: surface, matching: find.byType(Image)),
        );
        expect(
          (image.image as AssetImage).assetName,
          PracticeArtwork.forId(1).decoration,
        );
        expect(
          tester.widget<ReflectionDawn>(find.byType(ReflectionDawn)).practice,
          isTrue,
        );
        expect(find.text('Sikerült alkalmaznom'), findsOneWidget);
        expect(find.text('Ma nem alkalmaztam'), findsOneWidget);
        await captureWritingFrame(
          tester,
          'choices-${scenario.width.toInt()}',
          directory: 'practice-history-v2/practice',
        );
        await tester.ensureVisible(find.text('Sikerült alkalmaznom'));
        await tester.pumpAndSettle();
        expect(find.text('Sikerült alkalmaznom').hitTestable(), findsOneWidget);
        await tester.tap(find.text('Sikerült alkalmaznom').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Mikor sikerült, és mit tettél?'), findsOneWidget);
        expect(find.text('Akár egyetlen helyzet is elég.'), findsOneWidget);
        if (scenario.width == 412) {
          expect(
            find.text('Mikor sikerült, és mit tettél?').hitTestable(),
            findsOneWidget,
          );
          expect(
            find.text('Akár egyetlen helyzet is elég.').hitTestable(),
            findsOneWidget,
          );
        }
        expect(find.byType(WritingEditorPane).hitTestable(), findsOneWidget);
        await captureWritingFrame(
          tester,
          'applied-${scenario.width.toInt()}',
          directory: 'practice-history-v2/practice',
        );
        if (scenario.width == 412) {
          final pane = find.byType(WritingEditorPane).hitTestable();
          final editor = find.descendant(
            of: pane,
            matching: find.byType(quill.QuillEditor),
          );
          final state = tester.state(editor);
          final q = tester.widget<quill.QuillEditor>(editor).controller;
          final title = tester
              .widget<TextField>(
                find.descendant(
                  of: pane,
                  matching: find.byKey(const Key('reflection-title')),
                ),
              )
              .controller!;
          q.updateSelection(
            const TextSelection.collapsed(offset: 5),
            quill.ChangeSource.local,
          );
          title.value = title.value.copyWith(
            selection: const TextSelection.collapsed(offset: 4),
            composing: const TextRange(start: 1, end: 5),
          );
          final original = q.document.toPlainText();
          var generation = 0;
          for (final mode in WritingFocusMode.values) {
            expect(reflection.focusMode, mode);
            for (final motion in [
              (values: [0.0, 140.0, 280.0], target: 280.0),
              (values: [280.0, 140.0, 0.0], target: 0.0),
            ]) {
              generation++;
              samples.add({
                'stage': 'prepare',
                'generation': generation,
                'inset': motion.values.first,
                'target': motion.target,
              });
              await tester.pump();
              await tester.pump();
              samples.add({
                'stage': 'start',
                'generation': generation,
                'inset': motion.values.first,
                'target': motion.target,
              });
              await tester.pump();
              await tester.pump();
              for (final inset in motion.values) {
                samples.add({
                  'stage': 'progress',
                  'generation': generation,
                  'inset': inset,
                  'target': motion.target,
                });
                tester.view.viewInsets = FakeViewPadding(bottom: motion.target);
                await tester.pump();
                await tester.pump();
                expect(tester.state(editor), same(state));
                expect(q.document.toPlainText(), original);
                expect(q.selection.baseOffset, 5);
                expect(title.selection.baseOffset, 4);
                expect(
                  title.value.composing,
                  const TextRange(start: 1, end: 5),
                );
                expect(reflection.practiceAnswer!.cardId, 1);
                expect(tester.takeException(), isNull);
                if (motion.target > 0 && inset == 280) {
                  await captureWritingFrame(
                    tester,
                    'wizard-mode-${mode.index + 1}-280',
                    directory: 'practice-history-v2/practice',
                  );
                }
              }
              samples.add({
                'stage': 'end',
                'generation': generation,
                'inset': motion.values.last,
                'target': motion.target,
              });
              tester.view.viewInsets = FakeViewPadding(
                bottom: motion.values.last,
              );
              await tester.pump();
              await tester.pump();
            }
            await tester.tap(find.byType(WritingFocusModeButton));
            await tester.pump();
          }
        }
        await tester.ensureVisible(find.text('Ma nem alkalmaztam'));
        await tester.tap(find.text('Ma nem alkalmaztam'));
        await tester.pumpAndSettle();
        expect(reflection.practiceAnswer!.observation, 'not_applied');
        expect(find.text('Mikor sikerült, és mit tettél?'), findsNothing);
        expect(find.byType(quill.QuillEditor).hitTestable(), findsNothing);
        expect(tester.takeException(), isNull);
        await captureWritingFrame(
          tester,
          'not-applied-${scenario.width.toInt()}',
          directory: 'practice-history-v2/practice',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await reflection.close();
          reflection.dispose();
          await store.enabled.close();
          await cards.close();
          cards.dispose();
          await cardsStore.events.close();
          await samples.close();
        });
      },
    );
  }

  for (final mode in WritingFocusMode.values) {
    testWidgets(
      'historical practice direct editor ${mode.name} keeps snapshot and document through IME',
      (tester) async {
        tester.view.physicalSize = const Size(412, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        await loadWritingVisualFonts(tester);
        final samples = StreamController<Object?>();
        final store = _HistoricalPracticeStore();
        final controller = PracticeEntryController(store);
        final preferences = WritingFocusPreferences()..write('synthetic', mode);
        await controller.openById(31);
        await tester.pumpWidget(
          writingVisualFrame(
            PracticeEntryPage(
              controller: controller,
              focusPreferences: preferences,
            ),
            insets: samples.stream,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ReflectionPage), findsNothing);
        await _readyCardArtwork(tester);
        expect(find.byType(FullPageWritingShell), findsOneWidget);
        final primary = tester.getRect(
          find.widgetWithText(FilledButton, 'Mentés'),
        );
        expect(primary.left, 24);
        expect(primary.right, 412 - 24);
        expect(
          tester
              .widget<PracticeSnapshotSurface>(
                find.byType(PracticeSnapshotSurface),
              )
              .text,
          _cardText,
        );
        expect(
          tester.widget<ReflectionDawn>(find.byType(ReflectionDawn)).practice,
          isTrue,
        );
        final dateLabel = MaterialLocalizations.of(
          tester.element(find.byType(PracticeEntryPage)),
        ).formatCompactDate(DateTime(2025, 12, 4));
        expect(find.text(dateLabel), findsOneWidget);
        final editor = find.byType(quill.QuillEditor);
        final state = tester.state(editor);
        final quillController = tester
            .widget<quill.QuillEditor>(editor)
            .controller;
        quillController.updateSelection(
          const TextSelection.collapsed(offset: 5),
          quill.ChangeSource.local,
        );
        final original = quillController.document.toPlainText();
        final title = tester
            .widget<TextField>(find.byKey(const Key('reflection-title')))
            .controller!;
        title.value = title.value.copyWith(
          selection: const TextSelection.collapsed(offset: 4),
          composing: const TextRange(start: 1, end: 5),
        );
        if (mode == WritingFocusMode.morph) {
          await captureWritingFrame(
            tester,
            'historical-normal',
            directory: 'practice-history-v2/practice',
          );
        }
        for (final step in [
          (generation: 1, values: [0.0, 140.0, 280.0], target: 280.0),
          (generation: 2, values: [280.0, 140.0, 0.0], target: 0.0),
        ]) {
          samples.add({
            'stage': 'prepare',
            'generation': step.generation,
            'inset': step.values.first,
            'target': step.target,
          });
          await tester.pump();
          await tester.pump();
          samples.add({
            'stage': 'start',
            'generation': step.generation,
            'inset': step.values.first,
            'target': step.target,
          });
          await tester.pump();
          await tester.pump();
          for (final inset in step.values) {
            samples.add({
              'stage': 'progress',
              'generation': step.generation,
              'inset': inset,
              'target': step.target,
            });
            tester.view.viewInsets = FakeViewPadding(bottom: step.target);
            await tester.pump();
            await tester.pump();
            expect(tester.state(editor), same(state));
            expect(quillController.document.toPlainText(), original);
            expect(quillController.selection.baseOffset, 5);
            expect(title.selection.baseOffset, 4);
            expect(title.value.composing, const TextRange(start: 1, end: 5));
            expect(controller.entry!.id, 31);
            expect(controller.entry!.date, DateTime(2025, 12, 4));
            expect(controller.entry!.cardText, _cardText);
            expect(
              find.text('Mentés').hitTestable(),
              inset > 0 ? findsNothing : findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            if (step.generation == 1 && inset > 0) {
              await captureWritingFrame(
                tester,
                'historical-mode-${mode.index + 1}-${inset.toInt()}',
                directory: 'practice-history-v2/practice',
              );
            }
          }
          samples.add({
            'stage': 'end',
            'generation': step.generation,
            'inset': step.values.last,
            'target': step.target,
          });
          tester.view.viewInsets = FakeViewPadding(bottom: step.values.last);
          await tester.pump();
          await tester.pump();
        }
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await controller.close();
          controller.dispose();
          await samples.close();
        });
      },
    );
  }
}
