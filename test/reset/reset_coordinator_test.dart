import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/reset/application/reset_coordinator.dart';
import 'package:hajnal/core/reset/application/reset_marker.dart';

class Marker implements ResetMarker {
  bool pending = false;
  bool failCreate = false;
  bool failClear = false;
  final events = <String>[];
  @override
  Future<void> create() async {
    events.add('marker');
    if (failCreate) throw StateError('marker');
    pending = true;
  }

  @override
  Future<bool> exists() async => pending;
  @override
  Future<void> clear() async {
    events.add('clear');
    if (failClear) throw StateError('clear');
    pending = false;
  }
}

void main() {
  test('marker precedes close, deletion and fresh initialization', () async {
    final marker = Marker();
    final c = ResetCoordinator<int>(
      marker: marker,
      quiesce: () async {
        marker.events.add('close');
      },
      erase: () async {
        expect(marker.pending, isTrue);
        marker.events.add('erase');
      },
      reopen: () async {
        marker.events.add('open');
        return 1;
      },
      closeOpened: (_) async {},
    );
    expect(await c.start(), 1);
    expect(marker.events, ['marker', 'close', 'erase', 'open', 'clear']);
    expect(marker.pending, isFalse);
  });
  test('marker failure cannot delete anything', () async {
    final marker = Marker()..failCreate = true;
    final c = ResetCoordinator<int>(
      marker: marker,
      quiesce: () async {
        fail('closed');
      },
      erase: () async {
        fail('erased');
      },
      reopen: () async => 1,
      closeOpened: (_) async {},
    );
    await expectLater(c.start(), throwsStateError);
    expect(marker.pending, isFalse);
  });
  test('interrupted reset resumes before database opens', () async {
    final marker = Marker();
    var fail = true;
    ResetCoordinator<int> coordinator() => ResetCoordinator<int>(
      marker: marker,
      quiesce: () async {
        marker.events.add('close');
      },
      erase: () async {
        marker.events.add('erase');
        if (fail) throw StateError('interrupted');
      },
      reopen: () async {
        marker.events.add('open');
        return 2;
      },
      closeOpened: (_) async {},
    );
    await expectLater(coordinator().start(), throwsStateError);
    expect(marker.pending, isTrue);
    fail = false;
    expect(await coordinator().resumeOrOpen(), 2);
    expect(marker.events, [
      'marker',
      'close',
      'erase',
      'close',
      'erase',
      'open',
      'clear',
    ]);
  });
  test('concurrent requests share one reset', () async {
    final marker = Marker();
    final block = Completer<void>();
    var erased = 0;
    final c = ResetCoordinator<int>(
      marker: marker,
      quiesce: () => block.future,
      erase: () async {
        erased++;
      },
      reopen: () async => 1,
      closeOpened: (_) async {},
    );
    final a = c.start();
    final b = c.start();
    block.complete();
    expect(await Future.wait([a, b]), [1, 1]);
    expect(erased, 1);
  });
  test('failed fresh initialization retains marker and retries', () async {
    final marker = Marker();
    var fails = true;
    final coordinator = ResetCoordinator<int>(
      marker: marker,
      quiesce: () async {},
      erase: () async {},
      reopen: () async {
        if (fails) throw StateError('open');
        return 3;
      },
      closeOpened: (_) async {},
    );
    await expectLater(coordinator.start(), throwsStateError);
    expect(marker.pending, isTrue);
    fails = false;
    expect(await coordinator.resumeOrOpen(), 3);
    expect(marker.pending, isFalse);
  });
  test('marker-clear failure closes fresh services before retry', () async {
    final marker = Marker()..failClear = true;
    var closed = 0;
    final coordinator = ResetCoordinator<int>(
      marker: marker,
      quiesce: () async {},
      erase: () async {},
      reopen: () async => 4,
      closeOpened: (_) async {
        closed++;
      },
    );
    await expectLater(coordinator.start(), throwsStateError);
    expect(closed, 1);
    expect(marker.pending, isTrue);
    marker.failClear = false;
    expect(await coordinator.resumeOrOpen(), 4);
    expect(marker.pending, isFalse);
  });
  test(
    'failed fresh validation preserves marker and closes new services',
    () async {
      final marker = Marker();
      var closed = 0;
      final coordinator = ResetCoordinator<int>(
        marker: marker,
        quiesce: () async {},
        erase: () async {},
        reopen: () async => 5,
        validateFresh: (_) async => throw StateError('fresh services'),
        closeOpened: (_) async {
          closed++;
        },
      );
      await expectLater(coordinator.start(), throwsStateError);
      expect(closed, 1);
      expect(marker.pending, isTrue);
    },
  );
  test(
    'retry closes a fresh instance whose earlier close failed before deletion',
    () async {
      final marker = Marker()..failClear = true;
      var closeFails = true;
      var erased = 0;
      final coordinator = ResetCoordinator<int>(
        marker: marker,
        quiesce: () async {},
        erase: () async {
          erased++;
        },
        reopen: () async => 5,
        closeOpened: (_) async {
          if (closeFails) throw StateError('close failed');
        },
      );
      await expectLater(coordinator.start(), throwsStateError);
      expect(marker.pending, isTrue);
      await expectLater(coordinator.start(), throwsStateError);
      expect(erased, 1, reason: 'open database must not be deleted');
      closeFails = false;
      marker.failClear = false;
      expect(await coordinator.start(), 5);
      expect(erased, 2);
    },
  );
}
