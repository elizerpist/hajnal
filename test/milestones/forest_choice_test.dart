import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';

void main() {
  test('FNV-1a v1 selects deterministic typed variants', () {
    final straight = ForestChoice.placement(42, 1, 5, 6, TileType.straight);
    expect(straight.seed, 3471939920);
    expect(straight.variantId, 'straight_pines');
    final curve = ForestChoice.placement(42, 2, 5, 6, TileType.curve);
    expect(curve.seed, 1272255412);
    expect(curve.variantId, 'curve_reeds');
    final tee = ForestChoice.placement(42, 3, 5, 6, TileType.tee);
    expect(tee.seed, 925538918);
    expect(tee.variantId, 'tee_waypost');
  });

  test('v15 migration is independent of board seed and serial', () {
    final straight = ForestChoice.legacy(5, 6, TileType.straight, 0);
    expect(straight.seed, 4063738644);
    expect(straight.variantId, 'straight_meadow');
    final curve = ForestChoice.legacy(6, 7, TileType.curve, 1);
    expect(curve.seed, 1354809304);
    expect(curve.variantId, 'curve_reeds');
    final tee = ForestChoice.legacy(8, 9, TileType.tee, 3);
    expect(tee.seed, 1360643007);
    expect(tee.variantId, 'tee_glade');
  });
}
