import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';

void main() {
  for (final valid in [false, true]) {
    test(
      'publish/frame pairs require time and all three revisions ($valid)',
      () {
        final trace = BoardDiagnostics();
        addTearDown(trace.dispose);
        trace.startLagCapture({});
        final op = trace.accept('place');
        void row(String stage, int us, int world, int camera, int? edit) =>
            trace.event(
              'test',
              stage,
              op: op,
              data: {
                'us': us,
                'worldRevision': world,
                'cameraRevision': camera,
                'editRevision': ?edit,
              },
            );
        row('frame_begin', 500, 7, 3, 4);
        row('published', 1000, 7, 3, 4);
        row('frame_begin', 1100, 6, 3, 4);
        row('frame_begin', 1150, 7, 2, 4);
        row('frame_begin', 1200, 7, 3, 3);
        row('frame_begin', 1250, 7, 3, null);
        if (valid) row('frame_begin', 1320, 7, 3, 4);
        final result = (jsonDecode(trace.report)['operations'] as List).single;
        expect(result['publish_to_board_us'], valid ? 320 : null);
      },
    );
  }
  for (final preparation in [false, true]) {
    for (final valid in [false, true]) {
      test(
        'target draw uses only a matching post-publish paint, preparation=$preparation valid=$valid',
        () {
          final trace = BoardDiagnostics();
          addTearDown(trace.dispose);
          trace.startLagCapture({});
          final op = trace.accept('deploy_station')!;
          final paintOp = preparation ? op + 100 : op;
          trace.event(
            'controller',
            'published',
            op: op,
            data: {
              'us': 1000,
              'worldRevision': 7,
              'cameraRevision': 3,
              'editRevision': 4,
            },
          );
          trace.event(
            'controller',
            'station_placed',
            op: op,
            data: {
              'cell': [2, 2],
              'extent': 3,
            },
          );
          void paint(int owner, int draw, int world, int camera, int? edit) =>
              trace.event(
                'renderer',
                'paint_counts',
                op: owner,
                data: {
                  'us': 2000,
                  'draw_submit_us': draw,
                  'worldRevision': world,
                  'cameraRevision': camera,
                  'editRevision': ?edit,
                },
              );
          paint(paintOp, 800, 7, 3, 4);
          paint(paintOp, 1100, 6, 3, 4);
          paint(paintOp, 1200, 7, 2, 4);
          paint(paintOp, 1300, 7, 3, 3);
          paint(paintOp, 1400, 7, 3, null);
          if (valid) paint(paintOp, 1500, 7, 3, 4);
          if (preparation && valid) paint(op, 1450, 7, 3, 4);
          paint(op, 1700, 6, 3, 4);
          trace.submittedFrame(
            preparationOperation: paintOp,
            worldRevision: 7,
            cameraRevision: 3,
            editRevision: 4,
            roads: 8,
            stations: 4,
            draws: [
              {
                'cell': [2, 2],
                'kind': 'station',
                'asset': 'station.svg',
              },
            ],
          );
          final draw = trace.capture.singleWhere(
            (row) => row['op'] == op && row['stage'] == 'draw_submitted',
          );
          expect(draw['draw_us'], valid ? 1500 : null);
        },
      );
    }
  }
}
