import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import '../editor/writing_visual_fixture.dart' show drainWritingOperation;
import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'survival_controller_test.dart' show MemoryPanicStore;

class _BlockedStore extends MemoryPanicStore {
  Completer<void>? blocked;
  int saves = 0;
  @override
  Future<void> saveSession(SurvivalSession session) async {
    saves++;
    await blocked?.future;
    await super.saveSession(session);
  }
}

void main() {
  testWidgets(
    'writing margin swipe responds before I/O, runs once and preserves rich draft and audio',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.utc(2026);
      final document = EditorDocument.fromOps([
        {
          'insert': 'Megőrzött',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ]);
      final store = _BlockedStore()
        ..saved = SurvivalSession(
          startedAt: now,
          step: 2,
          title: 'Saját cím',
          note: document.plainText,
          noteDocument: document.json,
          draftNoteId: 7,
        );
      final memos = FakeStore(), platform = FakePlatform();
      final memo = VoiceMemo(
        id: 'a' * 32,
        owner: const VoiceOwner.panic(7),
        createdAt: now,
        duration: const Duration(seconds: 3),
        byteLength: 128,
      );
      memos.ready[memo.id] = memo;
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
      await flow.flush();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: SurvivalV2Page(controller: flow, panic: panic),
        ),
      );
      await tester.pumpAndSettle();
      expect(flow.memos.single.id, memo.id);
      final editor = find.byType(HajnalEditor);
      // Input owns horizontal movement; background margins own page movement.
      await tester.drag(editor, const Offset(140, 0));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      final box = tester.getRect(editor);
      final writingId = flow.station.storageId;
      final interrupted = await tester.startGesture(Offset(8, box.center.dy));
      await interrupted.moveBy(const Offset(30, 0));
      await interrupted.moveBy(const Offset(120, 0));
      await tester.pump();
      store.blocked = Completer<void>();
      final moving = flow.navigateTo(flow.station.previous!.storageId);
      await tester.pump();
      expect(flow.navigationBlocked, isTrue);
      await interrupted.up();
      await tester.pump();
      expect(
        tester
            .widget<AnimatedSlide>(
              find.byKey(const Key('survival-v2-swipe-feedback')),
            )
            .offset,
        Offset.zero,
      );
      store.blocked!.complete();
      store.blocked = null;
      expect(await moving, isTrue);
      expect(await flow.navigateTo(writingId), isTrue);
      await tester.pumpAndSettle();
      final before = store.saves;
      store.blocked = Completer<void>();
      final drag = await tester.startGesture(Offset(8, box.center.dy));
      await drag.moveBy(const Offset(30, 0));
      await drag.moveBy(const Offset(120, 0));
      await tester.pump();
      expect(
        tester
            .widget<AnimatedSlide>(
              find.byKey(const Key('survival-v2-swipe-feedback')),
            )
            .offset
            .dx,
        greaterThan(0),
      );
      await drag.up();
      await tester.pump();
      expect(
        find.byKey(const Key('survival-v2-swipe-pending')),
        findsOneWidget,
      );
      expect(flow.station, SurvivalV2Station.writing);
      await tester.dragFrom(
        tester.getCenter(find.byKey(const Key('survival-v2-station-swipe'))),
        const Offset(160, 0),
      );
      await tester.pump();
      expect(store.saves, before + 1);
      store.blocked!.complete();
      store.blocked = null;
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.smallStep);
      expect(store.notes, isEmpty);
      await tester.drag(
        find.text('Tegyél egy apró lépést.'),
        const Offset(-180, 0),
      );
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      expect(flow.session!.title, 'Saját cím');
      expect(flow.session!.noteDocument, document.json);
      expect(flow.session!.draftNoteId, 7);
      expect(flow.voiceOwner, const VoiceOwner.panic(7));
      expect(memos.ready[memo.id], same(memo));
      final margin = Offset(
        8,
        tester.getRect(find.byType(HajnalEditor)).center.dy,
      );
      await tester.dragFrom(margin, const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(find.text('Hogyan lépsz tovább?'), findsOneWidget);
      await tester.dragFrom(
        tester.getCenter(find.byKey(const Key('survival-v2-station-swipe'))),
        const Offset(-180, 0),
      );
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(store.notes, isEmpty);
      await tester.tap(find.text('Még írok'));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      expect(flow.session!.noteDocument, document.json);
      await drainWritingOperation(tester, panic.close, 'PanicController');
      await tester.pumpWidget(const SizedBox());
      panic.dispose();
      await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
