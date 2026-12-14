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
      RegExp(r'/ View\.of\(context\)\.devicePixelRatio').allMatches(editor),
      hasLength(1),
    );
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
    expect(stream, isNot(contains('keyboardFrameEndUserInfoKey')));
    expect(stream, isNot(contains('Timer')));
    expect(stream, isNot(contains('CADisplayLink')));
    expect(adapter, contains('Platform.isAndroid || Platform.isIOS'));
    expect(main, contains('stream: platformImeInsets()'));
    expect(main, isNot(contains('androidImeInsets()')));
  });
}
