import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';

import 'historical_board_fixture.dart';

class DelayedRepository extends WaterBoardRepository {
  DelayedRepository(super.db);
  final release = Completer<void>();
  int loads = 0;

  @override
  Future<WaterState> load() {
    loads++;
    return super.load();
  }

  @override
  Future<PlacementCommit> placeRevisioned(
    int column,
    int row,
    TileType type,
    int turns, {
    int? expectedRevision,
    WaterState? base,
  }) async {
    await release.future;
    return super.placeRevisioned(
      column,
      row,
      type,
      turns,
      expectedRevision: expectedRevision,
      base: base,
    );
  }
}

void main() {
  test(
    'confirm retains preview and publishes once without reloading',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final repository = DelayedRepository(db);
      await repository.add(TileType.straight);
      final controller = WaterController(repository);
      await controller.refresh();
      final target = controller.targets.keys.first;
      controller.select(target);
      final preview = controller.previewChoice!;
      final revision = controller.state!.revision;
      final loads = repository.loads;
      final pending = controller.confirm();
      expect(controller.saving, isTrue);
      expect(controller.target, target);
      expect(controller.previewChoice!.variantId, preview.variantId);
      await controller.confirm();
      repository.release.complete();
      await pending;
      expect(repository.loads, loads);
      expect(controller.state!.revision, revision + 1);
      expect(controller.state!.tiles.single.variantId, preview.variantId);
      expect(controller.state!.counts[TileType.straight], 0);
      expect(controller.target, isNull);
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );

  test('stale placement reconciles without consuming another tile', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final repository = DelayedRepository(db);
    await repository.add(TileType.straight);
    await repository.add(TileType.straight);
    final controller = WaterController(repository);
    await controller.refresh();
    final target = controller.targets.keys.first;
    controller.select(target);
    final pending = controller.confirm();
    final other = WaterBoardRepository(db);
    expect(
      await other.place(
        target.column,
        target.row,
        TileType.straight,
        controller.turns,
      ),
      PlaceResult.placed,
    );
    repository.release.complete();
    await pending;
    expect(controller.state!.tiles, hasLength(1));
    expect(controller.state!.counts[TileType.straight], 1);
    expect(controller.target, isNull);
    await controller.close();
    controller.dispose();
    await db.close();
  });
  test(
    'station placement, deletion and reset publish without reload',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final repository = DelayedRepository(db);
      repository.release.complete();
      final controller = WaterController(repository);
      await controller.refresh();
      final loads = repository.loads;
      await controller.deployStation('lookout');
      final station = controller.state!.lookout!;
      expect(repository.loads, loads);
      controller.selectPlaced(station.anchor);
      await controller.deleteSelection();
      expect(controller.state!.lookout, isNull);
      expect(repository.loads, loads);
      await controller.deployStation('lookout');
      await controller.reset(controller.state!.revision);
      expect(controller.state!.stations, isEmpty);
      expect(repository.loads, loads);
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
