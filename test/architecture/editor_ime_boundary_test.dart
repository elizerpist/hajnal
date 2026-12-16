import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one sample-driven IME owner feeds a stable clipped editor host', () {
    final editor = File(
      'lib/core/editor/presentation/hajnal_editor.dart',
    ).readAsStringSync();
    final transition = File(
      'lib/core/editor/presentation/ime_transition.dart',
    ).readAsStringSync();
    expect(editor, contains('HajnalImeTransition transitionOf'));
    expect('HajnalImeTransitionTracker('.allMatches(editor), hasLength(1));
    expect(editor, contains('heightFactor: railFraction'));
    expect(editor, contains("Key('editor-host-clip')"));
    expect(editor, isNot(contains('if (showRail)')));
    expect(editor, contains('excluding: !railInteractive'));
    expect(editor, contains('ignoring: !railInteractive'));
    expect(transition, isNot(contains('package:flutter/')));
    expect(transition, isNot(contains('Timer')));
    expect(transition, isNot(contains('AnimationController')));
    expect(editor, isNot(contains('Timer(')));
    expect(editor, isNot(contains('AnimationController(')));
    expect(
      editor,
      contains('platformSample(sample, View.of(context).devicePixelRatio)'),
    );
    expect(transition, contains('pixels / devicePixelRatio'));
    expect(transition, isNot(contains('SafeArea')));
  });
  test('V6 header opening consumes full shared progress without local timer', () {
    final page = File(
      'lib/core/editor/presentation/full_page_writing_shell.dart',
    ).readAsStringSync();
    expect(page, contains('HajnalImeHeaderMotion('));
    expect(
      page,
      isNot(contains('transition.inset / math.max(1, headerHeight)')),
    );
    final native = File(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/MainActivity.kt',
    ).readAsStringSync();
    expect(native, contains('HajnalImeInsetsStream('));
    final adapter = File(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/HajnalImeInsetsStream.kt',
    ).readAsStringSync();
    for (final contract in [
      'override fun onPrepare',
      'override fun onStart',
      'override fun onProgress',
      'override fun onEnd',
      'OnPreDrawListener',
      'current == prepared && !started',
      'if (id != current) return',
    ]) {
      expect(adapter, contains(contract));
    }
    expect(adapter, isNot(contains('postDelayed')));
    expect(adapter, isNot(contains('Timer')));
  });
  test('iOS reports completion metadata through the existing IME channel', () {
    final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    final adapter = File(
      'lib/core/platform/ime_insets.dart',
    ).readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    expect(
      delegate,
      contains('HajnalImeCompletionStream: NSObject, FlutterStreamHandler'),
    );
    expect(delegate, contains('"hu.elizerpist.hajnal/ime_insets"'));
    for (final name in [
      'keyboardDidShowNotification',
      'keyboardDidChangeFrameNotification',
      'keyboardDidHideNotification',
    ]) {
      expect(delegate, contains('UIResponder.$name'));
    }
    final stream = delegate.substring(
      delegate.indexOf('private final class HajnalImeCompletionStream'),
    );
    expect(stream, contains('queue: .main'));
    expect(stream, contains('DispatchQueue.main.async'));
    expect(stream, contains('subscriptionGeneration == generation'));
    expect(stream, contains('self.sink?(nil)'));
    expect(stream, contains('motionGeneration == motion'));
    expect(stream, contains('UIResponder.keyboardWillChangeFrameNotification'));
    expect(stream, contains('func onCancel(withArguments'));
    expect(stream, contains('deinit { stop() }'));
    expect(stream, contains('removeObserver(observer)'));
    expect(stream, contains('keyboardFrameEndUserInfoKey'));
    expect(stream, contains('"stage": "metrics"'));
    expect(stream, isNot(contains('Timer')));
    expect(stream, isNot(contains('CADisplayLink')));
    expect(adapter, contains('Platform.isAndroid || Platform.isIOS'));
    expect(main, contains('stream: platformImeInsets()'));
    expect(main, isNot(contains('androidImeInsets()')));
  });
}
