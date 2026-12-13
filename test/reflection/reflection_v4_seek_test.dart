import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  testWidgets(
    'seek starts own gesture through pointer exit, outside swipe only changes page',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final platform = FakePlatform();
      final memos = FakeStore();
      const id = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      memos.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.reflection(1),
        createdAt: DateTime.utc(2026),
        duration: const Duration(seconds: 90),
        byteLength: 1000,
      );
      final voice = VoiceCoordinator(memos, platform);
      final store = MemoryReflection();
      final controller = ReflectionController(store, voice: voice);
      await controller.open(1, store.entry.date);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      await voice.play(id);
      platform.emitFrame(duration: const Duration(seconds: 90));
      await tester.pumpAndSettle();
      final slider = find
          .byKey(const Key('voice-playback-track'))
          .hitTestable();
      expect(slider, findsOneWidget);
      final rect = tester.getRect(slider);
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(controller.step, 1);
      expect(platform.seeks, hasLength(1));
      final gesture = await tester.startGesture(
        Offset(rect.left + rect.width * .8, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.left - 100, rect.center.dy));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.step, 1);
      expect(platform.seeks, hasLength(2));
      expect(platform.seeks.last, Duration.zero);
      await tester.dragFrom(const Offset(310, 170), const Offset(-240, 0));
      await tester.pumpAndSettle();
      expect(controller.step, 2);
      expect(platform.seeks, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await controller.close();
        controller.dispose();
        await voice.close();
        await store.enabled.close();
      });
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
