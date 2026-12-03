import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/platform/contact_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hu.elizerpist.hajnal/contact_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'returns only selected name and phone and allows cancellation',
    () async {
      final picker = PlatformContactPicker();
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {'name': 'Ada', 'phone': '+36 123'},
      );
      final contact = await picker.pick();
      expect(contact?.name, 'Ada');
      expect(contact?.phone, '+36 123');
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      expect(await picker.pick(), isNull);
    },
  );

  test(
    'rejects concurrent request and ignores a late result after disposal',
    () async {
      final completer = Completer<Object?>();
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (_) {
        calls++;
        return completer.future;
      });
      final picker = PlatformContactPicker();
      final pending = picker.pick();
      expect(await picker.pick(), isNull);
      expect(calls, 1);
      picker.dispose();
      completer.complete({'name': 'Ada', 'phone': '123'});
      expect(await pending, isNull);
      expect(await picker.pick(), isNull);
    },
  );

  test(
    'reports native errors and malformed selections as unavailable',
    () async {
      final picker = PlatformContactPicker();
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'unavailable'),
      );
      await expectLater(picker.pick(), throwsA(isA<PlatformException>()));
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {'name': 'Ada', 'phone': ''},
      );
      await expectLater(picker.pick(), throwsA(isA<PlatformException>()));
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw MissingPluginException(),
      );
      await expectLater(picker.pick(), throwsA(isA<PlatformException>()));
    },
  );
}
