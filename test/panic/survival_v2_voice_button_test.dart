import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/application/panic_store.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import '../editor/writing_visual_fixture.dart';
import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'panic_flow_test.dart' show FakeRestart, FakeDialer;
import 'survival_controller_test.dart' show MemoryPanicStore;

class _DraftStore extends MemoryPanicStore implements PanicDraftStore {
  @override
  Future<int> ensureDraft(SurvivalSession session, DateTime now) async => 1;

  @override
  Future<void> restartSession(SurvivalSession session, {int? discardDraftId}) =>
      saveSession(session);

  @override
  Future<SurvivalSession?> loadPublishedNote(int id) async => null;

  @override
  Future<int> updatePublishedNote(SurvivalSession session, DateTime now) =>
      throw UnsupportedError('This fixture opens a new private session');
}

void main() {
  testWidgets('panic live FAB can stop its own active recording', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    // Widget intent uses the existing memory ports; the repository suite owns
    // real SQLite draft publication, panic voice FK and shutdown verification.
    final store = _DraftStore()
      ..saved = SurvivalSession(startedAt: now, step: 2);
    final memos = FakeStore(), platform = FakePlatform();
    final voice = VoiceCoordinator(memos, platform);
    final panic = PanicController(
      MemoryPanicStore(),
      RestartRecovery(FakeRestart(), () => now),
      FakeDialer(),
      () => 1,
      () => now,
      v2Store: store,
      voice: voice,
    );
    final flow = panic.createSurvival(variant: SurvivalVariant.v2);
    await flow.open();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: SurvivalV2Page(controller: flow, panic: panic),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hangmemó rögzítése'));
    // Recording deliberately schedules elapsed-time frames, so it cannot settle.
    await tester.pump();
    expect(voice.recording, isTrue);
    expect(platform.starts, 1);
    expect(flow.voiceOwner, VoiceOwner.panic(1));
    final stop = tester.widget<FloatingActionButton>(
      find.ancestor(
        of: find.byTooltip('Hangmemó rögzítésének leállítása'),
        matching: find.byType(FloatingActionButton),
      ),
    );
    expect(stop.onPressed, isNotNull);
    await tester.tap(find.byTooltip('Hangmemó rögzítésének leállítása'));
    await tester.pump();
    expect(voice.recording, isFalse);
    expect(platform.stops, 1);
    expect(memos.ready.values.single.owner, VoiceOwner.panic(1));
    await drainWritingOperation(tester, panic.close, 'PanicController');
    await tester.pumpWidget(const SizedBox());
    panic.dispose();
    await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
  });
}
