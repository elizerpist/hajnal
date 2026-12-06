import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  test(
    'photo outcomes terminate and distinguish visible, early, error and unknown map',
    () {
      final diagnostics = BoardDiagnostics();
      addTearDown(diagnostics.dispose);
      diagnostics.start({'appSha': 'photo-test'});
      void finish(String action, String stage) {
        final op = diagnostics.accept(action);
        diagnostics.event(
          'photo',
          action == 'photo_open' ? 'route_start' : 'close_started',
          op: op,
        );
        diagnostics.event('photo', stage, op: op);
      }

      finish('photo_open', 'image_presented');
      finish('photo_close', 'map_usable');
      finish('photo_open', 'closed_before_presented');
      finish('photo_open', 'image_error');
      finish('photo_close', 'map_frame_unknown');
      finish('photo_open', 'route_error');
      final rejected = diagnostics.accept('photo_open');
      diagnostics.event('photo', 'rejected', op: rejected);
      diagnostics.stop();
      final report = jsonDecode(diagnostics.report) as Map<String, dynamic>;
      final operations = (report['operations'] as List)
          .cast<Map<String, dynamic>>();
      expect(operations.map((operation) => operation['result']), [
        'presented',
        'map_usable',
        'closed_before_presented',
        'image_error',
        'map_frame_unknown',
        'route_error',
        'rejected',
      ]);
      expect(
        diagnostics.capture.where((event) => event['stage'] == 'unfinished'),
        isEmpty,
      );
      expect(operations[4]['close_to_map_usable_us'], isNull);
      expect(operations[4]['close_to_map_frame_unknown_us'], isNotNull);
    },
  );
  test('photo completion survives a saturated operation detail buffer', () {
    final diagnostics = BoardDiagnostics();
    addTearDown(diagnostics.dispose);
    diagnostics.start({});
    final op = diagnostics.accept('photo_open');
    for (var i = 0; i < 80; i++) {
      diagnostics.event('photo', 'detail', op: op);
    }
    diagnostics.event('photo', 'image_presented', op: op);
    diagnostics.stop();
    final report = jsonDecode(diagnostics.report) as Map<String, dynamic>;
    final operation = (report['operations'] as List).single as Map;
    expect(operation['result'], 'presented');
    expect(
      diagnostics.capture.where((event) => event['stage'] == 'unfinished'),
      isEmpty,
    );
    expect(report['operationDetailsDropped'], greaterThan(0));
  });
}
