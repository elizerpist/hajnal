import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';

void main() {
  test(
    'failed legacy reclaim retains rollback, user message and exception stack',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final store = WaterBoardRepository(db);
      await store.load();
      await db.customStatement(
        'INSERT INTO water_tiles ("column","row",type,turns,variant_id,visual_seed) '
        "VALUES (4,6,'straight',0,'straight_meadow',0), (7,9,'curve',1,'curve_meadow',0)",
      );
      await db.customStatement(
        'UPDATE water_game SET legacy_recovery_required=1 WHERE id=1',
      );
      await db.customStatement(
        "CREATE TRIGGER reject_reclaim BEFORE DELETE ON water_tiles BEGIN SELECT RAISE(ABORT, 'recovery_test_failure'); END",
      );
      final controller = WaterController(store);
      await controller.refresh();
      expect(controller.incompatible, isTrue);
      final before = controller.state!;
      final originalDebugPrint = debugPrint;
      final printed = <String>[];
      debugPrint = (String? value, {int? wrapWidth}) =>
          printed.add(value ?? '');
      addTearDown(() => debugPrint = originalDebugPrint);

      await controller.reclaim();
      expect(controller.message, 'Nem sikerült menteni. Próbáld újra.');
      expect(controller.saving, isFalse);
      expect(controller.state!.tiles, hasLength(2));
      expect(controller.state!.counts, before.counts);
      expect(controller.state!.legacyRecoveryRequired, isTrue);
      expect(printed.join('\n'), contains('recovery_test_failure'));
      expect(printed.join('\n'), contains('water_board_repository.dart'));

      await db.customStatement('DROP TRIGGER reject_reclaim');
      await controller.reclaim();
      expect(controller.message, isNull);
      expect(controller.state!.tiles, isEmpty);
      expect(controller.state!.legacyRecoveryRequired, isFalse);
      expect(
        controller.state!.counts[TileType.straight],
        (before.counts[TileType.straight] ?? 0) + 1,
      );
      expect(
        controller.state!.counts[TileType.curve],
        (before.counts[TileType.curve] ?? 0) + 1,
      );
      await controller.close();
      controller.dispose();
      await db.close();
    },
  );
}
