import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/reset/data/platform_reset_marker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hu.elizerpist.hajnal/reset_marker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'uses the native durable marker and can be created or cleared repeatedly',
    () async {
      var markerExists = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'exists':
            return markerExists;
          case 'create':
            markerExists = true;
            return null;
          case 'clear':
            markerExists = false;
            return null;
          default:
            throw MissingPluginException();
        }
      });
      final marker = PlatformResetMarker();
      expect(await marker.exists(), isFalse);
      await marker.create();
      await marker.create();
      expect(await marker.exists(), isTrue);
      await marker.clear();
      await marker.clear();
      expect(await marker.exists(), isFalse);
    },
  );

  test('propagates platform errors and rejects unknown marker state', () async {
    final marker = PlatformResetMarker();
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'disk'),
    );
    await expectLater(marker.create(), throwsA(isA<PlatformException>()));
    await expectLater(marker.clear(), throwsA(isA<PlatformException>()));
    await expectLater(marker.exists(), throwsA(isA<PlatformException>()));
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    await expectLater(marker.exists(), throwsA(isA<StateError>()));
  });
}
