import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/platform/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';

void main() {
  test('opens dialer and SMS for the chosen number', () async {
    final calls = <Uri>[];
    final actions = PlatformContactActions(
      launcher: (uri) async {
        calls.add(uri);
        return true;
      },
    );
    expect(await actions.call(' +36 123 '), ContactActionResult.opened);
    expect(await actions.sms('+36 123'), ContactActionResult.opened);
    expect(calls.map((uri) => uri.scheme), ['tel', 'sms']);
    expect(calls.map((uri) => Uri.decodeComponent(uri.path)), [
      '+36 123',
      '+36 123',
    ]);
  });
  test('missing number and unavailable app return distinct failures', () async {
    var calls = 0;
    final actions = PlatformContactActions(
      launcher: (_) async {
        calls++;
        return false;
      },
    );
    expect(await actions.call('  '), ContactActionResult.missingNumber);
    expect(calls, 0);
    expect(await actions.sms('123'), ContactActionResult.unavailable);
    final failing = PlatformContactActions(
      launcher: (_) async => throw StateError('unavailable'),
    );
    expect(await failing.call('123'), ContactActionResult.unavailable);
  });
}
