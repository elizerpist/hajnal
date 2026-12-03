import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/platform/time_picker.dart';
import 'package:hajnal/features/sponsor/application/time_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hu.elizerpist.hajnal/time_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('sends time and prevents concurrent native dialogs', () async {
    final completer = Completer<Object?>();
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) {
      calls++;
      expect(call.arguments, {'hour': 14, 'minute': 35});
      return completer.future;
    });
    final picker = PlatformTimePicker();
    final result = picker.pick(875);
    expect(await picker.pick(1), isA<TimePickCancelled>());
    expect(calls, 1);
    completer.complete({'hour': 23, 'minute': 59});
    expect((await result as TimePicked).minuteOfDay, 1439);
  });
  test('reports cancellation and invalid or unavailable pickers', () async {
    final picker = PlatformTimePicker();
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    expect(await picker.pick(0), isA<TimePickCancelled>());
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'hour': 24, 'minute': 0},
    );
    expect(await picker.pick(0), isA<TimePickFailed>());
    expect(await picker.pick(-1), isA<TimePickFailed>());
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'unavailable'),
    );
    expect(await picker.pick(0), isA<TimePickFailed>());
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw MissingPluginException(),
    );
    expect(await picker.pick(0), isA<TimePickFailed>());
  });
}
