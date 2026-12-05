import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_projection.dart';
import 'board_frame.dart';
import 'forest_terrain.dart';
import 'station_card.dart';
import 'water_tile_view.dart';

const _assets = 'assets/artwork/milestones/sea';
const _photo = 'assets/artwork/milestones/rewards/rambo_panda_preview.webp';
const _gray = ColorFilter.matrix(<double>[
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

/// The same geometry drives ground rendering, markers and hit testing.
class WaterBoardView extends StatefulWidget {
  const WaterBoardView({
    super.key,
    required this.controller,
    required this.onOpenCinema,
    this.onOpenStation,
  });
  final WaterController controller;
  final VoidCallback onOpenCinema;
  final ValueChanged<String>? onOpenStation;

  @override
  State<WaterBoardView> createState() => _WaterBoardViewState();
}

class _WaterBoardViewState extends State<WaterBoardView> {
  final ForestGeometryCache _forestCache = ForestGeometryCache();
  ForestCatalog? _catalog;
  bool _catalogLoading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_catalogLoading) {
      _catalogLoading = true;
      _loadForest();
    }
  }

  Future<void> _loadForest() async {
    final catalog = await ForestCatalog.load();
    if (!mounted) return;
    await prepareForestAssets(context, catalog);
    if (!mounted) return;
    setState(() => _catalog = catalog);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = widget.controller;
      final onOpenCinema = widget.onOpenCinema;
      final side = constraints.maxWidth;
      final unit = side / 7;
      final frame = BoardFrame.capture(controller, side);
      final state = frame.state;
      if (state.extended && _catalog == null) {
        return SizedBox.square(
          key: const Key('water-board-loading'),
          dimension: side,
          child: Center(
            child: Semantics(
              liveRegion: true,
              label: 'Pálya betöltése',
              child: const Icon(Icons.hourglass_empty),
            ),
          ),
        );
      }
      final projection = frame.projection;
      final style = HajnalStyle.of(context);
      final targets = frame.targets;
      final active = controller.canOpenCinema;
      final cinema = state.cinema;
      final size = state.cinemaSize;
      final origin = frame.origin;
      final radius = WaterVisual.border(side);
      Offset anchor(Cell c) =>
          Offset((c.column - origin.column) / 7, (c.row - origin.row) / 7);
      Offset point(double x, double y) =>
          projection.project(Offset(x / 7, y / 7)) * side;
      Path polygon(List<Offset> points) => Path()..addPolygon(points, true);
      final targetByCell = {
        for (final target in frame.visibleTargets) target.cell: target,
      };
      List<Offset> cellQuad(Cell c) =>
          targetByCell[c]?.polygon ??
          projection
              .cellPolygon(c.column - origin.column, c.row - origin.row)
              .map((p) => p * side)
              .toList();
      Widget at(Cell c, Widget child, {int extent = 1, Key? key}) => Positioned(
        key: key,
        left: (c.column - origin.column) * unit,
        top: (c.row - origin.row) * unit,
        width: unit * extent,
        height: unit * extent,
        child: child,
      );
      bool intersects(Cell c, int extent) =>
          c.column < origin.column + 7 &&
          c.column + extent > origin.column &&
          c.row < origin.row + 7 &&
          c.row + extent > origin.row;
      bool artworkIntersects(Cell c, int extent) =>
          intersects(Cell(c.column - 1, c.row - 1), extent + 2);

      final screenPin = size == 1
          ? const Offset(64, 64)
          : const Offset(141, 123);
      final foregroundPin = size == 1
          ? const Offset(64, 107)
          : const Offset(132, 178);
      final screenPoints = size == 1
          ? const [
              Offset(29, 17.4),
              Offset(95.8, 20),
              Offset(95, 48.9),
              Offset(28.1, 46.5),
            ]
          : const [
              Offset(83, 48),
              Offset(199, 45),
              Offset(199, 97),
              Offset(83, 101),
            ];
      Offset assetPoint(Offset p, Offset pin) {
        if (state.perspective) {
          return projection.uprightPoint(anchor(cinema!), pin, p, side);
        }
        return (anchor(cinema!) * 7 + p / 128) * unit;
      }

      final photoQuad = cinema == null
          ? <Offset>[]
          : screenPoints.map((p) => assetPoint(p, screenPin)).toList();
      final photoPath = polygon(photoQuad);
      final photoBounds = photoPath.getBounds();
      final islandPath = cinema == null
          ? Path()
          : polygon([
              point(
                cinema.column - origin.column.toDouble(),
                cinema.row - origin.row.toDouble(),
              ),
              point(
                cinema.column - origin.column + size.toDouble(),
                cinema.row - origin.row.toDouble(),
              ),
              point(
                cinema.column - origin.column + size.toDouble(),
                cinema.row - origin.row + size.toDouble(),
              ),
              point(
                cinema.column - origin.column.toDouble(),
                cinema.row - origin.row + size.toDouble(),
              ),
            ]);
      final enlargedPhoto = Rect.fromCenter(
        center: photoBounds.center,
        width: math.max(48, photoBounds.width),
        height: math.max(48, photoBounds.height),
      );
      final screenSemanticsBounds =
          size == 1 && (photoBounds.width < 48 || photoBounds.height < 48)
          ? photoBounds.expandToInclude(
              enlargedPhoto.intersect(islandPath.getBounds()),
            )
          : photoBounds;
      final groundMatrix = Matrix4.diagonal3Values(side, side, 1)
        ..multiply(projection.matrix)
        ..scaleByDouble(1 / side, 1 / side, 1, 1);
      final activeTargets = frame.visibleTargets;
      final catalog = _catalog;
      final dock = state.stations['holdsteg'];
      final occupied = <Cell>{
        controller.lookout,
        for (final tile in state.tiles) Cell(tile.column, tile.row),
        for (final station in state.stations.values)
          for (var y = 0; y < station.size; y++)
            for (var x = 0; x < station.size; x++)
              Cell(station.anchor.column + x, station.anchor.row + y),
      };
      final forestPieces = <ForestPiece>[
        if (state.extended && catalog != null)
          for (final tile in state.tiles)
            if (catalog.artworks.containsKey(tile.variantId))
              ForestPiece(
                Cell(tile.column, tile.row),
                tile.variantId,
                turns: tile.turns,
                seed: tile.visualSeed,
                artVersion: tile.artVersion,
              ),
        if (dock != null && catalog != null)
          ForestPiece(dock.anchor, 'holdsteg_${dock.size}x${dock.size}'),
        if (state.extended &&
            catalog != null &&
            frame.selection != null &&
            controller.previewChoice != null)
          ForestPiece(
            frame.selection!,
            controller.previewChoice!.variantId,
            turns: frame.turns,
            seed: controller.previewChoice!.seed,
          ),
      ];
      final forest = catalog == null
          ? null
          : _forestCache.resolve(catalog, forestPieces, occupied: occupied);
      Offset pinFor(Cell c, Offset pin) => point(
        c.column - origin.column + pin.dx / 128,
        c.row - origin.row + pin.dy / 128,
      );
      Rect labelBounds(Cell c, int extent) {
        final p = point(
          c.column - origin.column + extent / 2,
          c.row - origin.row + extent.toDouble(),
        );
        return Rect.fromLTWH(p.dx - unit * .46, p.dy, unit * .92, 22);
      }

      String cardAsset(String key) =>
          ((catalog!.stationCards[key] as Map)['card'] as String);
      final cardSpecs = <StationCardSpec>[
        if (catalog != null && intersects(controller.lookout, 1))
          StationCardSpec(
            'lookout',
            pinFor(controller.lookout, const Offset(96, 36)),
            cardAsset('lookout'),
            true,
            'Kilátó képének megnyitása',
          ),
        if (catalog != null && cinema != null && intersects(cinema, size))
          StationCardSpec(
            'garden_cinema',
            pinFor(
              cinema,
              size == 1 ? const Offset(110, 14) : const Offset(210, 30),
            ),
            cardAsset('garden_cinema'),
            active,
            active
                ? 'Kertmozi jutalomkártya, megnyitás'
                : 'Kertmozi jutalomkártya, zárolva',
          ),
        if (catalog != null &&
            dock != null &&
            intersects(dock.anchor, dock.size))
          StationCardSpec(
            'holdsteg',
            pinFor(
              dock.anchor,
              catalog.artworks['holdsteg_${dock.size}x${dock.size}']!.cardPin!,
            ),
            cardAsset('holdsteg'),
            controller.canOpenStation('holdsteg'),
            controller.canOpenStation('holdsteg')
                ? 'Holdstég jutalomkártya, A nagy fogás megnyitása'
                : 'Holdstég jutalomkártya, zárolva',
          ),
      ];
      final cards = placeStationCards(
        side: side,
        radius: radius,
        roads: [
          for (final tile in state.tiles)
            if (controller.visible(Cell(tile.column, tile.row)))
              polygon(
                cellQuad(Cell(tile.column, tile.row)),
              ).getBounds().inflate(2),
        ],
        obstacles: [
          for (final target in activeTargets)
            polygon(target.polygon).getBounds().inflate(2),
          if (controller.visible(controller.lookout))
            polygon(cellQuad(controller.lookout)).getBounds().inflate(2),
          for (final cell in frame.stationClearance)
            if (controller.visible(cell))
              polygon(cellQuad(cell)).getBounds().inflate(2),
          if (cinema != null && intersects(cinema, size)) screenSemanticsBounds,
          if (intersects(controller.lookout, 1))
            labelBounds(controller.lookout, 1),
          if (cinema != null && intersects(cinema, size))
            labelBounds(cinema, size),
          if (dock != null && intersects(dock.anchor, dock.size))
            labelBounds(dock.anchor, dock.size),
        ],
        specs: cardSpecs,
      );
      void openStation(String key) {
        final callback = widget.onOpenStation;
        if (callback != null) {
          callback(key);
        } else if (key == 'garden_cinema') {
          onOpenCinema();
        }
      }

      String gateDirection(Cell c) {
        if (cinema == null) return '';
        if (c == Cell(cinema.column, cinema.row - 1)) return ', északi kapu';
        if (c == Cell(cinema.column + size, cinema.row)) return ', keleti kapu';
        if (c == Cell(cinema.column + size - 1, cinema.row + size)) {
          return ', déli kapu';
        }
        if (c == Cell(cinema.column - 1, cinema.row + size - 1)) {
          return ', nyugati kapu';
        }
        return '';
      }

      Widget upright(String asset, Offset pin, {Cell? cell, int extent = 1}) {
        final c = cell ?? cinema!;
        if (!state.perspective) {
          return at(
            c,
            SvgPicture.asset('$_assets/$asset', fit: BoxFit.fill),
            extent: extent,
          );
        }
        final a = anchor(c);
        final topLeft = projection.uprightPoint(a, pin, Offset.zero, side);
        final scale = projection.uprightScale(a + pin / (7 * 128), side);
        return Positioned(
          left: topLeft.dx,
          top: topLeft.dy,
          width: extent * 128 * scale,
          height: extent * 128 * scale,
          child: SvgPicture.asset('$_assets/$asset', fit: BoxFit.fill),
        );
      }

      Widget photo() => Positioned(
        left: 0,
        top: 0,
        width: 1,
        height: 1,
        child: Transform(
          alignment: Alignment.topLeft,
          transform: BoardProjection.matrixForQuad(photoQuad),
          child: ColorFiltered(
            colorFilter: active
                ? const ColorFilter.matrix(<double>[
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ])
                : _gray,
            child: Image.asset(
              _photo,
              fit: BoxFit.fill,
              cacheWidth: 528,
              cacheHeight: 230,
            ),
          ),
        ),
      );
      Widget label(Cell c, String text, {int extent = 1}) {
        final p = point(
          c.column - origin.column + extent / 2,
          c.row - origin.row + extent.toDouble(),
        );
        return Positioned(
          left: p.dx - unit * .46,
          top: p.dy,
          width: unit * .92,
          child: Center(
            child: DecoratedBox(
              decoration: WaterVisual.lookoutLabel(style),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  text,
                  maxLines: 1,
                  style: WaterVisual.lookoutText(style, unit),
                ),
              ),
            ),
          ),
        );
      }

      final objects = <(double, String, List<Widget>)>[];
      if (artworkIntersects(controller.lookout, 1)) {
        final lookout = controller.lookout;
        if (state.perspective) {
          final pin = const Offset(53, 85);
          final foot = const Offset(64, 112);
          final deck = const Offset(53, 59);
          final pandaTop = deck - foot * .5625;
          final a = anchor(lookout);
          final top = projection.uprightPoint(a, pin, pandaTop, side);
          final k = projection.uprightScale(a + pin / (7 * 128), side);
          objects.add((
            point(
              lookout.column - origin.column + 53 / 128,
              lookout.row - origin.row + 85 / 128,
            ).dy,
            'lookout',
            [
              upright('lookout_structure.svg', pin, cell: lookout),
              Positioned(
                left: top.dx,
                top: top.dy,
                width: 128 * .5625 * k,
                height: 128 * .5625 * k,
                child: SvgPicture.asset('$_assets/panda.svg'),
              ),
              label(lookout, 'Kilátó'),
            ],
          ));
        } else {
          objects.add((
            0,
            'lookout',
            [
              at(
                lookout,
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: SvgPicture.asset('$_assets/lookout_start.svg'),
                    ),
                    Positioned(
                      left: unit * 17 / 128,
                      top: -unit * 4 / 128,
                      width: unit * 72 / 128,
                      height: unit * 72 / 128,
                      child: SvgPicture.asset('$_assets/panda.svg'),
                    ),
                  ],
                ),
              ),
              label(lookout, 'Kilátó'),
            ],
          ));
        }
      }
      if (cinema != null && artworkIntersects(cinema, size)) {
        final layers = <Widget>[];
        if (!state.perspective && size == 1) {
          layers.add(
            at(
              cinema,
              SvgPicture.asset('$_assets/garden_cinema.svg', fit: BoxFit.fill),
            ),
          );
        } else {
          layers.add(
            upright(
              'garden_cinema_${size}x${size}_screen.svg',
              screenPin,
              extent: size,
            ),
          );
        }
        layers.add(photo());
        if (state.perspective || size == 2) {
          layers.add(
            upright(
              'garden_cinema_${size}x${size}_foreground.svg',
              foregroundPin,
              extent: size,
            ),
          );
        }
        layers.add(label(cinema, 'Kertmozi', extent: size));
        objects.add((
          point(
            cinema.column - origin.column + foregroundPin.dx / 128,
            cinema.row - origin.row + foregroundPin.dy / 128,
          ).dy,
          'cinema',
          layers,
        ));
      }
      if (dock != null && artworkIntersects(dock.anchor, dock.size)) {
        objects.add((
          point(
            dock.anchor.column - origin.column + dock.size / 2,
            dock.anchor.row - origin.row + dock.size.toDouble(),
          ).dy,
          'dock',
          [label(dock.anchor, 'Holdstég', extent: dock.size)],
        ));
      }
      if (forest != null) {
        for (final prop in forestProjectedProps(
          forest,
          origin,
          projection,
          side,
        )) {
          objects.add((
            prop.depth,
            'forest-${prop.mark.worldPin}',
            [prop.widget()],
          ));
        }
      }
      objects.sort((a, b) {
        final depth = a.$1.compareTo(b.$1);
        return depth == 0 ? a.$2.compareTo(b.$2) : depth;
      });

      void tap(Offset p) {
        if (!radius.toRRect(Offset.zero & Size.square(side)).contains(p)) {
          return;
        }
        // A visible target always owns its own ground polygon, even when a prop overlaps it.
        for (final target in activeTargets) {
          if (polygon(target.polygon).contains(p)) {
            controller.select(target.cell);
            return;
          }
        }
        for (final card in cards) {
          if (card.hit.contains(p)) {
            if (card.spec.active) openStation(card.spec.key);
            return;
          }
        }
        if (cinema != null && active && screenSemanticsBounds.contains(p)) {
          onOpenCinema();
          return;
        }
        final local = projection.unproject(p / side);
        if (local.dx < 0 || local.dy < 0 || local.dx >= 1 || local.dy >= 1) {
          return;
        }
        controller.select(
          Cell(
            origin.column + (local.dx * 7).floor(),
            origin.row + (local.dy * 7).floor(),
          ),
        );
      }

      return ClipRRect(
        borderRadius: radius,
        child: GestureDetector(
          key: const Key('water-board'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (details) => tap(details.localPosition),
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                const Positioned.fill(
                  child: DecoratedBox(decoration: WaterVisual.background),
                ),
                if (forest != null && (state.extended || dock != null))
                  Positioned.fill(
                    child: ForestGround(
                      key: const Key('forest-ground'),
                      geometry: forest,
                      origin: origin,
                      projection: projection,
                      perspective: state.perspective,
                      showBackground: state.extended,
                    ),
                  ),
                if (state.perspective)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ShorePainter(
                          projection,
                          origin,
                          {
                            controller.lookout,
                            for (final tile in state.tiles)
                              Cell(tile.column, tile.row),
                            if (cinema != null)
                              for (var y = 0; y < size; y++)
                                for (var x = 0; x < size; x++)
                                  Cell(cinema.column + x, cinema.row + y),
                            if (dock != null)
                              for (var y = 0; y < dock.size; y++)
                                for (var x = 0; x < dock.size; x++)
                                  Cell(
                                    dock.anchor.column + x,
                                    dock.anchor.row + y,
                                  ),
                          },
                          cinema,
                          size,
                          {
                            if (state.extended && forest != null)
                              for (final tile in state.tiles)
                                Cell(tile.column, tile.row),
                            if (dock != null && forest != null)
                              for (var y = 0; y < dock.size; y++)
                                for (var x = 0; x < dock.size; x++)
                                  Cell(
                                    dock.anchor.column + x,
                                    dock.anchor.row + y,
                                  ),
                          },
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Transform(
                      alignment: Alignment.topLeft,
                      transform: groundMatrix,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (!state.extended || forest == null)
                            const Positioned.fill(
                              child: CustomPaint(painter: WaterWaves()),
                            ),
                          if (state.perspective &&
                              intersects(controller.lookout, 1))
                            at(
                              controller.lookout,
                              SvgPicture.asset(
                                '$_assets/lookout_ground.svg',
                                fit: BoxFit.fill,
                              ),
                            ),
                          for (final tile in state.tiles)
                            if ((!state.extended || forest == null) &&
                                intersects(Cell(tile.column, tile.row), 1))
                              at(
                                Cell(tile.column, tile.row),
                                WaterTileView(
                                  type: tile.type,
                                  turns: tile.turns,
                                ),
                                key: ValueKey((
                                  'tile',
                                  Cell(tile.column, tile.row),
                                )),
                              ),
                          if (cinema != null &&
                              intersects(cinema, size) &&
                              (state.perspective || size == 2))
                            at(
                              cinema,
                              SvgPicture.asset(
                                '$_assets/garden_cinema_${size}x${size}_ground.svg',
                                fit: BoxFit.fill,
                              ),
                              extent: size,
                            ),
                          for (final target in activeTargets)
                            if (target.cell == frame.selection)
                              at(
                                target.cell,
                                Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (state.extended && forest != null)
                                      DecoratedBox(
                                        decoration:
                                            WaterVisual.forestPreviewFill(
                                              style,
                                            ),
                                      )
                                    else ...[
                                      DecoratedBox(
                                        decoration: WaterVisual.previewFill(
                                          style,
                                        ),
                                      ),
                                      WaterTileView(
                                        type: frame.selected,
                                        turns: frame.turns,
                                        preview: true,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (final object in objects) ...object.$3,
                for (final card in cards)
                  StationCardArt(
                    key: ValueKey(('station-card', card.spec.key)),
                    card: card,
                    style: style,
                  ),
                for (final target in activeTargets)
                  Positioned.fill(
                    key: ValueKey(('target', target.cell)),
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: TargetOutlinePainter(
                          target.outline,
                          style.color('accent'),
                        ),
                      ),
                    ),
                  ),
                for (final target in activeTargets) ...[
                  Builder(
                    builder: (context) {
                      final center = target.center;
                      final selected = target.cell == frame.selection;
                      return Positioned(
                        left: center.dx - unit * .19,
                        top: center.dy - unit * .19,
                        child: DecoratedBox(
                          decoration: selected
                              ? BoxDecoration(
                                  color: style.color('accent'),
                                  shape: BoxShape.circle,
                                )
                              : WaterVisual.targetMarker(style),
                          child: Icon(
                            Icons.add,
                            size: unit * .38,
                            color: selected
                                ? style.color('surface')
                                : style.color('accent'),
                          ),
                        ),
                      );
                    },
                  ),
                ],
                for (var row = 0; row < 7; row++)
                  for (var column = 0; column < 7; column++)
                    Builder(
                      builder: (context) {
                        final c = Cell(
                          origin.column + column,
                          origin.row + row,
                        );
                        final occupied = state.tiles.any(
                          (t) => t.column == c.column && t.row == c.row,
                        );
                        final onCinema =
                            cinema != null &&
                            c.column >= cinema.column &&
                            c.column < cinema.column + size &&
                            c.row >= cinema.row &&
                            c.row < cinema.row + size;
                        final onDock =
                            dock != null &&
                            c.column >= dock.anchor.column &&
                            c.column < dock.anchor.column + dock.size &&
                            c.row >= dock.anchor.row &&
                            c.row < dock.anchor.row + dock.size;
                        final description = c == controller.lookout
                            ? 'kilátó'
                            : occupied
                            ? 'foglalt'
                            : onCinema
                            ? 'kertmozi'
                            : onDock
                            ? 'holdstég'
                            : c == frame.selection
                            ? 'előnézet'
                            : targets.containsKey(c)
                            ? ((state.counts[frame.selected] ?? 0) > 0
                                  ? 'választható útvég'
                                  : 'útvég, nincs lapka')
                            : 'üres';
                        return Positioned.fromRect(
                          rect: polygon(cellQuad(c)).getBounds(),
                          child: Semantics(
                            container: true,
                            button: true,
                            label:
                                '${c.row + 1}. sor, ${c.column + 1}. oszlop, $description${gateDirection(c)}',
                            onTap: () => controller.select(c),
                            child: const SizedBox.expand(),
                          ),
                        );
                      },
                    ),
                for (final card in cards)
                  Positioned.fromRect(
                    key: ValueKey(('station-card-semantics', card.spec.key)),
                    rect: card.hit,
                    child: Semantics(
                      label: card.spec.label,
                      button: card.spec.active,
                      onTap: card.spec.active
                          ? () => openStation(card.spec.key)
                          : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
                if (cinema != null &&
                    artworkIntersects(cinema, size) &&
                    photoBounds.overlaps(Offset.zero & Size.square(side)))
                  Positioned.fromRect(
                    rect: screenSemanticsBounds.intersect(
                      Offset.zero & Size.square(side),
                    ),
                    child: Semantics(
                      label: active
                          ? 'Kertmozi, Rambópanda megnyitása'
                          : 'Kertmozi, a kép zárolva',
                      button: active,
                      onTap: active ? onOpenCinema : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ShorePainter extends CustomPainter {
  _ShorePainter(
    this.projection,
    this.origin,
    this.cells,
    this.cinema,
    this.cinemaSize,
    this.skipCells,
  );
  final BoardProjection projection;
  final Cell origin;
  final Set<Cell> cells;
  final Cell? cinema;
  final int cinemaSize;
  final Set<Cell> skipCells;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = WaterVisual.shoreSide;
    final drop = Offset(0, size.width / 7 * .085);
    if (cinema != null) _paintCinema(canvas, size, paint, drop);
    for (final cell in cells) {
      if (skipCells.contains(cell)) continue;
      if (cinema != null &&
          cell.column >= cinema!.column &&
          cell.column < cinema!.column + cinemaSize &&
          cell.row >= cinema!.row &&
          cell.row < cinema!.row + cinemaSize) {
        continue;
      }
      final x = cell.column - origin.column, y = cell.row - origin.row;
      if (x < -1 || x > 7 || y < -1 || y > 7) continue;
      // Matches the actual shore path in sand_base.svg and lookout_ground.svg.
      final outline = Path()
        ..moveTo(23, 0)
        ..lineTo(105, 0)
        ..quadraticBezierTo(124, 0, 128, 20)
        ..lineTo(128, 103)
        ..quadraticBezierTo(128, 121, 106, 124)
        ..lineTo(23, 124)
        ..quadraticBezierTo(4, 124, 0, 105)
        ..lineTo(0, 23)
        ..quadraticBezierTo(0, 3, 23, 0)
        ..close();
      Offset project(Offset p) =>
          projection.project(
            Offset((x + p.dx / 128) / 7, (y + p.dy / 128) / 7),
          ) *
          size.width;
      bool covered(Offset p) =>
          (p.dx < 25 && cells.contains(Cell(cell.column - 1, cell.row))) ||
          (p.dx > 103 && cells.contains(Cell(cell.column + 1, cell.row))) ||
          (p.dy < 25 && cells.contains(Cell(cell.column, cell.row - 1))) ||
          (p.dy > 99 && cells.contains(Cell(cell.column, cell.row + 1)));
      for (final metric in outline.computeMetrics()) {
        var previous = metric.getTangentForOffset(0)!.position;
        for (var distance = 4.0; distance <= metric.length + 4; distance += 4) {
          final next = metric
              .getTangentForOffset(math.min(distance, metric.length))!
              .position;
          final tangent = next - previous;
          if (tangent.distance > 0) {
            final middle = (previous + next) / 2;
            var normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
            if (outline.contains(middle + normal)) normal = -normal;
            final a = project(previous), b = project(next);
            final outward = project(middle + normal * 3) - project(middle);
            if (!covered(middle) && outward.dy > 0) {
              canvas.drawPath(
                Path()..addPolygon([a, b, b + drop, a + drop], true),
                paint,
              );
            }
          }
          previous = next;
        }
      }
    }
  }

  void _paintCinema(Canvas canvas, Size size, Paint paint, Offset drop) {
    final c = cinema!;
    if (c.column >= origin.column + 7 ||
        c.column + cinemaSize <= origin.column ||
        c.row >= origin.row + 7 ||
        c.row + cinemaSize <= origin.row) {
      return;
    }
    // These are the sand-outline Bézier coordinates in the two ground SVGs.
    final outline = cinemaSize == 2
        ? (Path()
            ..moveTo(14, 128)
            ..cubicTo(12, 100, 23, 71, 42, 50)
            ..cubicTo(64, 26, 86, 15, 117, 16)
            ..cubicTo(147, 7, 172, 14, 196, 28)
            ..cubicTo(223, 42, 237, 65, 235, 90)
            ..cubicTo(247, 119, 238, 153, 221, 177)
            ..cubicTo(210, 207, 183, 222, 153, 226)
            ..cubicTo(124, 237, 93, 227, 70, 219)
            ..cubicTo(40, 208, 19, 183, 16, 160)
            ..close())
        : (Path()
            ..moveTo(6, 58)
            ..cubicTo(8, 36, 24, 20, 40, 14)
            ..cubicTo(58, 6, 80, 9, 93, 14)
            ..cubicTo(110, 19, 120, 31, 121, 46)
            ..cubicTo(129, 64, 122, 88, 108, 101)
            ..cubicTo(95, 114, 80, 118, 62, 116)
            ..cubicTo(44, 120, 26, 110, 16, 99)
            ..cubicTo(7, 88, 2, 72, 6, 58)
            ..close());
    final far = cinemaSize * 128.0;
    final south = cinemaSize == 1 ? 64.0 : 192.0;
    final west = cinemaSize == 1 ? 64.0 : 192.0;
    bool covered(Offset p) =>
        (p.dy < 48 &&
            (p.dx - 64).abs() < 14 &&
            cells.contains(Cell(c.column, c.row - 1))) ||
        (p.dx > far - 48 &&
            (p.dy - 64).abs() < 14 &&
            cells.contains(Cell(c.column + cinemaSize, c.row))) ||
        (p.dy > far - 48 &&
            (p.dx - south).abs() < 14 &&
            cells.contains(
              Cell(c.column + cinemaSize - 1, c.row + cinemaSize),
            )) ||
        (p.dx < 48 &&
            (p.dy - west).abs() < 14 &&
            cells.contains(Cell(c.column - 1, c.row + cinemaSize - 1)));
    Offset project(Offset p) =>
        projection.project(
          Offset(
            (c.column - origin.column + p.dx / 128) / 7,
            (c.row - origin.row + p.dy / 128) / 7,
          ),
        ) *
        size.width;
    for (final metric in outline.computeMetrics()) {
      var previous = metric.getTangentForOffset(0)!.position;
      for (var distance = 4.0; distance <= metric.length + 4; distance += 4) {
        final next = metric
            .getTangentForOffset(math.min(distance, metric.length))!
            .position;
        if (!covered((previous + next) / 2)) {
          final a = project(previous), b = project(next);
          canvas.drawPath(
            Path()..addPolygon([a, b, b + drop, a + drop], true),
            paint,
          );
        }
        previous = next;
      }
    }
  }

  @override
  bool shouldRepaint(_ShorePainter old) => true;
}
