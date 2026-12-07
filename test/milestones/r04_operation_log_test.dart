import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  test('a matching target is successful only after its road was submitted', () {
    final log = BoardDiagnostics()..startAutomatic({'appSha': 'test'});
    final op = log.accept('place');
    log.event(
      'controller',
      'confirm',
      op: op,
      data: {
        'cell': [4, 7],
      },
    );
    log.event(
      'controller',
      'published',
      op: op,
      data: {'worldRevision': 2, 'cameraRevision': 1, 'editRevision': 3},
    );
    void frame(List<Map<String, Object?>> draws, {int revision = 2}) =>
        log.submittedFrame(
          worldRevision: revision,
          cameraRevision: 1,
          editRevision: 3,
          roads: 1,
          stations: 0,
          draws: draws,
        );
    frame([]);
    expect(log.operationLines.single, isNot(contains('rajz beadva')));
    frame([
      {
        'cell': <int>[4, 7],
        'kind': 'road',
        'asset': 'road.svg',
        'preview': false,
      },
    ], revision: 1);
    expect(log.operationLines.single, isNot(contains('rajz beadva')));
    frame([
      {
        'cell': <int>[4, 7],
        'kind': 'road',
        'asset': 'road.svg',
        'preview': false,
      },
    ]);
    expect(log.operationLines.single, contains('rajz beadva'));
    final done = log.shortReport;
    frame([]);
    expect(log.shortReport, done);
    log.dispose();
  });

  test(
    'a missing target asset records failure and cannot later become success',
    () {
      final log = BoardDiagnostics()..startAutomatic({'appSha': 'test'});
      final op = log.accept('deploy_station');
      log.event(
        'controller',
        'station_placed',
        op: op,
        data: {
          'cell': [3, 5],
        },
      );
      log.event(
        'controller',
        'published',
        op: op,
        data: {'worldRevision': 1, 'cameraRevision': 0, 'editRevision': 0},
      );
      log.assetFailed([3, 5], 'station.svg');
      expect(log.operationLines.single, contains('assethiba'));
      log.submittedFrame(
        worldRevision: 1,
        cameraRevision: 0,
        editRevision: 0,
        roads: 0,
        stations: 1,
        draws: [
          {
            'cell': <int>[3, 5],
            'kind': 'station',
            'asset': 'station.svg',
            'preview': false,
          },
        ],
      );
      expect(log.operationLines.single, isNot(contains('rajz beadva')));
      log.dispose();
    },
  );

  test('finished operations stay bounded and idle paint produces no row', () {
    final log = BoardDiagnostics()..startAutomatic({'appSha': 'test'});
    for (var i = 0; i < 40; i++) {
      final op = log.accept('panel_open');
      log.event(
        'panel',
        'first_usable_frame',
        op: op,
        data: {'result': 'használható'},
      );
    }
    expect(log.operationLines, hasLength(32));
    final before = log.shortReport;
    log.event('paint', 'hud_boundary');
    log.event('frame', 'timing_unpaired');
    expect(log.shortReport, before);
    expect(utf8.encode(before).length, lessThanOrEqualTo(8192));
    log.dispose();
  });

  test('completed stock and selection commands do not remain in progress', () {
    final log = BoardDiagnostics()..startAutomatic({'appSha': 'test'});
    final stock = log.accept('add_stock');
    log.event(
      'controller',
      'stock_requested',
      op: stock,
      data: {'type': 'straight', 'before': 1},
    );
    log.event('store', 'stock_saved', op: stock);
    log.event('store', 'load_end', op: stock, data: {'selectedStock': 2});
    expect(log.operationLines.single, contains('készlet frissítve'));
    expect(log.operationLines.single, contains('straight: 1 → 2 · mentve'));
    final selection = log.accept('select_type');
    log.event('controller', 'applied', op: selection, data: {'target': null});
    expect(log.operationLines.last, contains('kiválasztva'));
    expect(log.operationLines, everyElement(isNot(contains('folyamatban'))));
    log.dispose();
  });
}
