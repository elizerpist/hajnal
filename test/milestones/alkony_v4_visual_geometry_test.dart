import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

void main() {
  testWidgets('inspect retained land topology at the visual fixture seams', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(ForestCatalog.load))!;
    final roads = ForestGeometry(catalog, const [
      ForestPiece(Cell(4, 4), 'straight_meadow'),
      ForestPiece(Cell(5, 4), 'straight_pines'),
      ForestPiece(Cell(6, 4), 'straight_gorge'),
      ForestPiece(Cell(4, 5), 'curve_meadow'),
      ForestPiece(Cell(5, 5), 'curve_fern'),
      ForestPiece(Cell(6, 5), 'curve_reeds'),
      ForestPiece(Cell(4, 6), 'tee_glade'),
      ForestPiece(Cell(5, 6), 'tee_spring'),
      ForestPiece(Cell(6, 6), 'tee_waypost'),
    ]);
    final neighbours = ForestGeometry(catalog, const [
      ForestPiece(Cell(4, 4), 'leghajokikoto_3x3'),
      ForestPiece(Cell(7, 4), 'vampirkastely_3x3'),
      ForestPiece(Cell(10, 4), 'holdsteg_3x3'),
      ForestPiece(Cell(9, 7), 'straight_gorge'),
    ]);
    bool dry(ForestGeometry geometry, Offset point) =>
        geometry.land.contains(point * 128);
    bool dryInterior(ForestGeometry geometry, Offset point) => [
      const Offset(-.015, 0),
      const Offset(.015, 0),
      const Offset(0, -.015),
      const Offset(0, .015),
    ].every((offset) => dry(geometry, point + offset));

    expect(
      dryInterior(roads, const Offset(5, 5)),
      isTrue,
      reason: 'four-road corner has a genuine dry interior',
    );
    expect(
      dryInterior(roads, const Offset(5, 4.5)),
      isTrue,
      reason: 'road centreline crosses the dry seam',
    );
    expect(
      dry(roads, const Offset(5.123, 4.813)),
      isFalse,
      reason: 'purple outer-edge sample is real water',
    );
    expect(dry(roads, const Offset(5.166, 4.827)), isTrue);
    expect(
      dryInterior(roads, const Offset(5.166, 4.827)),
      isFalse,
      reason: 'the other purple sample lies in the two-pixel antialias edge',
    );
    expect(
      dry(neighbours, const Offset(7, 5)),
      isFalse,
      reason: 'upper station gap is real water',
    );
    expect(
      dryInterior(neighbours, const Offset(7, 5.5)),
      isTrue,
      reason: 'station connector is genuinely dry',
    );
    for (final point in [
      const Offset(9.5, 7.2),
      const Offset(9.5, 7.8),
      const Offset(12.8, 5.3),
    ]) {
      expect(
        dry(neighbours, point),
        isFalse,
        reason: 'bridge and Holdsteg water must stay open at $point',
      );
    }
  });
}
