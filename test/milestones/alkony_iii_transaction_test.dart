import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';

void main() {
  test(
    'station transaction separates SQLite reads, CPU rules, writes and commit',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      await repo.load();
      await db.customStatement(
        'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (\'lookout\',2,7,1,1)',
      );
      final base = await repo.load();
      final trace = BoardDiagnostics();
      trace.startLagCapture({'appSha': 'transaction-contract'});
      expect(trace.capture, isEmpty);
      final op = trace.accept('deploy_station');
      final result = await trace.trace(
        op,
        () => repo.deployRevisioned('fenyszovo', null, base: base, size: 3),
      );
      expect(result.applied, isTrue);
      final stages = trace.capture
          .where((row) => row['op'] == op)
          .map((row) => row['stage'])
          .toList();
      final expected = [
        'transaction_begin',
        'transaction_enter',
        'command_read_begin',
        'command_read_end',
        'target_validation_begin',
        'target_validation_end',
        'candidates_begin',
        'candidates_end',
        'station_write_begin',
        'station_write_end',
        'reachability_compute_begin',
        'reachability_compute_end',
        'reachability_writes_begin',
        'reachability_writes_end',
        'revision_write_begin',
        'revision_write_end',
        'transaction_body_end',
        'transaction_end',
      ];
      var previous = -1;
      for (final stage in expected) {
        final index = stages.indexOf(stage);
        expect(
          index,
          greaterThan(previous),
          reason: 'missing or unordered $stage: $stages',
        );
        previous = index;
      }
      expect(result.state!.counts, base.counts);
      expect(result.state!.placementSerial, base.placementSerial);
      expect(result.state!.revision, base.revision + 1);
      expect(
        trace.capture.where((row) => row['stage'] == 'draw_submitted'),
        isEmpty,
        reason: 'a repository-only check must never invent a rendered frame',
      );
      trace.stop();
      trace.dispose();
      await db.close();
    },
  );
}
