import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/application/voice_start_gate.dart';

void main() {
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
