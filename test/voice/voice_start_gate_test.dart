import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_start_gate.dart';

void main() {
  test('stuck native start times out and can be awaited again', () async {
    final gate = VoiceStartGate();
    final start = Completer<void>();
    gate.track(start.future);
    await expectLater(
      gate.settled(timeout: Duration.zero),
      throwsA(isA<TimeoutException>()),
    );
    start.complete();
    await gate.settled(timeout: const Duration(seconds: 1));
  });

  test('cancelled gate waits for late native start before stopping', () async {
    final gate = VoiceStartGate();
    final start = Completer<void>();
    var stopped = false;
    gate.track(start.future);
    gate.cancel();
    final stop = gate.settled().then((_) => stopped = true);
    await Future<void>.delayed(Duration.zero);
    expect(stopped, isFalse);
    start.complete();
    await stop;
    expect(stopped, isTrue);
  });

  test(
    'native error before start acknowledgement rejects the attempt',
    () async {
      final gate = VoiceStartGate();
      gate.nativeError();
      gate.acknowledge();
      expect(
        await gate.result(const Duration(seconds: 1)),
        VoiceStartResult.nativeError,
      );
    },
  );
  test(
    'native stop before acknowledgement rejects even after record',
    () async {
      final gate = VoiceStartGate();
      gate.nativeRecord();
      gate.nativeStop();
      gate.acknowledge();
      expect(
        await gate.result(const Duration(seconds: 1)),
        VoiceStartResult.nativeStop,
      );
    },
  );
  test(
    'acknowledgement alone is insufficient and timeout is failure',
    () async {
      final gate = VoiceStartGate()..acknowledge();
      expect(await gate.result(Duration.zero), VoiceStartResult.timeout);
    },
  );
  test(
    'record and acknowledgement are both required in either order',
    () async {
      for (final recordFirst in [true, false]) {
        final gate = VoiceStartGate();
        if (recordFirst) {
          gate.nativeRecord();
          gate.acknowledge();
        } else {
          gate.acknowledge();
          gate.nativeRecord();
        }
        expect(
          await gate.result(const Duration(seconds: 1)),
          VoiceStartResult.confirmed,
        );
      }
    },
  );
}
