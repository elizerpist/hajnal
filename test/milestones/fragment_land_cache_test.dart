import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only identical immutable path and clip reuse the local intersection', () {
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() => BoardMetrics.enabled = false);
    final path = Path()..addRect(const Rect.fromLTWH(0, 0, 40, 40));
    final part = ForestLandPart(path, const Rect.fromLTWH(0, 0, 20, 20));
    ForestLandFragment fragment(Offset origin, ForestLandPart component) =>
        ForestLandFragment(const Cell(2, 2), origin, [component], [], [], 0);
    final first = fragment(Offset.zero, part).land;
    final second = fragment(
      const Offset(128, 128),
      ForestLandPart(path, part.clip),
    ).land;
    expect(BoardMetrics.landClipBuilds, 1);
    expect(BoardMetrics.landClipHits, 1);
    expect(first.getBounds(), second.getBounds());
    // The returned assembly is owned by this fragment, never the shared result.
    first.addRect(const Rect.fromLTWH(100, 100, 20, 20));
    expect(fragment(Offset.zero, part).land.getBounds(), part.clip);
    final otherClip = fragment(
      Offset.zero,
      ForestLandPart(path, const Rect.fromLTWH(20, 20, 20, 20)),
    ).land;
    expect(otherClip.getBounds(), const Rect.fromLTWH(20, 20, 20, 20));
    final otherPath = fragment(
      Offset.zero,
      ForestLandPart(Path.from(path), part.clip),
    ).land;
    expect(otherPath.getBounds(), part.clip);
    expect(
      BoardMetrics.landClipBuilds,
      3,
      reason: 'different clip or path identity must recompute',
    );
  });
}
