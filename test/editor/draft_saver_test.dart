import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/application/draft_saver.dart';

void main() {
  test('coalesces revisions and serializes writes', () async {
    final first = Completer<void>();
    final writes = <int>[];
    final saver = DraftSaver<int>((value) async {
      writes.add(value);
      if (value == 1) await first.future;
    });
    saver.schedule(1);
    final flushing = saver.flush();
    await Future<void>.delayed(Duration.zero);
    saver.schedule(2);
    saver.schedule(3);
    first.complete();
    await flushing;
    await saver.flush();
    expect(writes, [1, 3]);
    saver.dispose();
  });

  test('failed latest revision stays available for retry', () async {
    var fail = true;
    final writes = <int>[];
    final saver = DraftSaver<int>((value) async {
      if (fail) throw StateError('offline');
      writes.add(value);
    });
    saver.schedule(7);
    expect(await saver.flush(), isFalse);
    fail = false;
    expect(await saver.flush(), isTrue);
    expect(writes, [7]);
    saver.dispose();
  });
}
