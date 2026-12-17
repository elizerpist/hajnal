import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/artwork/survival_artwork.dart';
import 'package:hajnal/core/editor/domain/editor_document.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/application/survival_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import '../editor/writing_visual_fixture.dart'
    show
        drainWritingOperation,
        loadWritingVisualFonts,
        writingVisualFrame,
        captureWritingFrame;
import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'survival_controller_test.dart' show MemoryPanicStore;

class _BlockedStore extends MemoryPanicStore {
  Completer<void>? blocked;
  int saves = 0;
  bool failNote = false;
  @override
  Future<int> saveNote(
    String body,
    DateTime now, {
    String? document,
    int? existingId,
    SurvivalSession? session,
  }) async {
    if (failNote) throw StateError('synthetic note failure');
    return super.saveNote(
      body,
      now,
      document: document,
      existingId: existingId,
      session: session,
    );
  }

  @override
  Future<void> saveSession(SurvivalSession session) async {
    saves++;
    await blocked?.future;
    await super.saveSession(session);
  }
}

void main() {
  testWidgets(
    'editor drag reveals neighbor before delayed checkpoint; decisions preserve rich draft and audio',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadWritingVisualFonts(tester);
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
      addTearDown(() async {
        final pending = store.blocked;
        if (pending != null && !pending.isCompleted) pending.complete();
        store.blocked = null;
        store.failNote = false;
        await tester.pump();
        await drainWritingOperation(tester, panic.close, 'PanicController');
        await tester.pumpWidget(const SizedBox());
        panic.dispose();
        await drainWritingOperation(tester, voice.close, 'VoiceCoordinator');
      });
      await flow.open();
      await flow.flush();
      await tester.pumpWidget(
        writingVisualFrame(SurvivalV2Page(controller: flow, panic: panic)),
      );
      await tester.pumpAndSettle();
      expect(flow.memos.single.id, memo.id);
      final editor = find.byType(HajnalEditor);
      final editorState = tester.state(editor);
      final q = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      // Actual text selection keeps its gesture, ordinary editor input does not.
      q.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 4),
        quill.ChangeSource.local,
      );
      await tester.pump();
      await tester.drag(editor, const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      q.controller.updateSelection(
        const TextSelection.collapsed(offset: 0),
        quill.ChangeSource.local,
      );
      await tester.pump();
      await tester.drag(editor, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      await tester.dragFrom(const Offset(8, 200), const Offset(160, 0));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      await voice.play(memo.id);
      platform.emitFrame(duration: memo.duration);
      await tester.pumpAndSettle();
      final track = find.byKey(const Key('voice-playback-track')).hitTestable();
      expect(track, findsOneWidget);
      await tester.drag(track, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);

      final before = store.saves;
      store.blocked = Completer<void>();
      final oldX = tester.getTopLeft(editor).dx;
      final drag = await tester.startGesture(tester.getCenter(editor));
      await drag.moveBy(const Offset(30, 0));
      await drag.moveBy(const Offset(120, 0));
      await tester.pump();
      final pageView = tester.widget<PageView>(find.byType(PageView));
      expect(pageView.controller!.page, allOf(greaterThan(2), lessThan(3)));
      final neighbor = tester.getRect(find.text('Tegyél egy apró lépést.'));
      expect(neighbor.right, greaterThan(0));
      expect(neighbor.left, lessThan(412));
      final artwork = find.byWidgetPredicate(
        (widget) => widget is SurvivalArtwork && widget.stage == 1,
      );
      final moved = tester.getTopLeft(editor).dx - oldX;
      expect(moved, greaterThan(100));
      expect(tester.getTopLeft(artwork).dx, closeTo(-412 + moved, 1));
      expect(
        store.saves,
        before,
        reason: 'preview never checkpoints or publishes',
      );
      expect(find.byType(HajnalEditor), findsOneWidget);
      await captureWritingFrame(
        tester,
        'neighbor-under-finger',
        directory: 'human150/pager',
      );
      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('survival-v2-swipe-pending')), findsNothing);
      expect(flow.station, SurvivalV2Station.smallStep);
      expect(flow.navigationBlocked, isFalse);
      expect(store.saves, before + 1);
      expect(store.notes, isEmpty);
      await captureWritingFrame(
        tester,
        'settled-with-delayed-checkpoint',
        directory: 'human150/pager',
      );
      // The pending checkpoint does not prevent returning to the same live editor.
      await tester.drag(
        find.text('Tegyél egy apró lépést.'),
        const Offset(-180, 0),
      );
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      expect(tester.state(find.byType(HajnalEditor)), same(editorState));
      expect(flow.session!.title, 'Saját cím');
      expect(flow.session!.noteDocument, document.json);
      expect(flow.session!.draftNoteId, 7);
      expect(flow.voiceOwner, const VoiceOwner.panic(7));
      expect(memos.ready[memo.id], same(memo));

      await tester.drag(find.byType(HajnalEditor), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(find.text('Hogyan lépsz tovább?'), findsOneWidget);
      expect(store.notes, isEmpty);
      await tester.tap(find.text('Még írok'));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      expect(pageView.controller!.page, closeTo(3, .001));
      expect(flow.session!.noteDocument, document.json);
      store.blocked!.complete();
      store.blocked = null;
      await tester.pumpAndSettle();

      store.failNote = true;
      await tester.drag(find.byType(HajnalEditor), const Offset(-180, 0));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Mentés és tovább'),
        ),
      );
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.writing);
      expect(pageView.controller!.page, closeTo(3, .001));
      expect(flow.error, isNotNull);
      expect(flow.session!.noteDocument, document.json);
      expect(flow.voiceOwner, const VoiceOwner.panic(7));
      expect(store.notes, isEmpty);
      store.failNote = false;
      await tester.drag(find.byType(HajnalEditor), const Offset(-180, 0));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Kihagyom'),
        ),
      );
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.feeling);
      expect(store.notes, isEmpty);
      expect(flow.session!.noteDocument, document.json);
      // The feeling answer is required before the contact route becomes available.
      await tester.drag(find.text('Hogy vagy most?'), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(flow.station, SurvivalV2Station.feeling);
      expect(pageView.controller!.page, closeTo(4, .001));
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
