import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_recording_levels.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import '../reflection/reflection_widget_test.dart' show MemoryReflection;
import 'voice_coordinator_test.dart' show FakePlatform, FakeStore;

class _ClockedVoice extends VoiceCoordinator {
  _ClockedVoice(this._levels) : super(FakeStore(), FakePlatform());

  final VoiceRecordingLevels _levels;
  @override
  VoiceRecordingLevels get recordingLevels => _levels;
}

void main() {
  for (final width in [320.0, 412.0]) {
    testWidgets('recording fills note margin to unchanged stop at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var now = Duration.zero;
      final levels = VoiceRecordingLevels(now: () => now);
      final voice = _ClockedVoice(levels);
      final store = MemoryReflection();
      final controller = ReflectionController(store, voice: voice);
      await controller.open(1, store.entry.date);
      controller.move(1);
      final screenshot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: screenshot,
          child: MaterialApp(
            theme: hajnalTheme(),
            home: ReflectionPage(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.byType(FloatingActionButton);
      final idleButton = tester.getRect(button);
      expect(idleButton.size, const Size(56, 56));
      expect(idleButton.right, width - 16);
      final waveform = find.byKey(const Key('voice-recording-waveform-paint'));
      expect(waveform, findsNothing);
      await tester.runAsync(controller.startVoice);
      await tester.pumpAndSettle();
      expect(tester.getRect(button), idleButton);
      final bounds = tester.getRect(waveform);
      expect(bounds.left, 24);
      expect(bounds.right, idleButton.left);
      expect(bounds.width, width - 24 - 16 - 56);
      expect(tester.takeException(), isNull);

      levels.add(1, -10);
      await tester.pump();
      final paint = tester.widget<CustomPaint>(waveform).painter!;
      final size = tester.getSize(waveform);
      void expectBarAt(double x) {
        expect(
          (Canvas canvas) => paint.paint(canvas, size),
          paints
            ..save()
            ..clipRect(rect: Offset.zero & size)
            ..something((method, arguments) {
              if (method != #drawLine) return false;
              final top = arguments[0] as Offset;
              final bottom = arguments[1] as Offset;
              expect(top.dx, closeTo(x, .0001));
              expect(bottom.dx, closeTo(x, .0001));
              expect(
                bottom.dy - top.dy,
                closeTo((size.height - 4) * .8, .0001),
              );
              expect((arguments[2] as Paint).strokeWidth, 2);
              return true;
            })
            ..restore(),
        );
      }

      expectBarAt(size.width);

      now = const Duration(milliseconds: 2304);
      levels.add(1, -80);
      await tester.pump(const Duration(milliseconds: 100));
      expect(levels.bars, hasLength(1));
      expectBarAt(size.width * .1);
      if (Platform.environment['HAJNAL_CAPTURE_V6_VOICE'] == '1') {
        await tester.runAsync(() async {
          final boundary =
              screenshot.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'evidence/napi-reflexio-v6/voice-$width.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      now = VoiceRecordingLevels.window;
      await tester.pump(const Duration(milliseconds: 300));
      expect(levels.bars, isEmpty);
      expect(
        (Canvas canvas) => paint.paint(canvas, size),
        paintsExactlyCountTimes(#drawLine, 0),
      );
      await tester.runAsync(controller.stopVoice);
      await tester.pumpAndSettle();
      expect(waveform, findsNothing);
      expect(tester.getRect(button), idleButton);
      await tester.runAsync(controller.startVoice);
      await tester.pumpAndSettle();
      expect(tester.getRect(waveform), bounds);
      expect(levels.bars, isEmpty);
      expect(tester.getRect(button), idleButton);
      expect(tester.takeException(), isNull);

      await tester.runAsync(controller.stopVoice);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      controller.dispose();
      await tester.runAsync(voice.close);
      await store.enabled.close();
    });
  }
}
