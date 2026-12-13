import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/walkable_path/application/walk_diagnostics.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_diagnostics_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('hybrid report snapshots map, viewport, density and cache gauges', () {
    final counters = <String, int>{'movement_tick': 0, 'active_bytes': 10};
    final context = <String, Object?>{
      'map': 'alkony36',
      'viewport': '412×892',
      'dpr': 3.0,
      'zoom': 4.0,
      'desired_density': 12.0,
      'used_density': 16,
    };
    final diagnostics = WalkDiagnostics(
      () => counters,
      contextData: () => context,
    );
    diagnostics.firstUsableMs = 321;
    diagnostics.openingCounters = {'decode': 4};
    diagnostics.start('meleg séta', 120);
    counters.addAll({'movement_tick': 3, 'active_bytes': 24, 'peak_bytes': 40});
    context['zoom'] = 3.0;
    diagnostics.stop();
    context['map'] = 'alkony37';
    expect(diagnostics.startContext['zoom'], 4.0);
    expect(diagnostics.endContext['zoom'], 3.0);
    expect(diagnostics.endContext['map'], 'alkony36');
    expect(diagnostics.delta['movement_tick'], 3);
    final report = diagnostics.report();
    for (final expected in [
      'hibrid profile',
      'alkony36',
      '412×892',
      'desired_density: 12.0',
      'used_density: 16',
      'active_bytes: 24',
      'peak_bytes: 40',
      '321 ms',
      'decode: 4',
      'UI: n=0',
      'Raster: n=0',
      'nincs frame-minta',
    ]) {
      expect(report, contains(expected));
    }
    expect(report, isNot(contains('teljesen vektoros')));
    diagnostics.dispose();
  });

  test('manual labels are validated by actual movement and camera events', () {
    final counters = <String, int>{};
    final diagnostics = WalkDiagnostics(() => counters);
    String capture(String label, Map<String, int> events) {
      diagnostics.start(label, 60);
      for (final e in events.entries) {
        counters[e.key] = (counters[e.key] ?? 0) + e.value;
      }
      diagnostics.stop();
      return diagnostics.operationValidation;
    }

    expect(capture('meleg séta', {}), contains('nincs esemény'));
    expect(capture('meleg séta', {'movement_tick': 2}), 'megfelelő');
    expect(
      capture('meleg séta', {
        'pan_event': 1,
        'camera_event': 1,
        'movement_tick': 1,
      }),
      contains('kevert'),
    );
    expect(
      capture('meleg húzás', {'pan_event': 2, 'camera_event': 2}),
      'megfelelő',
    );
    expect(
      capture('meleg húzás', {'pinch_event': 1, 'camera_event': 1}),
      contains('érvénytelen'),
    );
    expect(
      capture('meleg csippentés', {
        'pinch_event': 2,
        'pan_event': 1,
        'camera_event': 2,
      }),
      'megfelelő',
    );
    expect(
      capture('meleg húzás+séta', {
        'pan_event': 1,
        'camera_event': 1,
        'camera_during_movement': 1,
        'pan_during_movement': 1,
        'movement_tick': 3,
      }),
      'megfelelő',
    );
    expect(
      capture('ismeretlen', {'movement_tick': 1}),
      contains('érvénytelen'),
    );
    diagnostics.dispose();
  });

  test('combined capture requires camera events during actual movement', () {
    final counters = <String, int>{};
    final diagnostics = WalkDiagnostics(() => counters);
    diagnostics.start('meleg húzás+séta', 60);
    // Pan first and walk later in the same window is not a combined control.
    counters.addAll({'camera_event': 2, 'pan_event': 2, 'movement_tick': 3});
    diagnostics.stop();
    expect(diagnostics.operationValidation, contains('érvénytelen'));

    diagnostics.start('meleg húzás+séta', 60);
    counters.addAll({
      'camera_event': 3,
      'pan_event': 3,
      'movement_tick': 4,
      'camera_during_movement': 1,
      'pan_during_movement': 1,
    });
    diagnostics.stop();
    expect(diagnostics.operationValidation, 'megfelelő');

    diagnostics.start('meleg húzás+séta', 60);
    counters['camera_during_movement'] = 0;
    diagnostics.stop();
    expect(diagnostics.operationValidation, contains('számláló visszaállt'));
    diagnostics.dispose();
  });

  test('zoom during walk and later pan is not simultaneous pan and walk', () {
    final counters = <String, int>{};
    final diagnostics = WalkDiagnostics(() => counters);
    diagnostics.start('meleg húzás+séta', 60);
    counters.addAll({
      'camera_event': 2,
      'pan_event': 1,
      'movement_tick': 3,
      'camera_during_movement': 1,
      'pan_during_movement': 0,
    });
    diagnostics.stop();
    expect(diagnostics.operationValidation, contains('érvénytelen'));

    diagnostics.start('meleg húzás+séta', 60);
    counters.addAll({
      'camera_event': 3,
      'pan_event': 2,
      'movement_tick': 4,
      'camera_during_movement': 2,
      'pan_during_movement': 1,
    });
    diagnostics.stop();
    expect(diagnostics.operationValidation, 'megfelelő');

    diagnostics.start('meleg húzás+séta', 60);
    counters['pan_during_movement'] = 0;
    diagnostics.stop();
    expect(diagnostics.operationValidation, contains('számláló visszaállt'));
    diagnostics.dispose();
  });

  test(
    'map switch marks mixed window and bounded load histories retain maps',
    () {
      var map = 'alkony36';
      final counters = <String, int>{'movement_tick': 0};
      final diagnostics = WalkDiagnostics(
        () => counters,
        contextData: () => {'map': map},
      );
      diagnostics.start('meleg séta', 120);
      counters['movement_tick'] = 1;
      diagnostics.recordSwitch('alkony37', 87);
      map = 'alkony37';
      diagnostics.stop();
      expect(diagnostics.operationValidation, contains('kevert'));
      expect(diagnostics.report(), contains('alkony37: 87 ms'));
      for (var i = 0; i < 40; i++) {
        diagnostics.recordCold(i.isEven ? 'alkony36' : 'alkony37', i);
        diagnostics.recordSwitch('alkony36', i);
      }
      expect(diagnostics.switches.length, 32);
      expect(diagnostics.coldAreas.length, 32);
      expect(diagnostics.coldAreas.first.milliseconds, 8);
      expect(diagnostics.coldAreas.last.map, 'alkony37');
      expect(() => diagnostics.recordCold('alkony36', -1), throwsArgumentError);
      expect(() => diagnostics.recordSwitch('', 1), throwsArgumentError);
      diagnostics.dispose();
    },
  );

  test('closed capture identity stays frozen through later switches', () {
    final counters = <String, int>{'movement_tick': 0};
    final diagnostics = WalkDiagnostics(() => counters);
    diagnostics.start('meleg séta', 60);
    counters['movement_tick'] = 1;
    diagnostics.stop();
    diagnostics.recordSwitch('alkony37', 87);
    expect(diagnostics.operationValidation, 'megfelelő');

    diagnostics.start('meleg séta', 60);
    diagnostics.recordSwitch('alkony36', 31);
    diagnostics.recordSwitch('alkony37', 42);
    diagnostics.stop();
    expect(diagnostics.operationValidation, contains('kevert'));
    diagnostics.dispose();
  });

  testWidgets('bounded engine timings preserve p50/p95 and loss reporting', (
    tester,
  ) async {
    var ticks = 0;
    final diagnostics = WalkDiagnostics(() => {'movement_tick': ticks});
    diagnostics.start('meleg séta', 120);
    ticks++;
    final frame = ui.FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: 10000,
      rasterStart: 10000,
      rasterFinish: 30000,
      rasterFinishWallTime: DateTime.now().microsecondsSinceEpoch + 30000,
      frameNumber: 1,
    );
    tester.platformDispatcher.onReportTimings!(List.filled(4097, frame));
    diagnostics.stop();
    final report = diagnostics.report();
    expect(report, contains('UI: n=4096, p50=10.00 ms, p95=10.00 ms'));
    expect(report, contains('Raster: n=4096, p50=20.00 ms, p95=20.00 ms'));
    expect(report, contains('>8.33 ms: 4096/4096 (100.0%)'));
    expect(report, contains('egymás után max=4096'));
    expect(diagnostics.dropped, 1);
    diagnostics.dispose();
  });

  testWidgets(
    'dialog closes completely before capture and reopening stops it',
    (tester) async {
      final diagnostics = WalkDiagnostics(() => {});
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWalkDiagnostics(context, diagnostics),
                child: const Text('diagnosztika'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('diagnosztika'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Mérés indítása'));
      await tester.tap(find.text('Mérés indítása'));
      expect(diagnostics.running, isFalse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(diagnostics.running, isFalse);
      await tester.pumpAndSettle();
      expect(diagnostics.running, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('diagnosztika'));
      expect(diagnostics.running, isFalse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bezárás'));
      await tester.pumpAndSettle();
      expect(diagnostics.running, isFalse);
      diagnostics.dispose();
    },
  );
}
