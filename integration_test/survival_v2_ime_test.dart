import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show debugPrintDone, debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/artwork/survival_artwork.dart';
import 'package:hajnal/core/editor/application/writing_focus_preferences.dart';
import 'package:hajnal/core/editor/presentation/full_page_writing_shell.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/platform/ime_insets.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/survival_v2_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/reflection/application/practice_entry_controller.dart';
import 'package:hajnal/features/reflection/presentation/practice_entry_page.dart';
import '../test/panic/panic_flow_test.dart' show FakeDialer, FakeRestart;
import '../test/panic/survival_controller_test.dart' show MemoryPanicStore;

const nativeWritingNavigation = String.fromEnvironment(
  'HAJNAL_NATIVE_NAVIGATION',
  defaultValue: 'gesture',
);

// Dedicated CI emulator only: every document and screenshot is synthetic.
void registerSurvivalV2NativeTests() {
  if (!const ['gesture', 'threebutton'].contains(nativeWritingNavigation)) {
    throw ArgumentError.value(
      nativeWritingNavigation,
      'nativeWritingNavigation',
    );
  }
  testWidgets(
    'P2 native four stages and three shared IME modes',
    (tester) async {
      final now = DateTime.utc(2026, 12, 16);
      final store = MemoryPanicStore()
        ..saved = SurvivalSession(
          startedAt: now,
          title: 'Synthetic panic title',
          note: List.filled(35, 'Synthetic panic line.').join('\n'),
        );
      final panic = PanicController(
        MemoryPanicStore(),
        RestartRecovery(FakeRestart(), () => now),
        FakeDialer(),
        () => 1,
        () => now,
        v2Store: store,
      );
      final flow = panic.createSurvival(variant: SurvivalVariant.v2);
      final preferences = WritingFocusPreferences();
      if (nativeWritingNavigation == 'threebutton') {
        preferences.write(('panic', now), WritingFocusMode.slideUp);
      }
      final proof = await _NativeWritingProof.create(tester, 'panic');
      var passed = false;
      try {
        await proof.mount(
          SurvivalV2Page(
            controller: flow,
            panic: panic,
            focusPreferences: preferences,
          ),
        );
        for (final navigation in [nativeWritingNavigation]) {
          await proof.navigation(navigation);
          for (final step in [0, 1, 2, 3]) {
            proof.phase('navigate-$step-begin');
            if (flow.session!.step == 2 && step == 3) {
              expect(await flow.skipWrite(), isTrue);
            } else {
              expect(await flow.navigateTo(step), isTrue);
            }
            proof.phase('navigate-$step-complete');
            proof.phase('settle-$step-begin');
            await tester.pumpAndSettle();
            proof.phase('settle-$step-complete');
            await proof.capture('$navigation-stage-${step + 1}');
            if (step == 2 && navigation == 'gesture') {
              await proof.exerciseModes(panicArtwork: true);
            }
            if (step == 2 && navigation == 'threebutton') {
              await proof.exerciseThreeButtonPair();
            }
          }
        }
        expect(
          store.notes,
          isEmpty,
          reason: 'Capturing must not publish drafts',
        );
        passed = true;
      } finally {
        try {
          await proof.finish(passed);
        } finally {
          await proof.unmount();
          await panic.close();
          panic.dispose();
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  if (nativeWritingNavigation != 'gesture') return;
  testWidgets(
    'G practice entry uses the same native IME in all three modes',
    (tester) async {
      final store = _SyntheticPracticeEntryStore();
      final controller = PracticeEntryController(store);
      await controller.openById(store.entry.id);
      final proof = await _NativeWritingProof.create(tester, 'practice');
      var passed = false;
      try {
        await proof.mount(
          PracticeEntryPage(
            controller: controller,
            focusPreferences: WritingFocusPreferences(),
          ),
        );
        await proof.navigation('gesture');
        await proof.capture('gesture-normal');
        await proof.exerciseModes(panicArtwork: false);
        expect(controller.entry!.id, store.entry.id);
        expect(controller.entry!.cardText, 'Synthetic practice snapshot.');
        passed = true;
      } finally {
        try {
          await proof.finish(passed);
        } finally {
          await proof.unmount();
          await controller.close();
          controller.dispose();
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

class _SyntheticPracticeEntryStore implements PracticeEntryStore {
  PracticeEntry entry = PracticeEntry(
    id: 7001,
    periodId: 1,
    date: DateTime.utc(2026, 12, 16),
    cardId: 3,
    cardText: 'Synthetic practice snapshot.',
    snapshotTitle: 'Synthetic card',
    answer: 'applied',
    note: List.filled(35, 'Synthetic practice line.').join('\n'),
    title: 'Synthetic practice title',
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
      entry = entry.copyWith(title: title);
  @override
  Future<void> delete(int id) async =>
      throw UnsupportedError('Synthetic IME control never deletes');
}

Element _paintedElement(Finder finder) => finder.evaluate().single;
Rect _paintedRect(Finder finder) {
  final box = _paintedElement(finder).findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

class _NativeWritingProof {
  // Android's input wire has no affinity field; preserve a canonical range.
  static const _selection = TextSelection(baseOffset: 2, extentOffset: 6);
  _NativeWritingProof(this.tester, this.owner, this.directory, this.samples);
  final WidgetTester tester;
  final String owner;
  final Directory directory;
  final Stream<Object?>? samples;
  final _watch = Stopwatch()..start();
  final _trace = <Map<String, Object?>>[];
  final _intermediates = <String, Set<double>>{};
  final _violations = <String>[];
  final _captureKey = GlobalKey();
  bool _capturing = false;
  bool _collectorFailed = false;
  int _mode = 1;
  String _phase = 'idle';
  double _normalHeaderHeight = 0;
  double? _previousInset, _previousHeader;

  void phase(String value) => debugPrintSynchronously(
    'HAJNAL_P2_NATIVE_PHASE ${jsonEncode({'owner': owner, 'phase': value, 'us': _watch.elapsedMicroseconds})}',
  );

  static Future<_NativeWritingProof> create(
    WidgetTester tester,
    String owner,
  ) async {
    expect(
      Platform.isAndroid,
      isTrue,
      reason: 'This native companion requires its dedicated Android collector',
    );
    final base = await getApplicationSupportDirectory();
    final directory = Directory(
      '${base.path}/hajnal-p2-native-$owner-${DateTime.now().microsecondsSinceEpoch}',
    );
    await directory.create();
    final samples = platformImeInsets();
    expect(samples, isNotNull, reason: 'Real native IME source is required');
    return _NativeWritingProof(tester, owner, directory, samples);
  }

  Future<void> mount(Widget child) async {
    phase('mount-begin');
    await tester.pumpWidget(
      HajnalImeInsets(
        stream: samples,
        child: MaterialApp(
          theme: hajnalTheme(),
          localizationsDelegates: const [
            quill.FlutterQuillLocalizations.delegate,
          ],
          home: RepaintBoundary(key: _captureKey, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    phase('mount-complete');
  }

  Future<void> _handshake(Map<String, Object?> request) async {
    if (_collectorFailed) throw StateError('Native collector is unavailable');
    final name = request['name']! as String;
    final ack = File('${directory.path}/$name.ack');
    phase('request-$name-begin');
    debugPrint(
      'HAJNAL_P2_NATIVE_REQUEST ${jsonEncode({...request, 'ack': ack.path})}',
    );
    try {
      await _realAsync('collector ACK $name', () async {
        final deadline = DateTime.now().add(const Duration(seconds: 25));
        await debugPrintDone;
        while (!await ack.exists() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        if (!await ack.exists()) {
          throw StateError('Native collector did not acknowledge $owner/$name');
        }
        phase('ack-$name-observed');
      }, timeout: const Duration(seconds: 25));
      phase('request-$name-complete');
    } catch (_) {
      _collectorFailed = true;
      phase('request-$name-failed');
      rethrow;
    }
  }

  // runAsync reports callback errors and returns null. Rethrow outside it so
  // a missing ACK or failed capture stops this test immediately.
  Future<void> _realAsync(
    String phase,
    Future<void> Function() operation, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    Object? failure;
    StackTrace? failureStack;
    final completed = await tester.runAsync<bool>(() async {
      try {
        await operation().timeout(timeout);
        return true;
      } catch (error, stack) {
        failure = error;
        failureStack = stack;
        return false;
      }
    });
    if (failure != null) {
      Error.throwWithStackTrace(failure!, failureStack!);
    }
    if (completed != true) throw StateError('$owner/$phase did not complete');
  }

  Future<void> unmount() async {
    phase('unmount-begin');
    _capturing = false;
    for (final element in find.byType(TextField).evaluate()) {
      (element.widget as TextField).controller?.clearComposing();
    }
    for (final element in find.byType(quill.QuillEditor).evaluate()) {
      final editor = element.widget as quill.QuillEditor;
      final raw = editor.config.editorKey?.currentState;
      if (raw is quill.QuillRawEditorState) {
        // Quill closes its composing notifier during dispose; do so while its
        // element is still mounted, after every state-preservation assertion.
        raw.closeConnectionIfNeeded();
        expect(raw.composingRange.value, TextRange.empty);
      }
      editor.focusNode.unfocus();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await SystemChannels.textInput
        .invokeMethod<void>('TextInput.hide')
        .timeout(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    phase('unmount-complete');
  }

  Future<void> navigation(String mode) async {
    await _handshake({
      'kind': 'navigation',
      'name': '$owner-nav-$mode',
      'mode': mode,
    });
    // Verify the prelaunch OS configuration still paints the foreground app.
    for (var i = 0; i < 10; i++) {
      phase('navigation-$mode-pump-$i-begin');
      await tester.pump(const Duration(milliseconds: 50));
      phase('navigation-$mode-pump-$i-complete');
    }
  }

  Future<void> capture(String state) async {
    final name = '$owner-$state';
    phase('capture-$name-pump-begin');
    await tester.pump();
    phase('capture-$name-pump-complete');
    final boundary =
        _captureKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    phase('capture-$name-image-begin');
    await _realAsync('Flutter frame $name', () async {
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '${directory.path}/$name.png',
        ).writeAsBytes(png!.buffer.asUint8List(), flush: true);
      } finally {
        image.dispose();
      }
    });
    phase('capture-$name-image-complete');
    final context = _captureKey.currentContext!;
    if (!context.mounted) throw StateError('Synthetic capture was unmounted');
    final size = MediaQuery.sizeOf(context);
    await _handshake({
      'kind': 'capture',
      'name': name,
      'path': '${directory.path}/$name.png',
      'width_dp': size.width,
      'height_dp': size.height,
      'dpr': View.of(context).devicePixelRatio,
      'safe_bottom_dp': MediaQuery.viewPaddingOf(context).bottom,
      'ime_bottom_dp': MediaQuery.viewInsetsOf(context).bottom,
      'physical_device_claim': false,
    });
  }

  HajnalImeTransition get transition => HajnalImeVisibility.transitionOf(
    _paintedElement(find.byType(quill.QuillEditor)),
  );

  void _violation(String message) {
    if (_violations.length < 16) _violations.add(message);
  }

  void _frame(Duration _) {
    if (!_capturing) return;
    WidgetsBinding.instance.addPostFrameCallback(_frame);
    final field = find.byType(quill.QuillEditor);
    if (field.evaluate().length != 1) return;
    final v = transition;
    final header = _paintedRect(
      find.byKey(const Key('reflection-header-motion'), skipOffstage: false),
    );
    final rail = _paintedRect(find.byKey(const Key('editor-rail')));
    final host = _paintedRect(find.byKey(const Key('editor-host-clip')));
    final title = _paintedRect(find.byKey(const Key('reflection-title')));
    final frameName = '$_mode/$_phase';
    if (v.nativeStage == 'progress' && v.progress > 0 && v.progress < 1) {
      (_intermediates[frameName] ??= <double>{}).add(v.inset);
    }
    if ((rail.top - (host.bottom - v.inset - v.inset.clamp(0, 52))).abs() > 2) {
      _violation('$frameName rail detached from native IME');
    }
    if (header.height < -.5 || header.height > _normalHeaderHeight + 2) {
      _violation('$frameName header exceeded its measured bounds');
    }
    if (_mode == 2 && (header.height - _normalHeaderHeight).abs() > 2) {
      _violation('$frameName fixed header moved');
    }
    if (_phase == 'open' && v.nativeStage == 'progress' && _mode != 2) {
      if ((header.height - _normalHeaderHeight * (1 - v.progress)).abs() > 2) {
        _violation('$frameName header left full native opening travel');
      }
    }
    final previousInset = _previousInset;
    final previousHeader = _previousHeader;
    if (_phase == 'close' && previousInset != null && previousHeader != null) {
      if (v.inset > previousInset + .5 || header.height < previousHeader - 2) {
        _violation('$frameName closing reversed instead of restoring header');
      }
    }
    _previousInset = v.inset;
    _previousHeader = header.height;
    if (_trace.length < 1536) {
      _trace.add({
        'owner': owner,
        'mode': _mode,
        'scenario': _phase,
        'us': _watch.elapsedMicroseconds,
        'generation': v.generation,
        'native_phase': v.nativeStage,
        'native_fraction': v.nativeFraction,
        'native_inset': v.nativeInset,
        'flutter_inset': v.flutterInset,
        'chosen_inset': v.inset,
        'progress': v.progress,
        'phase': v.phase.name,
        'header_painted_height': header.height,
        'title_y': title.top,
        'rail_y': rail.top,
        'host_bottom': host.bottom,
        'editor_focus': (_paintedElement(field).widget as quill.QuillEditor)
            .focusNode
            .hasFocus,
      });
    }
  }

  Future<void> _frames() async {
    phase('frames-$_mode-$_phase-begin');
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    phase('frames-$_mode-$_phase-complete');
  }

  void _expectSelection(TextSelection actual) {
    expect(actual, _selection);
    // TextSelection equality omits affinity for a noncollapsed range.
    expect(actual.affinity, _selection.affinity);
    expect(actual.isDirectional, _selection.isDirectional);
  }

  void _seedSelection(quill.QuillEditor editor) {
    expect(editor.focusNode.hasFocus, isFalse);
    expect(transition.inset, 0);
    editor.controller.skipRequestKeyboard = true;
    try {
      editor.controller.updateSelection(_selection, quill.ChangeSource.local);
      expect(editor.controller.skipRequestKeyboard, isFalse);
    } finally {
      editor.controller.skipRequestKeyboard = false;
    }
    expect(editor.focusNode.hasFocus, isFalse);
    expect(transition.inset, 0);
    _expectSelection(editor.controller.selection);
  }

  Future<void> exerciseThreeButtonPair() async {
    final field = find.byType(quill.QuillEditor);
    final editorState = tester.state(field);
    final q = tester.widget<quill.QuillEditor>(field);
    _seedSelection(q);
    final document = q.controller.document.toDelta().toJson();
    final title = tester
        .widget<TextField>(find.byKey(const Key('reflection-title')))
        .controller!;
    final titleValue = title.value;
    expect(
      tester
          .widget<WritingFocusModeButton>(find.byType(WritingFocusModeButton))
          .mode,
      WritingFocusMode.slideUp,
    );
    expect(find.byType(SurvivalWritingArtwork), findsOneWidget);
    _mode = 3;
    _phase = 'threebutton_open';
    _normalHeaderHeight = _paintedRect(
      find.byKey(const Key('reflection-header-motion'), skipOffstage: false),
    ).height;
    final generationBefore = transition.generation;
    _capturing = true;
    WidgetsBinding.instance.addPostFrameCallback(_frame);
    try {
      q.focusNode.requestFocus();
      await tester.pump();
      expect(q.focusNode.hasFocus, isTrue);
      _expectSelection(q.controller.selection);

      q.config.editorKey!.currentState!.requestKeyboard();
      await _frames();
      final open = transition;
      expect(open.nativeStage, 'end');
      expect(open.generation, greaterThan(generationBefore));
      expect(open.progress, 1);
      expect(open.inset, greaterThan(0));
      expect(tester.state(field), same(editorState));
      expect(q.controller.document.toDelta().toJson(), document);
      _expectSelection(q.controller.selection);
      expect(title.value, titleValue);
      await capture('threebutton-mode-3-open');

      _phase = 'threebutton_close';
      await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      q.focusNode.unfocus();
      await _frames();
      expect(transition.inset, 0);
      expect(transition.nativeStage, 'end');
      expect(transition.generation, greaterThan(open.generation));
      expect(tester.state(field), same(editorState));
      expect(q.controller.document.toDelta().toJson(), document);
      _expectSelection(q.controller.selection);
      expect(title.value, titleValue);
      await capture('threebutton-mode-3-closed');
      expect(_violations, isEmpty, reason: _violations.join('; '));
      expect(_trace.length, lessThan(1536));
    } finally {
      _capturing = false;
    }
  }

  Future<void> exerciseModes({required bool panicArtwork}) async {
    final field = find.byType(quill.QuillEditor);
    final editorState = tester.state(field);
    final q = tester.widget<quill.QuillEditor>(field);
    _seedSelection(q);
    final document = q.controller.document.toDelta().toJson();
    final title = tester
        .widget<TextField>(find.byKey(const Key('reflection-title')))
        .controller!;
    title.value = title.value.copyWith(
      selection: const TextSelection.collapsed(offset: 5),
      composing: const TextRange(start: 2, end: 6),
    );
    final titleValue = title.value;
    _normalHeaderHeight = _paintedRect(
      find.byKey(const Key('reflection-header-motion'), skipOffstage: false),
    ).height;
    await _handshake({'kind': 'record_start', 'name': '$owner-record-start'});
    _capturing = true;
    WidgetsBinding.instance.addPostFrameCallback(_frame);
    try {
      for (final mode in [1, 2, 3]) {
        _mode = mode;
        _phase = 'idle';
        final button = tester.widget<WritingFocusModeButton>(
          find.byType(WritingFocusModeButton),
        );
        expect(button.mode.index + 1, mode);
        if (panicArtwork) {
          expect(find.byType(SurvivalWritingArtwork), findsOneWidget);
          expect(
            tester.widget<SurvivalArtwork>(find.byType(SurvivalArtwork)).stage,
            2,
          );
        }
        final generationBefore = transition.generation;
        _phase = 'open';
        _previousInset = null;
        _previousHeader = null;
        q.focusNode.requestFocus();
        await tester.pump();
        expect(q.focusNode.hasFocus, isTrue);
        _expectSelection(q.controller.selection);

        q.config.editorKey!.currentState!.requestKeyboard();
        await _frames();
        final open = transition;
        expect(
          open.nativeStage,
          'end',
          reason: '$owner mode$mode native opening end',
        );
        expect(open.generation, greaterThan(generationBefore));
        expect(open.progress, 1);
        expect(open.inset, greaterThan(0));
        expect(
          (_intermediates['$mode/open'] ?? {}).length,
          greaterThan(1),
          reason: '$owner mode$mode real opening intermediates',
        );
        expect(tester.state(field), same(editorState));
        expect(q.controller.document.toDelta().toJson(), document);
        _expectSelection(q.controller.selection);
        expect(title.value, titleValue);
        expect(find.byType(FilledButton).hitTestable(), findsNothing);
        await capture('mode-$mode-open');
        if (mode == 2) {
          final generation = transition.generation;
          _phase = 'focused_mode_cycle';
          for (var i = 0; i < 3; i++) {
            // Modes 1/3 retain their button in the fully clipped header.
            final cycle = tester.widget<WritingFocusModeButton>(
              find.byType(WritingFocusModeButton, skipOffstage: false),
            );
            _mode = cycle.mode.index == 2 ? 1 : cycle.mode.index + 2;
            cycle.onPressed();
            await tester.pump();
            expect(q.focusNode.hasFocus, isTrue);
            expect(tester.state(field), same(editorState));
            expect(q.controller.document.toDelta().toJson(), document);
            _expectSelection(q.controller.selection);
            expect(title.value, titleValue);
            expect(
              transition.generation,
              generation,
              reason: 'Changing presentation must not restart native IME',
            );
          }
          expect(_mode, 2);
        }
        _phase = 'close';
        _previousInset = null;
        _previousHeader = null;
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        q.focusNode.unfocus();
        await _frames();
        expect(transition.inset, 0);
        expect(transition.nativeStage, 'end');
        expect(transition.generation, greaterThan(open.generation));
        expect(
          (_intermediates['$mode/close'] ?? {}).length,
          greaterThan(1),
          reason: '$owner mode$mode real closing intermediates',
        );
        expect(
          _paintedRect(
            find.byKey(const Key('reflection-header-motion')),
          ).height,
          closeTo(_normalHeaderHeight, 2),
        );
        expect(tester.state(field), same(editorState));
        expect(q.controller.document.toDelta().toJson(), document);
        _expectSelection(q.controller.selection);
        expect(title.value, titleValue);
        expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
        await capture('mode-$mode-closed');
        await tester.tap(find.byType(WritingFocusModeButton));
        await tester.pump();
        expect(tester.state(field), same(editorState));
        _expectSelection(q.controller.selection);
        expect(title.value, titleValue);
      }
      if (panicArtwork) {
        // Reverse a real in-flight opening, without synthesizing inset values.
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byType(WritingFocusModeButton));
          await tester.pump();
        }
        _mode = 3;
        _phase = 'interrupted_open';
        q.focusNode.requestFocus();
        await tester.pump();
        q.config.editorKey!.currentState!.requestKeyboard();
        var reversed = false;
        for (var i = 0; i < 45; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          final v = transition;
          if (v.nativeStage == 'progress' && v.progress > 0 && v.progress < 1) {
            reversed = true;
            break;
          }
        }
        expect(
          reversed,
          isTrue,
          reason: 'Interrupted opening must begin during real native travel',
        );
        _phase = 'interrupted_close';
        await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
        q.focusNode.unfocus();
        await _frames();
        expect(transition.inset, 0);
        expect(transition.nativeStage, 'end');
        expect(tester.state(field), same(editorState));
        expect(q.controller.document.toDelta().toJson(), document);
        _expectSelection(q.controller.selection);
        expect(title.value, titleValue);
        await capture('mode-3-interrupted-closed');
      }
      expect(_violations, isEmpty, reason: _violations.join('; '));
      expect(
        _trace.length,
        lessThan(1536),
        reason: 'A complete sequence must fit the bounded geometry trace',
      );
    } finally {
      _capturing = false;
      if (!_collectorFailed) {
        await _handshake({'kind': 'record_stop', 'name': '$owner-record-stop'});
      }
    }
  }

  Future<void> finish(bool passed) async {
    _capturing = false;
    phase('finish-begin');
    debugPrint('HAJNAL_P2_G_IME_SYNTHETIC_V1 owner=$owner');
    debugPrint(
      'source_sha=${const String.fromEnvironment('HAJNAL_BUILD_SHA')} physical_device_claim=false',
    );
    debugPrint('violations=${jsonEncode(_violations)}');
    for (final row in _trace) {
      debugPrint(jsonEncode(row));
    }
    debugPrint(
      'HAJNAL_P2_G_IME_RESULT_${passed ? 'PASS' : 'FAIL'} owner=$owner',
    );
    await _realAsync(
      'trace flush',
      () => debugPrintDone,
      timeout: const Duration(seconds: 90),
    );
    phase('finish-complete');
  }
}
