import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/serial_preparation.dart';

void main() {
  test('a fast batch yields at its task bound and stays serial', () async {
    final events = <String>[];
    var active = 0;
    Timer.run(() => events.add('event'));
    await prepareSerially(
      [1, 2, 3, 4, 5],
      (item) async {
        active++;
        expect(active, 1);
        await Future<void>.value();
        events.add('$item');
        active--;
      },
      () => true,
      maxTasksPerTurn: 4,
      maxWorkPerTurn: const Duration(days: 1),
    );
    expect(events, ['1', '2', '3', '4', 'event', '5']);
  });

  test('an exhausted work budget yields before the next batch task', () async {
    final events = <String>[];
    Timer.run(() => events.add('event'));
    await prepareSerially(
      [1, 2],
      (item) async => events.add('$item'),
      () => true,
      maxTasksPerTurn: 4,
      maxWorkPerTurn: Duration.zero,
    );
    expect(events, ['1', 'event', '2']);
  });

  test('cancellation in a task stops the rest of its fast batch', () async {
    final events = <int>[];
    var current = true;
    await prepareSerially(
      [1, 2, 3],
      (item) async {
        events.add(item);
        scheduleMicrotask(() => current = false);
      },
      () => current,
      maxTasksPerTurn: 4,
      maxWorkPerTurn: const Duration(days: 1),
    );
    expect(events, [1]);
  });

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
