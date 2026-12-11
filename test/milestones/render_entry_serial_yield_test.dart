import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/serial_preparation.dart';

void main() {
  test('synchronous jobs yield to an event turn between items', () async {
    final events = <String>[];
    Timer.run(() => events.add('event'));
    await prepareSerially(
      [1, 2],
      (item) async => events.add('$item'),
      () => true,
    );
    expect(events, ['1', 'event', '2']);
  });

  test('cancellation during the yield stops subsequent jobs', () async {
    final events = <int>[];
    var current = true;
    Timer.run(() => current = false);
    await prepareSerially(
      [1, 2],
      (item) async => events.add(item),
      () => current,
    );
    expect(events, [1]);
  });
}
