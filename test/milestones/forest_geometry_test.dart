import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/board_metrics.dart';

void main() {
  late ForestCatalog catalog;
  setUpAll(() {
    catalog = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/forest/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    );
  });

  test('catalog retains typed variants and all station artwork', () {
    expect(catalog.artworks.length, 31);
    expect(
      catalog.artworks.keys,
      containsAll([
        'lookout_1x1',
        'lookout_2x2',
        'fenyszovo_1x1',
        'fenyszovo_2x2',
        'leghajokikoto_1x1',
        'leghajokikoto_2x2',
        'leghajokikoto_3x3',
        'viharkertesz_1x1',
        'viharkertesz_2x2',
        'viharkertesz_3x3',
        'kockavolgy_1x1',
        'kockavolgy_2x2',
        'kockavolgy_3x3',
      ]),
    );
    expect(
      catalog.artworks.keys.where(
        (key) =>
            key.startsWith('straight_') ||
            key.startsWith('curve_') ||
            key.startsWith('tee_'),
      ),
      hasLength(9),
    );
    expect(
      catalog.artworks['straight_gorge']!.ground,
      endsWith('straight_gorge.svg'),
    );
    expect(catalog.artworks['holdsteg_2x2']!.extent, 2);
    expect(catalog.artworks['holdsteg_1x1']!.cardPin, const Offset(100, 29));
    expect(catalog.artworks['holdsteg_2x2']!.cardPin, const Offset(198, 48));
  });

  test('land joins side neighbors once, diagonal alone stays water', () {
    final first = ForestPiece(const Cell(2, 2), 'straight_meadow');
    final side = ForestPiece(const Cell(3, 2), 'straight_pines');
    final diagonal = ForestPiece(const Cell(3, 3), 'curve_meadow');
    final joined = ForestGeometry(catalog, [first, side]);
    expect(joined.land.contains(const Offset(384, 2 * 128 + 36)), isTrue);
    final corner = ForestGeometry(catalog, [first, diagonal]);
    expect(corner.land.contains(const Offset(384, 384)), isFalse);
  });

  test('gorge cuts water under bridge and rotates with tile', () {
    final original = ForestGeometry(catalog, [
      ForestPiece(const Cell(2, 2), 'straight_gorge'),
    ]);
    final rotated = ForestGeometry(catalog, [
      ForestPiece(const Cell(2, 2), 'straight_gorge', turns: 1),
    ]);
    expect(
      original.land.contains(const Offset(2 * 128 + 64, 2 * 128 + 64)),
      isFalse,
    );
    expect(
      original.land.contains(const Offset(2 * 128 + 30, 2 * 128 + 64)),
      isTrue,
    );
    expect(
      rotated.land.contains(const Offset(2 * 128 + 64, 2 * 128 + 30)),
      isTrue,
    );
  });

  test('shore decorations disappear for a world neighbor outside viewport', () {
    final alone = ForestGeometry(catalog, [
      ForestPiece(const Cell(4, 4), 'straight_pines'),
    ]);
    final occupied = ForestGeometry(
      catalog,
      [ForestPiece(const Cell(4, 4), 'straight_pines')],
      occupied: {const Cell(5, 4)},
    );
    expect(
      occupied.marks.where((mark) => mark.shore).length,
      lessThan(alone.marks.where((mark) => mark.shore).length),
    );
    expect(occupied.marks.where((mark) => !mark.shore).length, 3);
  });
  test('open gorge water closes only when the world neighbor arrives', () {
    final piece = ForestPiece(const Cell(2, 2), 'straight_gorge');
    final alone = ForestGeometry(catalog, [piece]);
    final joined = ForestGeometry(
      catalog,
      [piece],
      occupied: {const Cell(2, 1)},
    );
    const port = Offset(2 * 128 + 64, 2 * 128 + 6);
    expect(alone.land.contains(port), isFalse);
    expect(joined.land.contains(port), isTrue);
  });

  test('the dock timber gate remains water when an east neighbor arrives', () {
    final scene = ForestGeometry(
      catalog,
      [ForestPiece(const Cell(3, 3), 'holdsteg_1x1')],
      occupied: {const Cell(4, 3)},
    );
    expect(
      scene.land.contains(const Offset(3 * 128 + 120, 3 * 128 + 64)),
      isFalse,
    );
  });

  test(
    'upright tree pin follows tile rotation and both camera projections',
    () {
      final scene = ForestGeometry(catalog, [
        ForestPiece(const Cell(4, 4), 'straight_pines', turns: 1),
      ]);
      final tree = scene.marks.firstWhere((mark) => !mark.shore);
      expect(tree.worldPin.dx, closeTo(4 * 128 + 80, .0001));
      expect(tree.worldPin.dy, closeTo(4 * 128 + 34, .0001));
      for (final projection in [
        BoardProjection.flat(),
        BoardProjection.perspective(),
      ]) {
        final props = forestProjectedProps(
          scene,
          const Cell(3, 3),
          projection,
          350,
        );
        final projected = props.firstWhere(
          (prop) => identical(prop.mark, tree),
        );
        final local = Offset((1 + 80 / 128) / 7, (1 + 34 / 128) / 7);
        final foot = projection.project(local) * 350;
        final scale = projection.uprightScale(local, 350) * tree.scale;
        expect(
          projected.bounds.left + tree.sprite.pin.dx * scale,
          closeTo(foot.dx, .0001),
        );
        expect(
          projected.bounds.top + tree.sprite.pin.dy * scale,
          closeTo(foot.dy, .0001),
        );
      }
    },
  );

  test('world edge variation is deterministic and depends on saved seed', () {
    List<Offset> sample(int seed) {
      final scene = ForestGeometry(catalog, [
        ForestPiece(const Cell(4, 4), 'straight_pines', seed: seed),
      ]);
      return [
        for (final metric in scene.land.computeMetrics())
          for (var distance = 0.0; distance < metric.length; distance += 20)
            metric.getTangentForOffset(distance)!.position,
      ];
    }

    expect(sample(42), sample(42));
    expect(sample(42), isNot(sample(43)));
  });
  test(
    'geometry cache ignores camera but includes seed, art and occupancy',
    () {
      final cache = ForestBlockCache();
      final pieces = [
        ForestPiece(const Cell(4, 4), 'straight_pines', seed: 42),
      ];
      final scene = cache.resolve(
        catalog,
        pieces,
        occupied: {const Cell(3, 4)},
      );
      expect(
        identical(
          scene,
          cache.resolve(catalog, pieces, occupied: {const Cell(3, 4)}),
        ),
        isTrue,
      );
      expect(
        identical(
          scene,
          cache.resolve(catalog, pieces, occupied: {const Cell(3, 5)}),
        ),
        isFalse,
      );
      expect(
        identical(
          scene,
          cache.resolve(
            catalog,
            [ForestPiece(const Cell(4, 4), 'straight_pines', seed: 43)],
            occupied: {const Cell(3, 4)},
          ),
        ),
        isFalse,
      );
    },
  );
  test(
    'all catalog road variants keep the canonical gate mask in all rotations',
    () {
      final raw =
          jsonDecode(
                File(
                  'assets/artwork/milestones/forest/catalog.json',
                ).readAsStringSync(),
              )
              as Map;
      for (final item in raw['tiles'] as List) {
        final tile = item as Map;
        final type = TileType.values.byName(tile['type'] as String);
        var actual = tile['zeroMask'] as int;
        for (var turn = 0; turn < 4; turn++) {
          expect(
            actual,
            PathRules.mask(type, turn),
            reason: '${tile['id']} turn $turn',
          );
          actual = ((actual << 1) | (actual >> 3)) & 15;
        }
      }
    },
  );
  test('large dock decorations use the nearest affected edge cell', () {
    final piece = ForestPiece(const Cell(4, 4), 'holdsteg_2x2');
    final alone = ForestGeometry(catalog, [piece]);
    final lowerEast = ForestGeometry(
      catalog,
      [piece],
      occupied: {const Cell(6, 5)},
    );
    bool hasLowerRight(ForestGeometry scene) => scene.marks.any(
      (mark) =>
          mark.shore &&
          (mark.worldPin.dx - (4 * 128 + 207.05)).abs() < .01 &&
          (mark.worldPin.dy - (4 * 128 + 225.35)).abs() < .01,
    );
    expect(hasLowerRight(alone), isTrue);
    expect(hasLowerRight(lowerEast), isFalse);
  });

  test(
    'four dry quadrants fill the corner and the reeds bay remains water',
    () {
      ForestGeometry scene(String first, int turns) => ForestGeometry(catalog, [
        ForestPiece(const Cell(2, 2), first, turns: turns),
        ForestPiece(const Cell(3, 2), 'straight_meadow'),
        ForestPiece(const Cell(2, 3), 'straight_meadow'),
        ForestPiece(const Cell(3, 3), 'straight_meadow'),
      ]);
      const corner = Offset(3 * 128, 3 * 128);
      expect(scene('straight_meadow', 0).land.contains(corner), isTrue);
      expect(scene('curve_reeds', 0).land.contains(corner), isFalse);
    },
  );
  test('failed cache refresh never serves an older world for a bad key', () {
    final cache = ForestBlockCache();
    cache.resolve(catalog, [ForestPiece(const Cell(4, 4), 'straight_meadow')]);
    final invalid = [ForestPiece(const Cell(4, 4), 'missing_variant')];
    expect(() => cache.resolve(catalog, invalid), throwsA(isA<TypeError>()));
    expect(() => cache.resolve(catalog, invalid), throwsA(isA<TypeError>()));
  });
  test('preview replaces local shore and keeps the stored blocks', () {
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() {
      BoardMetrics.enabled = false;
      BoardMetrics.reset();
    });
    final cache = ForestBlockCache();
    final stored = [ForestPiece(const Cell(3, 2), 'straight_meadow')];
    final world = cache.resolve(catalog, stored);
    final fullBuilds = BoardMetrics.worldBuilds;
    final preview = cache.resolve(
      catalog,
      stored,
      preview: ForestPiece(const Cell(4, 2), 'straight_pines', seed: 9),
    );
    expect(BoardMetrics.worldBuilds, fullBuilds);
    final oldCell = world.fragments.firstWhere(
      (f) => f.cell == const Cell(3, 2),
    );
    final previewCell = preview.fragments.firstWhere(
      (f) => f.cell == const Cell(3, 2),
    );
    expect(identical(previewCell, oldCell), isFalse);
    expect(
      preview.land.contains(const Offset(4 * 128 - 2, 2 * 128 + 36)),
      isTrue,
    );
    expect(
      preview.land.contains(const Offset(4 * 128 + 2, 2 * 128 + 36)),
      isTrue,
    );
    expect(
      world.land.contains(const Offset(4 * 128 + 2, 2 * 128 + 36)),
      isFalse,
    );
    final rotated = cache.resolve(
      catalog,
      stored,
      preview: ForestPiece(
        const Cell(4, 2),
        'straight_pines',
        seed: 9,
        turns: 2,
      ),
    );
    expect(BoardMetrics.worldBuilds, fullBuilds);
    expect(rotated.fragments.any((f) => f.cell == const Cell(4, 2)), isTrue);
    expect(identical(cache.resolve(catalog, stored), world), isTrue);
  });

  test('a multi-cell station invalidates its footprint across block edges', () {
    final cache = ForestBlockCache();
    final before = cache.resolve(catalog, []);
    final after = cache.resolve(catalog, [
      ForestPiece(const Cell(3, 3), 'holdsteg_3x3'),
    ]);
    expect(identical(before.blocks[0], after.blocks[0]), isFalse);
    expect(identical(before.blocks[1], after.blocks[1]), isFalse);
    expect(identical(before.blocks[4], after.blocks[4]), isFalse);
    expect(identical(before.blocks[5], after.blocks[5]), isFalse);
    expect(identical(before.blocks.last, after.blocks.last), isTrue);
  });

  test('neighbouring blocks use the same world seam for a long shoreline', () {
    final cache = ForestBlockCache();
    final world = cache.resolve(catalog, [
      for (var x = 1; x <= 7; x++)
        ForestPiece(Cell(x, 2), 'straight_meadow', seed: x),
    ]);
    final left = world.blocks[0].geometry.land;
    final right = world.blocks[1].geometry.land;
    for (var y = 2 * 128; y < 3 * 128; y++) {
      final point = Offset(4 * 128.0, y.toDouble());
      expect(left.contains(point), right.contains(point), reason: 'seam y=$y');
    }
  });

  test('a matching committed preview retains the prepared fragments', () {
    final cache = ForestBlockCache();
    final stored = [ForestPiece(const Cell(3, 2), 'straight_meadow', seed: 1)];
    final preview = ForestPiece(const Cell(4, 2), 'straight_pines', seed: 9);
    final before = WaterState({}, const [
      WaterTile(
        3,
        2,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
        visualSeed: 1,
      ),
    ]);
    final after = WaterState({}, const [
      WaterTile(
        3,
        2,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
        visualSeed: 1,
      ),
      WaterTile(
        4,
        2,
        TileType.straight,
        0,
        variantId: 'straight_pines',
        visualSeed: 9,
      ),
    ], revision: 1);
    final visible = cache.resolve(
      catalog,
      stored,
      occupied: {const Cell(3, 2)},
      preview: preview,
      persistentIdentity: before,
    );
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    final committed = cache.resolve(
      catalog,
      [...stored, preview],
      occupied: {const Cell(3, 2), const Cell(4, 2)},
      persistentIdentity: after,
    );
    expect(BoardMetrics.localBuilds, 0);
    final prepared = visible.fragments.toList();
    final retained = committed.fragments.toList();
    expect(retained, hasLength(prepared.length));
    for (var i = 0; i < prepared.length; i++) {
      expect(identical(prepared[i], retained[i]), isTrue);
    }
    BoardMetrics.enabled = false;
  });

  test('successive commits apply bounded local deltas to indexed scenes', () {
    final cache = ForestBlockCache();
    final pieces = <ForestPiece>[
      ForestPiece(const Cell(2, 2), 'straight_meadow', seed: 1),
    ];
    final tiles = <WaterTile>[
      const WaterTile(
        2,
        2,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
        visualSeed: 1,
      ),
    ];
    var state = WaterState({}, tiles);
    Set<Cell> occupied() => {for (final p in pieces) p.cell};
    cache.resolve(
      catalog,
      List.of(pieces),
      occupied: occupied(),
      persistentIdentity: state,
    );
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() {
      BoardMetrics.enabled = false;
      BoardMetrics.reset();
    });

    for (var x = 3; x <= 10; x++) {
      final piece = ForestPiece(Cell(x, 2), 'straight_pines', seed: x);
      final visible = cache.resolve(
        catalog,
        List.of(pieces),
        occupied: occupied(),
        persistentIdentity: state,
        preview: piece,
      );
      final beforeAdded = visible.addedFragments.toList();
      final beforeRemoved = visible.removedFragments.toList();
      final beforeFragments = visible.fragments.toList();
      expect(visible.debugLocalOverlayDepth, 1);
      expect(visible.debugMarkOverlayDepth, 1);
      expect(visible.debugRetainedSceneDepth, lessThanOrEqualTo(3));

      pieces.add(piece);
      tiles.add(
        WaterTile(
          x,
          2,
          TileType.straight,
          0,
          variantId: 'straight_pines',
          visualSeed: x,
        ),
      );
      state = WaterState({}, tiles, revision: x - 2);
      final committed = cache.resolve(
        catalog,
        List.of(pieces),
        occupied: occupied(),
        persistentIdentity: state,
      );
      expect(identical(committed, visible), isTrue);
      expect(committed.debugLocalOverlayDepth, 0);
      expect(committed.debugMarkOverlayDepth, 0);
      expect(committed.debugRetainedSceneDepth, lessThanOrEqualTo(2));
      expect(committed.addedFragments.toList(), orderedEquals(beforeAdded));
      expect(committed.removedFragments.toList(), orderedEquals(beforeRemoved));
      expect(committed.fragments.toSet(), beforeFragments.toSet());
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);
    }
  });

  test('first unseen preview and rotation reuse prepared local contours', () {
    final cache = ForestBlockCache();
    final stored = [ForestPiece(const Cell(3, 2), 'straight_meadow', seed: 1)];
    final state = WaterState({}, const [
      WaterTile(
        3,
        2,
        TileType.straight,
        0,
        variantId: 'straight_meadow',
        visualSeed: 1,
      ),
    ]);
    cache.resolve(
      catalog,
      stored,
      occupied: {const Cell(3, 2)},
      persistentIdentity: state,
    );
    BoardMetrics.enabled = true;
    BoardMetrics.reset();
    addTearDown(() {
      BoardMetrics.enabled = false;
      BoardMetrics.reset();
    });
    for (final turns in [0, 1]) {
      final visible = cache.resolve(
        catalog,
        stored,
        occupied: {const Cell(3, 2)},
        persistentIdentity: state,
        preview: ForestPiece(
          const Cell(4, 2),
          'straight_gorge',
          seed: 919,
          turns: turns,
        ),
      );
      expect(visible.fragments.any((f) => f.cell == const Cell(4, 2)), isTrue);
      expect(BoardMetrics.localBuilds, 0);
      expect(BoardMetrics.contourBuilds, 0);
    }
  });

  test('local cells retain the dock water and open gorge water cuts', () {
    final cache = ForestBlockCache();
    final dock = cache.resolve(
      catalog,
      [ForestPiece(const Cell(3, 3), 'holdsteg_1x1')],
      occupied: {const Cell(4, 3)},
    );
    expect(
      dock.land.contains(const Offset(3 * 128 + 120, 3 * 128 + 64)),
      isFalse,
    );
    final gorge = cache.resolve(catalog, [
      ForestPiece(const Cell(2, 2), 'straight_gorge'),
    ]);
    expect(
      gorge.land.contains(const Offset(2 * 128 + 64, 2 * 128 + 6)),
      isFalse,
    );
    final closed = cache.resolve(
      catalog,
      [ForestPiece(const Cell(2, 2), 'straight_gorge')],
      occupied: {const Cell(2, 1)},
    );
    expect(
      closed.land.contains(const Offset(2 * 128 + 64, 2 * 128 + 6)),
      isTrue,
    );
  });
}
