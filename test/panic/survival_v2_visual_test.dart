import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/artwork/survival_artwork.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/domain/survival_v2_station.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../editor/writing_visual_fixture.dart';
import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'panic_flow_test.dart' show FakeRestart, FakeDialer;
import 'survival_controller_test.dart' show MemoryPanicStore;

PanicController _panic(int step, VoiceCoordinator voice) {
  final now = DateTime.utc(2026);
  return PanicController(
    MemoryPanicStore(),
    RestartRecovery(FakeRestart(), () => now),
    FakeDialer(),
    () => 1,
    () => now,
    voice: voice,
    v2Store: MemoryPanicStore()
      ..saved = SurvivalSession(
        startedAt: now,
        step: step,
        draftNoteId: 31,
        title: 'Saját jegyzet',
        note: step == 2
            ? 'Most egy kis nyugalomra van szükségem.\nLeírhatom, amit érzek.'
            : '',
      ),
  );
}

void main() {
  for (final scenario in [
    (
      width: 412.0,
      bottom: 24.0,
      platform: TargetPlatform.android,
      scale: 1.0,
      reduced: false,
    ),
    (
      width: 320.0,
      bottom: 48.0,
      platform: TargetPlatform.android,
      scale: 1.5,
      reduced: true,
    ),
    (
      width: 412.0,
      bottom: 34.0,
      platform: TargetPlatform.iOS,
      scale: 1.0,
      reduced: false,
    ),
  ]) {
    testWidgets(
      'four real V2 stages ${scenario.width}/${scenario.bottom}/${scenario.platform} with safe CTAs',
      (tester) async {
        tester.view.physicalSize = Size(scenario.width, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await loadWritingVisualFonts(tester);
        for (var stage = 0; stage < 4; stage++) {
          final voice = VoiceCoordinator(FakeStore(), FakePlatform());
          final panic = _panic(stage, voice);
          final flow = panic.createSurvival(variant: SurvivalVariant.v2);
          await tester.pumpWidget(
            writingVisualFrame(
              SurvivalV2Page(controller: flow, panic: panic),
              bottom: scenario.bottom,
              textScale: scenario.scale,
              reduced: scenario.reduced,
              platform: scenario.platform,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(FullPageWritingShell), findsOneWidget);
          expect(
            find.text(' 2').hitTestable(),
            findsOneWidget,
            reason:
                'The current variant stays explicit at small width and large text.',
          );
          if (stage == 2) {
            expect(find.byType(SurvivalWritingArtwork), findsOneWidget);
            expect(
              find.byKey(const Key('reflection-voice-fab-area')),
              findsOneWidget,
            );
          } else {
            expect(
              tester
                  .widget<SurvivalArtwork>(find.byType(SurvivalArtwork))
                  .stage,
              stage,
            );
          }
          final action = find.text(
            stage < 2
                ? 'Tovább'
                : stage == 2
                ? 'Mentés és tovább'
                : 'Még nehéz',
          );
          expect(action.hitTestable(), findsOneWidget);
          expect(
            tester.getRect(action).bottom,
            lessThanOrEqualTo(884 - scenario.bottom),
          );
          await captureWritingFrame(
            tester,
            'stage-${stage + 1}-${scenario.width.toInt()}-${scenario.bottom.toInt()}-${scenario.platform.name}',
          );
          await drainWritingOperation(tester, panic.close, 'PanicController');
          await tester.pumpWidget(const SizedBox());
          panic.dispose();
          await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
        }
      },
    );
  }

  for (final station in [
    SurvivalV2Station.breathe,
    SurvivalV2Station.connect,
  ]) {
    testWidgets('HUMAN148 ${station.name} artwork and safe actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 884);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadWritingVisualFonts(tester);
      final voice = VoiceCoordinator(FakeStore(), FakePlatform());
      final panic = _panic(station.storageId, voice);
      final flow = panic.createSurvival(variant: SurvivalVariant.v2);
      await tester.pumpWidget(
        writingVisualFrame(
          SurvivalV2Page(controller: flow, panic: panic),
          bottom: 48,
          reduced: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(station.title), findsOneWidget);
      expect(
        tester.widget<SurvivalArtwork>(find.byType(SurvivalArtwork)).stage,
        station.artworkId,
      );
      final action = find.text(
        station == SurvivalV2Station.breathe
            ? 'Tovább'
            : 'Most még nem szeretnék beszélni',
      );
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.getRect(action).bottom, lessThanOrEqualTo(836));
      await captureWritingFrame(
        tester,
        station.name,
        directory: 'human148/survival',
      );
      await drainWritingOperation(tester, panic.close, 'PanicController');
      await tester.pumpWidget(const SizedBox());
      panic.dispose();
      await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
    });
  }

  for (final mode in WritingFocusMode.values) {
    testWidgets(
      'P2/Reflection shared geometry ${mode.name} opening closing reversal keeps one document',
      (tester) async {
        tester.view.physicalSize = const Size(412, 884);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        await loadWritingVisualFonts(tester);
        final compared = <String, List<Map<String, List<double>>>>{};
        for (final kind in ['reflection', 'panic']) {
          final samples = StreamController<Object?>();
          final voice = VoiceCoordinator(FakeStore(), FakePlatform());
          final preferences = WritingFocusPreferences()
            ..write('synthetic', mode);
          final panic = _panic(2, voice);
          final reflectionStore = MemoryReflection();
          final reflection = ReflectionController(
            reflectionStore,
            voice: voice,
            focusPreferences: preferences,
          );
          if (kind == 'reflection') {
            await drainWritingOperation(
              tester,
              () => reflection.open(1, reflectionStore.entry.date),
              'ReflectionController.open',
            );
            await drainWritingOperation(
              tester,
              () => reflection.navigateTo(1),
              'ReflectionController.navigateTo',
            );
            reflection.update(
              reflection.entry!.copyWith(
                title: 'Saját jegyzet',
                text:
                    'Most egy kis nyugalomra van szükségem.\nLeírhatom, amit érzek.',
              ),
            );
          }
          final flow = kind == 'panic'
              ? panic.createSurvival(variant: SurvivalVariant.v2)
              : null;
          final frame = writingVisualFrame(
            kind == 'panic'
                ? SurvivalV2Page(
                    controller: flow!,
                    panic: panic,
                    focusPreferences: preferences,
                  )
                : ReflectionPage(controller: reflection),
            insets: samples.stream,
          );
          await tester.pumpWidget(frame);
          await tester.pumpAndSettle();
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
          final geometry = <Map<String, List<double>>>[writingGeometry(tester)];
          final trace = <Map<String, Object?>>[];
          if (kind == 'panic') {
            await captureWritingFrame(tester, 'mode-${mode.index + 1}-normal');
          }
          var generation = 0;
          Future<void> transition(
            List<double> values,
            double target,
            String phase, {
            bool end = true,
          }) async {
            generation++;
            samples.add({
              'stage': 'prepare',
              'generation': generation,
              'inset': values.first,
              'target': target,
            });
            await tester.pump();
            await tester.pump();
            samples.add({
              'stage': 'start',
              'generation': generation,
              'inset': values.first,
              'target': target,
            });
            await tester.pump();
            await tester.pump();
            for (final inset in values) {
              samples.add({
                'stage': 'progress',
                'generation': generation,
                'inset': inset,
                'target': target,
              });
              tester.view.viewInsets = FakeViewPadding(bottom: target);
              await tester.pump();
              await tester.pump();
              final frame = writingGeometry(tester);
              geometry.add(frame);
              trace.add({
                'phase': phase,
                'inset': inset,
                'target': target,
                'physical_device_claim': false,
                'geometry': frame,
              });
              expect(tester.state(editor), same(state));
              expect(quillController.document.toPlainText(), original);
              expect(quillController.selection.baseOffset, 5);
              expect(title.selection.baseOffset, 4);
              expect(title.value.composing, const TextRange(start: 1, end: 5));
              expect(
                find.text('Mentés és tovább').hitTestable(),
                inset > 0 ? findsNothing : findsOneWidget,
              );
              expect(tester.takeException(), isNull);
              if (kind == 'panic' &&
                  (inset == 140 || inset == 280 || phase == 'reverse')) {
                await captureWritingFrame(
                  tester,
                  'mode-${mode.index + 1}-$phase-${inset.toInt()}',
                );
              }
            }
            if (end) {
              samples.add({
                'stage': 'end',
                'generation': generation,
                'inset': values.last,
                'target': target,
              });
              tester.view.viewInsets = FakeViewPadding(bottom: values.last);
              await tester.pump();
              await tester.pump();
            }
          }

          await transition([0, 70, 140, 210, 280], 280, 'opening');
          await transition([280, 210, 140, 70, 0], 0, 'closing');
          await transition([0, 140], 280, 'interrupted-opening', end: false);
          await transition([140, 80, 0], 0, 'reverse');
          compared[kind] = geometry;
          if (Platform.environment['HAJNAL_P2_VISUAL_CAPTURE'] == '1') {
            await tester.runAsync(() async {
              await Directory(
                'evidence/tulelocsomag-v2/ime',
              ).create(recursive: true);
              await File(
                'evidence/tulelocsomag-v2/ime/$kind-mode-${mode.index + 1}.json',
              ).writeAsString(
                const JsonEncoder.withIndent('  ').convert(trace),
              );
            });
          }
          await tester.pumpWidget(const SizedBox());
          await drainWritingOperation(
            tester,
            reflection.close,
            'ReflectionController',
          );
          reflection.dispose();
          await drainWritingOperation(
            tester,
            reflectionStore.enabled.close,
            'Reflection enabled stream',
          );
          await drainWritingOperation(tester, panic.close, 'PanicController');
          panic.dispose();
          await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
          await drainWritingOperation(
            tester,
            samples.close,
            'Synthetic IME stream',
          );
          tester.view.viewInsets = const FakeViewPadding();
        }
        final expected = compared['reflection']!, actual = compared['panic']!;
        expect(actual.length, expected.length);
        for (var i = 0; i < expected.length; i++) {
          expect(
            actual[i].keys,
            expected[i].keys,
            reason: 'Shared component presence in frame $i',
          );
          for (final key in expected[i].keys) {
            for (var component = 0; component < 4; component++) {
              expect(
                actual[i][key]![component],
                closeTo(expected[i][key]![component], 1),
                reason: 'Shared $key frame$i component$component ${mode.name}',
              );
            }
          }
        }
      },
    );
  }
}
