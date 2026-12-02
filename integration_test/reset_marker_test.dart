import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:hajnal/core/reset/data/platform_reset_marker.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native reset marker is durable and idempotent', (tester) async {
    final marker = PlatformResetMarker();
    // Never clear a reset that was already pending before this test.
    expect(await marker.exists(), isFalse);
    try {
      await marker.create();
      await marker.create();
      expect(await PlatformResetMarker().exists(), isTrue);
      await marker.clear();
      await marker.clear();
      expect(await PlatformResetMarker().exists(), isFalse);
    } finally {
      await marker.clear();
    }
  });
}
