import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';

class Recovery implements RecoveryStore {
  final events = StreamController<ActiveRecovery?>();
  @override
  Stream<ActiveRecovery?> watchStart() => events.stream;
  @override
  Future<void> initialize(DateTime date, DateTime now) async {}
  @override
  Future<void> correctStart(int id, DateTime date, DateTime now) async {}
}

void main() {
  test(
    'fresh services cannot be declared ready before the first database state',
    () async {
      final recovery = Recovery();
      final controller = BootstrapController(recovery, DateTime.now);
      var ready = false;
      final pending = controller.waitUntilReady().then((_) {
        ready = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(ready, isFalse);
      recovery.events.add(null);
      await pending;
      expect(ready, isTrue);
      await controller.close();
      controller.dispose();
      await recovery.events.close();
    },
  );
  test('initial recovery error prevents fresh-service validation', () async {
    final recovery = Recovery();
    final controller = BootstrapController(recovery, DateTime.now);
    final pending = controller.waitUntilReady();
    recovery.events.addError(StateError('database unavailable'));
    await expectLater(pending, throwsStateError);
    await controller.close();
    controller.dispose();
    await recovery.events.close();
  });
}
