import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  test('placement tracing ignores idle and unrelated operations', () {
    final log = BoardDiagnostics()..startPlacementTrace({'appSha': 'test'});
    expect(log.pointerDown('pan', 1, Duration.zero, {}), isNull);
    expect(log.accept('zoom'), isNull);
    log.event('paint', 'world_boundary');
    expect(log.operationLines, isEmpty);
    expect(log.needsDrawReport, isFalse);
    log.dispose();
  });

  test('actual tap follows committed revision to submitted asset', () async {
    final log = BoardDiagnostics()..startPlacementTrace({'appSha': 'test'});
    final op = log.pointerDown('place', 1, Duration.zero, {'theme': 'Régi'});
    log.pointerUp(1, const Duration(milliseconds: 1));
    expect(log.accept('place'), op);
    log.event(
      'controller',
      'confirm',
      op: op,
      data: {
        'cell': <int>[2, 3],
      },
    );
    log.event(
      'controller',
      'published',
      op: op,
      data: {'worldRevision': 2, 'cameraRevision': 1, 'editRevision': 3},
    );
    log.submittedFrame(
      worldRevision: 1,
      cameraRevision: 1,
      editRevision: 3,
      roads: 20,
      stations: 1,
      draws: [
        {
          'cell': <int>[2, 3],
          'kind': 'road',
          'asset': 'stale.svg',
          'preview': false,
        },
      ],
    );
    expect(log.shortReport, isNot(contains('rajz beadva')));
    log.submittedFrame(
      worldRevision: 2,
      cameraRevision: 1,
      editRevision: 3,
      roads: 20,
      stations: 1,
      draws: [
        {
          'cell': <int>[2, 3],
          'kind': 'road',
          'asset': 'road.svg',
          'preview': false,
        },
      ],
    );
    expect(log.shortReport, contains('road.svg'));
    expect(log.shortReport, contains('rev=2'));
    expect(log.shortReport, contains('Régi'));
    expect(log.shortReport, contains('rajz beadva'));
    final before = log.shortReport;
    await Future<void>.delayed(Duration.zero);
    expect(log.shortReport, before);
    log.dispose();
  });
}
