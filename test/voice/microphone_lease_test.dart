import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/microphone_lease.dart';

void main() {
  test('only the holder can release a reservation', () {
    final lease = MicrophoneLease();
    final memo = lease.tryAcquire();
    expect(memo, isNotNull);
    expect(lease.tryAcquire(), isNull);
    memo!.release();
    final dictation = lease.tryAcquire();
    expect(dictation, isNotNull);
    memo.release();
    expect(lease.tryAcquire(), isNull);
    dictation!.release();
    expect(lease.tryAcquire(), isNotNull);
  });
}
