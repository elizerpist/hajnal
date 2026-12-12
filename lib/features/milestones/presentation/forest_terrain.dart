import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/retained_picture.dart';
import '../../../core/world_bounds_index.dart';
import '../../../core/theme/water_visual.dart';

import '../domain/water_view_data.dart';
import 'board_projection.dart';
import 'board_camera.dart';
import 'board_metrics.dart';
import 'dusk_shore_painter.dart';
import 'dusk_materials.dart';
import 'dusk_surface.dart';
import 'forest_catalog.dart';
import 'forest_asset_manifest.dart';
import 'forest_geometry.dart';
import 'forest_picture_catalog.dart';
import 'map_artwork_theme.dart';
import 'prepared_forest_sources.dart';
import 'prepared_terrain_components.dart';

export 'forest_catalog.dart';
export 'forest_asset_manifest.dart';
export 'forest_geometry.dart';

typedef ForestDraw = ({Cell cell, String kind, String asset, bool preview});

Future<void> prepareForestSvg(BuildContext context, String asset) async {
  await SvgAssetLoader(asset).loadBytes(context);
}

Future<void> prepareForestImage(
  BuildContext context,
  ImageProvider<Object> image,
) async {
  Object? failure;
  StackTrace? failureStack;
  await precacheImage(
    image,
    context,
    onError: (error, stack) {
      failure = error;
      failureStack = stack;
    },
  );
  if (failure != null) {
    await image.evict();
    Error.throwWithStackTrace(failure!, failureStack ?? StackTrace.current);
  }
}

/// Prepare the current scene before its first frame, reusing SVG/image caches.
Future<void> prepareForestAssets(
  BuildContext context,
  ForestCatalog catalog, {
  Iterable<String>? artworkIds,
  bool includeGround = true,
}) async {
  if (BoardMetrics.enabled) BoardMetrics.imagePreparations++;
  final ids = (artworkIds ?? catalog.artworks.keys).toList();
  final assets = forestAssetsFor(catalog, ids);
  final grounds = {
    for (final id in ids)
      if (catalog.artworks[id] != null) catalog.artworks[id]!.ground,
  };
  await Future.wait([
    for (final asset in assets.svg)
      if (includeGround || !grounds.contains(asset))
        prepareForestSvg(context, asset),
    for (final asset in assets.images)
      prepareForestImage(context, forestScreenImage(asset)),
  ]);
}

/// Ground and shore decorations occupy the same plane and projection.
class ForestGround extends StatefulWidget {
  const ForestGround({
    super.key,
    required this.geometry,
    this.shoreGeometry,
    required this.origin,
    required this.projection,
    required this.perspective,
    this.showBackground = true,
    this.camera,
    this.svgPictures,
    this.basicPieces = const [],
    this.basicPreviewDecoration,
    this.legacyCinemaGround,
    this.shoreUnderlay,
    this.onDrawn,
    this.onPaintStats,
    this.onPictureStats,
    this.previewCell,
    this.theme = MapArtworkTheme.classic,
    this.themePalette,
    this.diagnosticNow,
    this.usePreparedTerrain = false,
  });
  final bool usePreparedTerrain;
  final ValueGetter<int>? diagnosticNow;
  final MapArtworkTheme theme;
  final Map<String, Color>? themePalette;
  final ValueChanged<List<ForestDraw>>? onDrawn;
  final ValueChanged<Map<String, Object?>>? onPaintStats;
  final ValueChanged<Map<String, Object?>>? onPictureStats;
  final Cell? previewCell;
  final ForestPictureCatalog? svgPictures;
  final List<({Cell cell, String road, int turns, bool preview})> basicPieces;
  final BoxDecoration? basicPreviewDecoration;
  final ({Cell cell, int extent, String asset})? legacyCinemaGround;
  final CustomPainter? shoreUnderlay;
  final BoardCamera? camera;
  final ForestGeometry geometry;
  final ForestGeometry? shoreGeometry;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;
  final bool showBackground;

  @override
  State<ForestGround> createState() => _ForestGroundState();
}

class _ForestGroundState extends State<ForestGround> {
  ForestGeometry? _worldGeometry;
  double? _worldUnit;
  Widget? _worldLayer;
  final Map<ForestBlock, Widget> _blockLayers = {};
  final Map<Object, RetainedPicture> _blockPictures = {};
  final _visiblePieces = _VisiblePieceCache();
  ForestGeometry? _visibilityGeometry;
  _GroundVisibilityIndexes? _visibilityIndexes;
  _GroundVisibilityIndexes _indexes(ForestGeometry geometry) {
    if (!identical(_visibilityGeometry, geometry)) {
      _visibilityGeometry = geometry;
      _visibilityIndexes = _GroundVisibilityIndexes(geometry);
    }
    return _visibilityIndexes!;
  }

  Object? _shoreMarksScene;
  _ShoreMarkIndex? _shoreMarkIndex;
  _ShoreMarkIndex _marks(ForestGeometry geometry) {
    if (_shoreMarkIndex == null ||
        !identical(_shoreMarksScene, geometry.fragmentSceneIdentity)) {
      _shoreMarksScene = geometry.fragmentSceneIdentity;
      _shoreMarkIndex = _ShoreMarkIndex(geometry.marks);
    }
    return _shoreMarkIndex!;
  }

  DuskMaterials? _pictureMaterials;
  Object? _surfaceScene;
  List<BasicLandPiece> _surfaceBasic = const [];
  LegacyCinemaLand? _surfaceCinema;
  DuskSurface? _duskSurface;
  Map<String, Object?> _surfaceStats = const {};
  final _preparedSources = PreparedForestSources();
  var _coastExtra = DuskExtraLandCache();
  var _previewExtra = DuskExtraLandCache();
  var _coastTerrain = PreparedTerrainComponentCache();
  var _previewTerrain = PreparedTerrainComponentCache();
  PreparedTerrainComponents? _preparedGround;
  PreparedTerrainComponents? _preparedCoast;
  Object? _preparedScene;
  Object? _preparedCoastScene;
  DuskMaterials? _preparedMaterial;
  List<BasicLandPiece> _preparedBasic = const [];
  LegacyCinemaLand? _preparedCinema;
  Cell? _preparedPreviewCell;
  int _terrainTicket = 0;
  PreparedDuskShoreMesh? _shoreMesh;
  PreparedTerrainComponents? _meshCoast;
  DuskMaterials? _meshMaterial;
  BoardCamera? _meshCamera;
  bool? _meshPerspective;

  PreparedDuskShoreMesh? _prepareShoreMesh(BoardCamera camera) {
    final material = widget.theme == MapArtworkTheme.dusk
        ? widget.svgPictures?.duskMaterials
        : null;
    final coast = widget.usePreparedTerrain ? _preparedCoast : null;
    if (material == null || coast == null) {
      _shoreMesh?.dispose();
      _shoreMesh = null;
      _meshCoast = null;
      return null;
    }
    if (identical(_meshCoast, coast) &&
        identical(_meshMaterial, material) &&
        _meshCamera == camera &&
        _meshPerspective == widget.perspective &&
        _shoreMesh != null) {
      return _shoreMesh;
    }
    final drop = widget.perspective
        ? camera.calibrationSide * camera.zoom / 7 * .14
        : 0.0;
    final visible = _visibleWorldBounds(camera, drop);
    final bounds = visible == null
        ? Rect.zero
        : Rect.fromLTRB(
            visible.left * 128,
            visible.top * 128,
            visible.right * 128,
            visible.bottom * 128,
          );
    final old = _shoreMesh;
    _shoreMesh = prepareDuskShoreMesh(
      // In 2D the material rim can enter the viewport while its dry component
      // remains outside the screen-space AA margin (large calibration/zoom).
      coast.visibleShore(
        widget.perspective ? bounds : bounds.inflate(material.rimDepth),
      ),
      material,
      camera,
      perspective: widget.perspective,
      diagnosticNow: widget.diagnosticNow,
    );
    _meshCoast = coast;
    _meshMaterial = material;
    _meshCamera = camera;
    _meshPerspective = widget.perspective;
    old?.dispose();
    return _shoreMesh;
  }

  void _prepareTerrain(ForestGeometry geometry, DuskMaterials material) {
    final coast = widget.shoreGeometry ?? geometry;
    final basic = widget.basicPieces.where((piece) => !piece.preview).toList();
    final changed =
        !identical(_preparedScene, geometry.fragmentSceneIdentity) ||
        !identical(_preparedCoastScene, coast.fragmentSceneIdentity) ||
        !identical(_preparedMaterial, material) ||
        !listEquals(_preparedBasic, basic) ||
        _preparedCinema != widget.legacyCinemaGround ||
        _preparedPreviewCell != widget.previewCell;
    if (!changed && _preparedGround != null) return;
    final decisions = <Map<String, Object?>>[];
    var omittedDecisions = 0;
    final oldTicket = _terrainTicket;
    final hadPreview =
        _preparedGround != null &&
        !identical(_preparedScene, _preparedCoastScene);
    final offered =
        hadPreview && identical(coast.fragmentSceneIdentity, _preparedScene);
    final sameMaterial = identical(_preparedMaterial, material);
    final accepted = offered && sameMaterial;
    final changes = <String>[
      if (!identical(_preparedScene, geometry.fragmentSceneIdentity))
        'fragment_scene',
      if (!identical(_preparedCoastScene, coast.fragmentSceneIdentity))
        'coast_scene',
      if (!identical(_preparedMaterial, material)) 'material',
      if (!listEquals(_preparedBasic, basic)) 'basic',
      if (_preparedCinema != widget.legacyCinemaGround) 'kertmozi',
      if (_preparedPreviewCell != widget.previewCell) 'preview_cell_ports',
    ];
    _terrainTicket++;
    // Promotion reuses a preview cache only if every resulting source is still
    // identical; prepare() independently checks keys, paths and bounds.
    if (accepted) {
      final oldTerrain = _coastTerrain;
      _coastTerrain = _previewTerrain;
      _previewTerrain = oldTerrain;
      final oldExtra = _coastExtra;
      _coastExtra = _previewExtra;
      _previewExtra = oldExtra;
    }
    _preparedScene = geometry.fragmentSceneIdentity;
    _preparedCoastScene = coast.fragmentSceneIdentity;
    _preparedMaterial = material;
    _preparedBasic = basic;
    _preparedCinema = widget.legacyCinemaGround;
    _preparedPreviewCell = widget.previewCell;
    PreparedTerrainComponents prepare(
      ForestGeometry scene,
      DuskExtraLandCache extraCache,
      PreparedTerrainComponentCache terrainCache,
    ) {
      final extra = DuskExtraLand(
        scene,
        basic,
        widget.legacyCinemaGround,
        material,
        previewCell: widget.previewCell,
        cache: extraCache,
        combine: false,
      );
      return terrainCache.prepare(
        [..._preparedSources.resolve(scene), ...extra.sources],
        onDecision: widget.diagnosticNow == null
            ? null
            : (data) {
                if (decisions.length < 16) {
                  decisions.add({
                    'role': identical(scene, coast) ? 'coast' : 'preview',
                    ...data,
                  });
                } else {
                  omittedDecisions++;
                }
              },
      );
    }

    _preparedCoast = prepare(coast, _coastExtra, _coastTerrain);
    _preparedGround =
        identical(coast.fragmentSceneIdentity, geometry.fragmentSceneIdentity)
        ? _preparedCoast
        : prepare(geometry, _previewExtra, _previewTerrain);
    final result = _preparedGround!;
    _surfaceStats = {
      'terrain_mode': 'prepared',
      if (widget.diagnosticNow != null) ...{
        'terrain_ticket': _terrainTicket,
        'previous_preview_ticket': hadPreview ? oldTicket : null,
        'promotion_offered': offered,
        'promotion_accepted': accepted,
        'same_fragment_scene': offered,
        'same_material': sameMaterial,
        'promotion': !hadPreview
            ? 'not_offered'
            : accepted
            ? 'accepted'
            : 'rejected',
        'promotion_reason': !hadPreview
            ? 'no_previous_preview'
            : accepted
            ? 'same_fragment_scene_and_material; component_exact_check_required'
            : offered
            ? 'material_changed'
            : 'different_fragment_scene',
        'terrain_input_changes': changes,
        'terrain_component_decisions': decisions,
        'terrain_component_decisions_omitted': omittedDecisions,
      },
      'terrain_chunk_counts_complete': result.chunkCountsComplete,
      'terrain_touched_chunks': result.touchedChunks,
      'terrain_reused_chunks': result.reusedChunks,
      'terrain_touched_edges': result.touchedEdges,
      'terrain_reused_edges': result.reusedEdges,
      'terrain_prepare_us': result.durationUs,
      'terrain_rebuilt_components': result.rebuiltComponents,
      'terrain_fallback_reasons': result.fallbackReasons,
      'terrain_fallback_us': result.fallbackUs,
    };
  }

  DuskSurface? _surface(ForestGeometry geometry) {
    final material = widget.theme == MapArtworkTheme.dusk
        ? widget.svgPictures?.duskMaterials
        : null;
    if (material == null) {
      _preparedGround = null;
      _preparedCoast = null;
      return _duskSurface = null;
    }
    if (widget.usePreparedTerrain) {
      _prepareTerrain(geometry, material);
      return _duskSurface = null;
    }
    _preparedGround = null;
    _preparedCoast = null;
    final coast = widget.shoreGeometry ?? geometry;
    final basic = widget.basicPieces.where((piece) => !piece.preview).toList();
    final reasons = <String>[
      if (_duskSurface == null) 'cold_instance',
      if (!identical(_surfaceScene, coast.fragmentSceneIdentity)) 'coast_scene',
      if (!listEquals(_surfaceBasic, basic)) 'basic_land',
      if (_surfaceCinema != widget.legacyCinemaGround) 'legacy_cinema',
      if (!identical(_pictureMaterials, material)) 'materials',
    ];
    if (_duskSurface == null ||
        !identical(_surfaceScene, coast.fragmentSceneIdentity) ||
        !listEquals(_surfaceBasic, basic) ||
        _surfaceCinema != widget.legacyCinemaGround ||
        !identical(_pictureMaterials, material)) {
      _surfaceScene = coast.fragmentSceneIdentity;
      _surfaceBasic = basic;
      _surfaceCinema = widget.legacyCinemaGround;
      _duskSurface = DuskSurface(
        coast,
        basic,
        _surfaceCinema,
        material,
        previewCell: widget.previewCell,
        diagnosticNow: widget.diagnosticNow,
        onPrepared: (stats) =>
            _surfaceStats = {'surface_miss_causes': reasons, ...stats},
      );
    }
    return _duskSurface;
  }

  Object? _pictureScene;
  MapArtworkTheme? _pictureTheme;
  Object? _pictureBase;
  Set<ForestLandFragment> _previewPictures = {};
  Set<ForestLandFragment> _baseRemovedPictures = {};

  @override
  void didUpdateWidget(covariant ForestGround oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.usePreparedTerrain != widget.usePreparedTerrain) {
      for (final picture in _blockPictures.values) {
        picture.dispose();
      }
      _blockPictures.clear();
      _pictureScene = null;
      _pictureBase = null;
    }
    if (oldWidget.theme != widget.theme) {
      _worldGeometry = null;
      _worldLayer = null;
      _blockLayers.clear();
    }
  }

  @override
  void dispose() {
    _shoreMesh?.dispose();
    for (final picture in _blockPictures.values) {
      picture.dispose();
    }
    super.dispose();
  }

  Rect _fragmentBounds(ForestLandFragment fragment) {
    Rect? bounds;
    for (final part in fragment.landParts) {
      final clipped = part.path.getBounds().intersect(part.clip);
      if (!clipped.isEmpty) {
        bounds = bounds == null ? clipped : bounds.expandToInclude(clipped);
      }
    }
    return (bounds ?? Rect.zero).inflate(2);
  }

  Map<Object, RetainedPicture> _pictures(ForestGeometry geometry) {
    final started = widget.diagnosticNow?.call();
    final previousSurface = _duskSurface;
    final previousPrepared = _preparedGround;
    _surface(geometry);
    final surfaceHit = widget.usePreparedTerrain
        ? identical(previousPrepared, _preparedGround)
        : identical(previousSurface, _duskSurface);
    final surfaceStats = Map<String, Object?>.of(_surfaceStats);
    final surfaceUs = started == null
        ? null
        : widget.diagnosticNow!() - started;
    var created = 0;
    var disposed = 0;
    if (widget.usePreparedTerrain && _preparedGround != null) {
      final report = widget.onPictureStats;
      if (report != null) {
        final data = {
          'phase': 'retained',
          'hit': surfaceHit,
          'created': 0,
          'disposed': 0,
          'retained': _blockPictures.length,
          'terrain_mode': 'prepared',
          'duration_us': ?surfaceUs,
          'surface_us': ?surfaceUs,
          'surface_hit': surfaceHit,
          'surface_start_us': ?started,
          if (started != null && surfaceUs != null)
            'surface_end_us': started + surfaceUs,
          'fragment_record_us': 0,
          if (!surfaceHit) ...surfaceStats,
        };
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) report(data);
        });
      }
      return const {};
    }
    final materials = widget.theme == MapArtworkTheme.dusk
        ? widget.svgPictures?.duskMaterials
        : null;
    if (_pictureTheme != widget.theme ||
        !identical(_pictureMaterials, materials)) {
      _pictureMaterials = materials;
      for (final picture in _blockPictures.values) {
        picture.dispose();
        disposed++;
      }
      _blockPictures.clear();
      _pictureScene = null;
      _pictureBase = null;
      _previewPictures = {};
      _baseRemovedPictures = {};
      _pictureTheme = widget.theme;
    }
    final scene = geometry.fragmentSceneIdentity;
    if (identical(_pictureScene, scene)) {
      final report = widget.onPictureStats;
      if (report != null) {
        final duration = started == null
            ? null
            : widget.diagnosticNow!() - started;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            report({
              'phase': 'retained',
              'hit': true,
              'created': created,
              'disposed': disposed,
              'retained': _blockPictures.length,
              'duration_us': ?duration,
              'surface_us': ?surfaceUs,
              'surface_hit': surfaceHit,
              'surface_start_us': ?started,
              if (started != null && surfaceUs != null)
                'surface_end_us': started + surfaceUs,
              'retained_start_us': ?started,
              if (started != null && duration != null)
                'retained_end_us': started + duration,
              if (!surfaceHit) ...surfaceStats,
              'fragment_record_us': duration == null
                  ? null
                  : duration - (surfaceUs ?? 0),
            });
          }
        });
      }
      return _blockPictures;
    }

    void forget(Iterable<Object> items) {
      for (final item in items) {
        final picture = _blockPictures.remove(item);
        if (picture != null) {
          picture.dispose();
          disposed++;
        }
      }
    }

    void prepare(Object item) {
      _blockPictures.putIfAbsent(item, () {
        created++;
        return RetainedPicture.record((canvas) {
          final palette = widget.themePalette ?? geometry.catalog.palette;
          if (item is ForestLandFragment) {
            final fill =
                materials?.meadow(origin: item.origin) ??
                (Paint()..color = palette['meadow']!);
            // Fill shared interiors before the antialiased edge can reveal water.
            final underlay = widget.theme == MapArtworkTheme.dusk
                ? (materials?.meadow(origin: item.origin, antiAlias: false) ??
                      (Paint()
                        ..color = palette['meadow']!
                        ..isAntiAlias = false))
                : null;
            for (final part in item.landParts) {
              canvas.save();
              canvas.clipRect(part.clip, doAntiAlias: false);
              if (underlay != null) canvas.drawPath(part.path, underlay);
              canvas.drawPath(part.path, fill);
              canvas.restore();
            }
            final stroke = Paint()
              ..color = palette['bankLight']!
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5;
            if (materials == null) {
              for (final path in item.shore) {
                canvas.drawPath(path, stroke);
              }
            }
          } else {
            final block = item as ForestBlock;
            canvas.drawPath(
              block.geometry.land,
              materials?.meadow() ?? (Paint()..color = palette['meadow']!),
            );
            if (materials == null) {
              canvas.drawPath(
                block.geometry.land,
                Paint()
                  ..color = palette['bankLight']!
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2.5,
              );
            }
          }
        }, bounds: item is ForestLandFragment ? _fragmentBounds(item) : null);
      });
    }

    final base = geometry.fragmentBaseIdentity;
    if (base != null && identical(base, _pictureScene)) {
      // A committed preview becomes the base; its old displaced fragments
      // can be released only after the new base has become the active scene.
      if (_pictureBase != null) forget(_baseRemovedPictures);
      _pictureBase = base;
      _previewPictures = geometry.addedFragments.toSet();
      _baseRemovedPictures = geometry.removedFragments.toSet();
      for (final item in _previewPictures) {
        prepare(item);
      }
    } else if (base != null && identical(base, _pictureBase)) {
      final next = geometry.addedFragments.toSet();
      forget(_previewPictures.difference(next));
      _previewPictures = next;
      _baseRemovedPictures = geometry.removedFragments.toSet();
      for (final item in next) {
        prepare(item);
      }
    } else if (_pictureBase != null && identical(scene, _pictureBase)) {
      forget(_previewPictures);
      _previewPictures = {};
      _baseRemovedPictures = {};
      _pictureBase = null;
    } else {
      forget(_blockPictures.keys.toList());
      _previewPictures = {};
      _baseRemovedPictures = {};
      _pictureBase = null;
      if (geometry.fragments.isEmpty) {
        for (final item in geometry.blocks) {
          prepare(item);
        }
      } else {
        for (final item in geometry.fragments) {
          prepare(item);
        }
      }
    }
    _pictureScene = scene;
    final report = widget.onPictureStats;
    if (report != null) {
      final retained = _blockPictures.length;
      final duration = started == null
          ? null
          : widget.diagnosticNow!() - started;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          report({
            'phase': 'retained',
            'hit': false,
            'created': created,
            'disposed': disposed,
            'retained': retained,
            'duration_us': ?duration,
            'surface_us': ?surfaceUs,
            'surface_hit': surfaceHit,
            'surface_start_us': ?started,
            if (started != null && surfaceUs != null)
              'surface_end_us': started + surfaceUs,
            'retained_start_us': ?started,
            if (started != null && duration != null)
              'retained_end_us': started + duration,
            if (!surfaceHit) ...surfaceStats,
            'fragment_record_us': duration == null
                ? null
                : duration - (surfaceUs ?? 0),
          });
        }
      });
    }
    return _blockPictures;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final camera = widget.camera;
      final geometry = widget.geometry;
      final origin = widget.origin;
      final projection = widget.projection;
      final perspective = widget.perspective;
      final showBackground = widget.showBackground;
      final side = camera?.calibrationSide ?? constraints.maxWidth;
      final unit = side / 7;
      final view =
          camera ??
          BoardCamera(
            viewport: Offset.zero & constraints.biggest,
            calibrationSide: side,
            worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
            viewportFocus: projection.project(const Offset(.5, .5)) * side,
            projection: projection,
          );
      final transform = view.matrix..scaleByDouble(1 / unit, 1 / unit, 1, 1);
      final pictures = _pictures(geometry);
      final shoreMesh = _prepareShoreMesh(view);
      return IgnorePointer(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (showBackground)
              Positioned.fill(
                child: ColoredBox(color: geometry.catalog.palette['lake']!),
              ),
            if (showBackground)
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.topLeft,
                  transform: transform,
                  child: const CustomPaint(painter: WaterWaves()),
                ),
              ),
            if (widget.shoreUnderlay != null)
              Positioned.fill(
                child: CustomPaint(painter: widget.shoreUnderlay),
              ),
            Positioned.fill(
              child: CustomPaint(
                painter: _ForestPainter(
                  geometry,
                  origin,
                  projection,
                  perspective,
                  view,
                  pictures,
                  _duskSurface,
                  shoreMesh,
                  widget.usePreparedTerrain ? _preparedGround : null,
                  widget.usePreparedTerrain ? _preparedCoast : null,
                  widget.usePreparedTerrain ? _marks(geometry) : null,
                  widget.svgPictures,
                  widget.basicPieces,
                  widget.basicPreviewDecoration,
                  widget.legacyCinemaGround,
                  widget.onDrawn,
                  widget.onPaintStats,
                  widget.previewCell,
                  _visiblePieces,
                  widget.theme,
                  widget.themePalette ?? geometry.catalog.palette,
                  widget.diagnosticNow,
                  widget.usePreparedTerrain,
                  widget.usePreparedTerrain ? _indexes(geometry) : null,
                ),
              ),
            ),
            if (widget.svgPictures == null)
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.topLeft,
                  transform: transform,
                  child: _world(geometry, unit),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _world(ForestGeometry geometry, double unit) {
    if (identical(_worldGeometry, geometry) && _worldUnit == unit) {
      return _worldLayer!;
    }
    if (_worldUnit != unit) _blockLayers.clear();
    _worldGeometry = geometry;
    _worldUnit = unit;
    if (geometry.blocks.isEmpty) {
      return _worldLayer = _buildWorld(geometry, unit);
    }
    _blockLayers.removeWhere(
      (block, _) =>
          !geometry.blocks.contains(block) &&
          !geometry.stableBlocks.contains(block),
    );
    final worldSize = waterBoardSize * unit;
    return _worldLayer = OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: worldSize,
      maxWidth: worldSize,
      minHeight: worldSize,
      maxHeight: worldSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final block in geometry.blocks)
            _blockLayers.putIfAbsent(block, () {
              final bounds = _blockBounds(block);
              return Positioned.fromRect(
                rect: Rect.fromLTRB(
                  bounds.left * unit / 128,
                  bounds.top * unit / 128,
                  bounds.right * unit / 128,
                  bounds.bottom * unit / 128,
                ),
                child: RepaintBoundary(
                  child: _buildWorld(
                    block.geometry,
                    unit,
                    block: block,
                    worldOrigin: bounds.topLeft,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Rect _blockBounds(ForestBlock block) {
    var bounds = block.bounds;
    for (final piece in block.geometry.pieces.where(
      (p) => block.contains(p.cell),
    )) {
      final extent = block.geometry.catalog.artworks[piece.artworkId]!.extent;
      bounds = bounds.expandToInclude(
        Rect.fromLTWH(
          piece.cell.column * 128.0,
          piece.cell.row * 128.0,
          extent * 128.0,
          extent * 128.0,
        ),
      );
    }
    for (final mark in block.geometry.marks.where(
      (mark) =>
          mark.shore && mark.owner != null && block.contains(mark.owner!.cell),
    )) {
      final radius =
          math.max(
            mark.sprite.pin.distance,
            (Offset(mark.sprite.size.width, mark.sprite.size.height) -
                    mark.sprite.pin)
                .distance,
          ) *
          mark.scale;
      bounds = bounds.expandToInclude(
        Rect.fromCircle(center: mark.worldPin, radius: radius),
      );
    }
    return bounds;
  }

  Widget _buildWorld(
    ForestGeometry geometry,
    double unit, {
    ForestBlock? block,
    Offset worldOrigin = Offset.zero,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final piece in geometry.pieces)
          if (block == null || block.contains(piece.cell))
            Positioned(
              key: piece.artworkId.startsWith('holdsteg_')
                  ? ValueKey(('station', piece.cell, piece.artworkId))
                  : ValueKey(('tile', piece.cell)),
              left: (piece.cell.column - worldOrigin.dx / 128) * unit,
              top: (piece.cell.row - worldOrigin.dy / 128) * unit,
              width: geometry.catalog.artworks[piece.artworkId]!.extent * unit,
              height: geometry.catalog.artworks[piece.artworkId]!.extent * unit,
              child: RotatedBox(
                quarterTurns: piece.turns,
                child: SvgPicture.asset(
                  widget.theme.asset(
                    geometry.catalog.artworks[piece.artworkId]!.ground,
                  ),
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
        for (final mark in geometry.marks.where((mark) => mark.shore))
          if (block == null ||
              (mark.owner != null && block.contains(mark.owner!.cell)))
            Positioned(
              key: ValueKey(
                'forest-shore-${mark.sprite.asset}-${mark.worldPin.dx}-${mark.worldPin.dy}',
              ),
              left:
                  ((mark.worldPin.dx - worldOrigin.dx) / 128 -
                      mark.sprite.pin.dx * mark.scale / 128) *
                  unit,
              top:
                  ((mark.worldPin.dy - worldOrigin.dy) / 128 -
                      mark.sprite.pin.dy * mark.scale / 128) *
                  unit,
              width: mark.sprite.size.width * mark.scale * unit / 128,
              height: mark.sprite.size.height * mark.scale * unit / 128,
              child: Transform.rotate(
                angle: mark.rotation * math.pi / 180,
                alignment: Alignment(
                  mark.sprite.pin.dx * 2 / mark.sprite.size.width - 1,
                  mark.sprite.pin.dy * 2 / mark.sprite.size.height - 1,
                ),
                child: SvgPicture.asset(
                  widget.theme.asset(mark.sprite.asset),
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
      ],
    );
  }
}

/// Exposes projected feet and bounds so props can share the caller's depth sort.
class ForestProjectedProp {
  const ForestProjectedProp(
    this.mark,
    this.bounds,
    this.depth, {
    this.compositionAnchor,
  });
  final ForestMark mark;
  final Rect bounds;
  final double depth;

  /// The companion hero's projected depth and world pin, even if offscreen.
  final (double, Offset)? compositionAnchor;
  Widget widget({Widget? image}) => Positioned.fromRect(
    key: ValueKey(
      'forest-prop-${mark.sprite.asset}-${mark.worldPin.dx}-${mark.worldPin.dy}',
    ),
    rect: bounds,
    child:
        image ??
        SvgPicture.asset(
          mark.sprite.asset,
          fit: BoxFit.fill,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
  );
}

List<ForestProjectedProp> forestProjectedProps(
  ForestGeometry geometry,
  Cell origin,
  BoardProjection projection,
  double side, {
  BoardCamera? camera,
}) {
  final view =
      camera ??
      BoardCamera(
        viewport: Offset.zero & Size.square(side),
        calibrationSide: side,
        worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
        viewportFocus: projection.project(const Offset(.5, .5)) * side,
        projection: projection,
      );
  final result = <ForestProjectedProp>[];
  final trainHeroAnchors = <ForestPiece, (double, Offset)>{};
  for (final mark in geometry.marks.where((mark) => !mark.shore)) {
    final worldPin = mark.worldPin / 128;
    final foot = view.project(worldPin);
    final owner = mark.owner;
    if (owner?.artworkId == 'csillagvonat_2x2' &&
        mark.sprite.asset.endsWith('/csillagvonat_hero.svg')) {
      trainHeroAnchors[owner!] = (foot.dy, mark.worldPin);
    }
    final scale = view.uprightScale(worldPin) * mark.scale;
    final topLeft = foot - mark.sprite.pin * scale;
    final bounds =
        topLeft &
        Size(mark.sprite.size.width * scale, mark.sprite.size.height * scale);
    if (!bounds.overlaps(view.viewport)) continue;
    result.add(
      ForestProjectedProp(
        mark,
        topLeft &
            Size(
              mark.sprite.size.width * scale,
              mark.sprite.size.height * scale,
            ),
        foot.dy,
      ),
    );
  }
  for (var index = 0; index < result.length; index++) {
    final prop = result[index];
    final anchor = trainHeroAnchors[prop.mark.owner];
    if (anchor != null &&
        prop.mark.sprite.asset.endsWith('/csillagvonat_annex.svg')) {
      result[index] = ForestProjectedProp(
        prop.mark,
        prop.bounds,
        prop.depth,
        compositionAnchor: anchor,
      );
    }
  }
  result.sort((a, b) => a.depth.compareTo(b.depth));
  return result;
}

/// Props in one composited object share the hero's depth in the board stack.
class ForestProjectedPropGroup {
  const ForestProjectedPropGroup(this.props, {this.compositionAnchor});

  final List<ForestProjectedProp> props;
  final (double, Offset)? compositionAnchor;
  double get depth => compositionAnchor?.$1 ?? props.first.depth;
  Offset get sortPin => compositionAnchor?.$2 ?? props.first.mark.worldPin;
}

/// The 2×2 train's platform is painted over its train as one artwork. Other
/// marks retain their own projected depth and continue through the shared sort.
List<ForestProjectedPropGroup> forestProjectedPropGroups(
  List<ForestProjectedProp> props,
) {
  final heroes = <ForestPiece, ForestProjectedProp>{};
  final annexes = <ForestPiece, ForestProjectedProp>{};
  for (final prop in props) {
    final owner = prop.mark.owner;
    if (owner?.artworkId != 'csillagvonat_2x2') continue;
    final asset = prop.mark.sprite.asset;
    if (asset.endsWith('/csillagvonat_hero.svg')) {
      heroes[owner!] = prop;
    } else if (asset.endsWith('/csillagvonat_annex.svg')) {
      annexes[owner!] = prop;
    }
  }
  final result = <ForestProjectedPropGroup>[];
  for (final prop in props) {
    final owner = prop.mark.owner;
    final hero = heroes[owner];
    final annex = annexes[owner];
    if (hero != null && annex != null) {
      if (identical(prop, annex)) continue;
      if (identical(prop, hero)) {
        result.add(ForestProjectedPropGroup([hero, annex]));
        continue;
      }
    }
    result.add(
      ForestProjectedPropGroup(
        [prop],
        compositionAnchor: identical(prop, annex)
            ? prop.compositionAnchor
            : null,
      ),
    );
  }
  return result;
}

typedef _BasicPiece = ({Cell cell, String road, int turns, bool preview});
typedef _GroundKey = (Cell, String, int, int, int);

/// Retains ordered spatial buckets until the scene or coverage window changes.
class _VisiblePieceCache {
  ForestGeometry? _geometry;
  List<_BasicPiece>? _basic;
  final Map<(int, int), Set<_GroundKey>> _groundBuckets = {};
  final Map<(int, int), Set<_BasicPiece>> _basicBuckets = {};
  Map<_GroundKey, List<int>> _groundPositions = {};
  Map<_BasicPiece, List<int>> _basicPositions = {};
  Object? _coverage;
  (List<ForestPiece>, List<_BasicPiece>)? _result;

  (List<ForestPiece>, List<_BasicPiece>) resolve(
    ForestGeometry geometry,
    List<_BasicPiece> basic,
    Rect? bounds,
  ) {
    if (!identical(_geometry, geometry) || !listEquals(_basic, basic)) {
      final oldGeometry = _geometry;
      if (oldGeometry != null &&
          !identical(oldGeometry.catalog, geometry.catalog)) {
        _groundBuckets.clear();
        _groundPositions = {};
      }
      _coverage = null;
      final groundPositions = <_GroundKey, List<int>>{};
      for (final (index, piece) in geometry.pieces.indexed) {
        final key = (
          piece.cell,
          piece.artworkId,
          piece.turns,
          piece.seed,
          piece.artVersion,
        );
        groundPositions.putIfAbsent(key, () => []).add(index);
      }
      void updateGround(_GroundKey key, bool add) {
        final extent = geometry.catalog.artworks[key.$2]!.extent;
        for (var y = 0; y < extent; y++) {
          for (var x = 0; x < extent; x++) {
            final cell = (key.$1.column + x, key.$1.row + y);
            if (BoardMetrics.enabled) BoardMetrics.spatialIndexCellsChanged++;
            if (add) {
              _groundBuckets.putIfAbsent(cell, () => {}).add(key);
            } else {
              final bucket = _groundBuckets[cell];
              bucket?.remove(key);
              if (bucket?.isEmpty == true) _groundBuckets.remove(cell);
            }
          }
        }
      }

      for (final key in _groundPositions.keys) {
        if (!groundPositions.containsKey(key)) updateGround(key, false);
      }
      for (final key in groundPositions.keys) {
        if (!_groundPositions.containsKey(key)) updateGround(key, true);
      }
      final basicPositions = <_BasicPiece, List<int>>{};
      for (final (index, piece) in basic.indexed) {
        basicPositions.putIfAbsent(piece, () => []).add(index);
      }
      for (final piece in _basicPositions.keys) {
        if (!basicPositions.containsKey(piece)) {
          final cell = (piece.cell.column, piece.cell.row);
          if (BoardMetrics.enabled) BoardMetrics.spatialIndexCellsChanged++;
          final bucket = _basicBuckets[cell];
          bucket?.remove(piece);
          if (bucket?.isEmpty == true) _basicBuckets.remove(cell);
        }
      }
      for (final piece in basicPositions.keys) {
        if (!_basicPositions.containsKey(piece)) {
          if (BoardMetrics.enabled) BoardMetrics.spatialIndexCellsChanged++;
          _basicBuckets
              .putIfAbsent((piece.cell.column, piece.cell.row), () => {})
              .add(piece);
        }
      }
      _geometry = geometry;
      _basic = basic;
      _groundPositions = groundPositions;
      _basicPositions = basicPositions;
    }
    if (bounds == null) return (const [], const []);
    // The projected bounds already include the wall drop and screen AA margin.
    final expanded = bounds.inflate(.15);
    final coverage = (
      expanded.left.floor(),
      expanded.top.floor(),
      expanded.right.ceil() - 1,
      expanded.bottom.ceil() - 1,
    );
    if (_coverage == coverage && _result != null) return _result!;
    final grounds = <int>{};
    final basics = <int>{};
    for (var y = coverage.$2; y <= coverage.$4; y++) {
      for (var x = coverage.$1; x <= coverage.$3; x++) {
        for (final key in _groundBuckets[(x, y)] ?? const <_GroundKey>{}) {
          grounds.addAll(_groundPositions[key]!);
        }
        for (final key in _basicBuckets[(x, y)] ?? const <_BasicPiece>{}) {
          basics.addAll(_basicPositions[key]!);
        }
      }
    }
    final groundOrder = grounds.toList()..sort();
    final basicOrder = basics.toList()..sort();
    _coverage = coverage;
    return _result = (
      [for (final index in groundOrder) geometry.pieces[index]],
      [for (final index in basicOrder) basic[index]],
    );
  }
}

/// Conservative world-space bounds of everything that could paint into the
/// viewport. A 3D shore wall extends down in screen space, so include ground
/// just above the viewport as well. The camera transform itself is unchanged.
Rect? _visibleWorldBounds(BoardCamera camera, double wallDrop) {
  const antialiasMargin = 4.0;
  final viewport = camera.viewport;
  final expandedCamera = BoardCamera(
    viewport: Rect.fromLTRB(
      viewport.left - antialiasMargin,
      viewport.top - wallDrop - antialiasMargin,
      viewport.right + antialiasMargin,
      viewport.bottom + antialiasMargin,
    ),
    calibrationSide: camera.calibrationSide,
    worldFocus: camera.worldFocus,
    viewportFocus: camera.viewportFocus,
    projection: camera.projection,
    zoom: camera.zoom,
    worldBounds: camera.worldBounds.inflate(2),
    constrainZoomOut: false,
  );
  final polygon = expandedCamera.clippedWorldPolygon(
    expandedCamera.worldBounds,
  );
  if (polygon.isEmpty) return null;
  var left = polygon.first.dx;
  var top = polygon.first.dy;
  var right = left;
  var bottom = top;
  for (final point in polygon.skip(1)) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

class _PortOverlay {
  _PortOverlay(this.masks, this.clips, this.joins);
  final Map<Cell, List<Rect>> masks;
  final Map<(Cell, Rect), Path> clips;
  final List<(Rect, Color)> joins;
}

_PortOverlay _preparePortOverlay(
  ForestGeometry geometry,
  List<ForestPiece> ground,
  List<_BasicPiece> basic,
  ForestPictureCatalog svg,
  MapArtworkTheme theme,
  Cell? previewCell,
  Map<String, Color> palette, {
  required bool hasMaterials,
  required bool buildClips,
}) {
  String assetFor(String asset) =>
      hasMaterials ? theme.groundAsset(asset) : theme.asset(asset);
  final ports = <Offset, Map<int, ({Cell cell, Color color})>>{};
  void addPorts(ForestArtwork art, Cell cell, int turns, Color color) {
    final far = art.extent * 128.0;
    for (final port in art.ports.where((port) => port.surface == 'earth')) {
      var p = port.point;
      for (var i = 0; i < turns % 4; i++) {
        p = Offset(far - p.dy, p.dx);
      }
      p += Offset(cell.column * 128.0, cell.row * 128.0);
      (ports[p] ??= {})[(port.side + turns) % 4] = (cell: cell, color: color);
    }
  }

  for (final piece in ground) {
    final art = geometry.catalog.artworks[piece.artworkId]!;
    if (piece.cell != previewCell && svg.contains(assetFor(art.ground))) {
      addPorts(art, piece.cell, piece.turns, palette['trail']!);
    }
  }
  for (final piece in basic) {
    if (piece.preview || !svg.contains(assetFor(piece.road))) continue;
    final id = switch (piece.road.split('/').last) {
      'road_straight.svg' => 'straight_meadow',
      'road_curve.svg' => 'curve_meadow',
      'road_tee.svg' => 'tee_glade',
      _ => null,
    };
    if (id != null) {
      addPorts(
        geometry.catalog.artworks[id]!,
        piece.cell,
        piece.turns,
        WaterVisual.duskBasicTrail,
      );
    }
  }
  final masks = <Cell, List<Rect>>{};
  final joins = <(Rect, Color)>[];
  for (final entry in ports.entries) {
    for (final side in [0, 1]) {
      final first = entry.value[side], second = entry.value[side + 2];
      if (first == null || second == null || first.cell == second.cell) {
        continue;
      }
      final rect = Rect.fromCenter(
        center: entry.key,
        width: side == 0 ? 18 : 4,
        height: side == 0 ? 4 : 18,
      );
      (masks[first.cell] ??= []).add(rect);
      (masks[second.cell] ??= []).add(rect);
      joins.add((rect, WaterVisual.duskJoinedTrail(first.color, second.color)));
    }
  }
  final clips = <(Cell, Rect), Path>{};
  void clip(Cell cell, Rect rect) {
    final excluded = masks[cell];
    if (excluded == null) return;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(8));
    for (final area in excluded) {
      path.addRect(area);
    }
    clips[(cell, rect)] = path;
  }

  if (buildClips) {
    for (final piece in ground) {
      final extent = geometry.catalog.artworks[piece.artworkId]!.extent * 128.0;
      clip(
        piece.cell,
        Rect.fromLTWH(
          piece.cell.column * 128.0,
          piece.cell.row * 128.0,
          extent,
          extent,
        ),
      );
    }
  }
  if (buildClips) {
    for (final piece in basic) {
      clip(
        piece.cell,
        Rect.fromLTWH(
          piece.cell.column * 128.0,
          piece.cell.row * 128.0,
          128,
          128,
        ),
      );
    }
  }
  return _PortOverlay(masks, clips, joins);
}

class _ShoreMarkIndex extends WorldBoundsIndex<ForestMark> {
  _ShoreMarkIndex(Iterable<ForestMark> marks)
    : super(marks.where((mark) => mark.shore), (mark) {
        final radius =
            (mark.sprite.size.width.abs() +
                mark.sprite.size.height.abs() +
                mark.sprite.pin.dx.abs() +
                mark.sprite.pin.dy.abs()) *
            mark.scale.abs();
        return Rect.fromCircle(center: mark.worldPin, radius: radius);
      });
}

class _GroundVisibilityIndexes {
  _GroundVisibilityIndexes(ForestGeometry geometry)
    : fragments = WorldBoundsIndex(
        geometry.fragments,
        (fragment) => Rect.fromLTRB(
          fragment.origin.dx - 24,
          fragment.origin.dy - 24,
          fragment.origin.dx + 152,
          fragment.origin.dy + 152,
        ),
      ),
      blocks = WorldBoundsIndex(
        geometry.blocks,
        (block) => block.bounds.inflate(128),
      );
  final WorldBoundsIndex<ForestLandFragment> fragments;
  final WorldBoundsIndex<ForestBlock> blocks;
}

typedef _GroundPart = (ForestGeometry, Rect?, ForestBlock?);

/// One camera's submission inputs; all geometry work precedes paint.
class _ForestPaintFrame {
  _ForestPaintFrame(
    this.ground,
    this.basic,
    this.fragments,
    this.parts,
    this.walls,
    this.marks,
    this.ports,
    this.fill,
    this.stroke,
    this.extraUnderlayFill,
    this.land,
    this.prepareUs,
  );
  final List<ForestPiece> ground;
  final List<_BasicPiece> basic;
  final List<ForestLandFragment> fragments;
  final List<_GroundPart> parts;
  final (Path, Path)? walls;
  final List<ForestMark> marks;
  final _PortOverlay? ports;
  final Paint fill, stroke;
  final Paint? extraUnderlayFill;
  final Map<ForestGeometry, Path> land;
  final int prepareUs;
}

class _ForestPainter extends CustomPainter {
  _ForestPainter(
    this.geometry,
    this.origin,
    this.projection,
    this.perspective,
    this.camera,
    this.pictures,
    this.duskSurface,
    this.preparedShoreMesh,
    this.preparedGround,
    this.preparedCoast,
    this.shoreMarkIndex,
    this.svgPictures,
    this.basicPieces,
    this.basicPreviewDecoration,
    this.legacyCinemaGround,
    this.onDrawn,
    this.onPaintStats,
    this.previewCell,
    this.visiblePieces,
    this.theme,
    this.palette,
    this.diagnosticNow,
    this.usePreparedFrame,
    this.visibilityIndexes,
  ) {
    if (usePreparedFrame) _preparedFrame = _prepareFrame();
  }
  final bool usePreparedFrame;
  final _GroundVisibilityIndexes? visibilityIndexes;
  _ForestPaintFrame? _preparedFrame;
  final PreparedDuskShoreMesh? preparedShoreMesh;
  final _ShoreMarkIndex? shoreMarkIndex;
  final PreparedTerrainComponents? preparedGround;
  final PreparedTerrainComponents? preparedCoast;
  final ValueGetter<int>? diagnosticNow;
  final BoxDecoration? basicPreviewDecoration;
  final ({Cell cell, int extent, String asset})? legacyCinemaGround;
  final ValueChanged<List<ForestDraw>>? onDrawn;
  final ValueChanged<Map<String, Object?>>? onPaintStats;
  final Cell? previewCell;
  final _VisiblePieceCache visiblePieces;
  final MapArtworkTheme theme;
  final Map<String, Color> palette;
  final ForestPictureCatalog? svgPictures;
  final List<({Cell cell, String road, int turns, bool preview})> basicPieces;
  final BoardCamera camera;
  final ForestGeometry geometry;
  final DuskSurface? duskSurface;
  final Map<Object, RetainedPicture> pictures;
  final Cell origin;
  final BoardProjection projection;
  final bool perspective;

  Offset _project(Offset p, double side) => camera.project(p / 128);

  bool _fragmentVisible(ForestLandFragment fragment, Rect visible) {
    // Cell fragments occupy [0, 128]²; corner fragments occupy [-21, 21]².
    // The padding covers the shore stroke and both kinds without inspecting
    // or rebuilding paths during a camera change.
    final origin = fragment.origin / 128;
    const padding = 24 / 128;
    return Rect.fromLTRB(
      origin.dx - padding,
      origin.dy - padding,
      origin.dx + 1 + padding,
      origin.dy + 1 + padding,
    ).overlaps(visible);
  }

  (Path, Path) _prepareWalls(
    List<ForestLandFragment> visibleFragments,
    List<_GroundPart> parts,
    double drop,
  ) {
    final side = camera.calibrationSide;
    final hasFragments = geometry.fragments.isNotEmpty;
    final wallDrop = Offset(0, drop);
    final walls = Path();
    final highlights = Path();
    final edges = hasFragments
        ? visibleFragments.expand(
            (fragment) =>
                fragment.boundary.map((edge) => (edge, fragment.origin)),
          )
        : parts.expand(
            (part) => part.$1.boundary
                .where((edge) {
                  final bounds = part.$2;
                  return bounds == null ||
                      bounds.contains((edge.a + edge.b) / 2);
                })
                .map((edge) => (edge, Offset.zero)),
          );
    for (final (edge, origin) in edges) {
      final worldA = edge.a + origin;
      final worldB = edge.b + origin;
      final midpoint = (worldA + worldB) / 2;
      final a = _project(worldA, side), b = _project(worldB, side);
      final outer =
          _project(midpoint + edge.outward * 3, side) -
          _project(midpoint, side);
      // A side-facing segment may project to exactly zero vertical normal;
      // excluding it leaves a visible slit between two front-facing faces.
      if (outer.dy > 0 ||
          (theme == MapArtworkTheme.dusk && outer.dy.abs() < 1e-9)) {
        walls.addPolygon([a, b, b + wallDrop, a + wallDrop], true);
        highlights.addPolygon([
          a,
          b,
          b + wallDrop * .5,
          a + wallDrop * .5,
        ], true);
      }
    }
    return (walls, highlights);
  }

  _ForestPaintFrame _prepareFrame() {
    final stopwatch = onPaintStats == null ? null : (Stopwatch()..start());
    final drop = perspective
        ? camera.calibrationSide *
              camera.zoom /
              7 *
              (theme == MapArtworkTheme.dusk ? .14 : .09)
        : 0.0;
    final visible = _visibleWorldBounds(camera, drop);
    final worldBounds = visible == null
        ? null
        : Rect.fromLTRB(
            visible.left * 128,
            visible.top * 128,
            visible.right * 128,
            visible.bottom * 128,
          );
    final selected = visiblePieces.resolve(geometry, basicPieces, visible);
    final hasFragments = geometry.fragments.isNotEmpty;
    final fragments = hasFragments && preparedGround == null && visible != null
        ? usePreparedFrame
              ? visibilityIndexes!.fragments.visible(worldBounds!, exact: true)
              : geometry.fragments
                    .where((fragment) => _fragmentVisible(fragment, visible))
                    .toList(growable: false)
        : const <ForestLandFragment>[];
    final blocks = usePreparedFrame && worldBounds != null
        ? visibilityIndexes!.blocks.visible(worldBounds)
        : geometry.blocks;
    final parts = preparedGround != null || hasFragments
        ? <_GroundPart>[]
        : geometry.blocks.isEmpty
        ? <_GroundPart>[(geometry, null, null)]
        : <_GroundPart>[
            for (final block in blocks)
              if (camera
                  .clippedWorldPolygon(
                    Rect.fromLTRB(
                      block.bounds.left / 128 - 1,
                      block.bounds.top / 128 - 1,
                      block.bounds.right / 128 + 1,
                      block.bounds.bottom / 128 + 1,
                    ),
                  )
                  .isNotEmpty)
                (block.geometry, block.bounds, block),
          ];
    final materials = theme == MapArtworkTheme.dusk
        ? svgPictures?.duskMaterials
        : null;
    final walls = perspective && materials == null
        ? _prepareWalls(fragments, parts, drop)
        : null;
    final marks = usePreparedFrame
        ? worldBounds == null
              ? const <ForestMark>[]
              : shoreMarkIndex!.visible(worldBounds)
        : geometry.marks.where((mark) => mark.shore).toList(growable: false);
    final svg = svgPictures;
    final ports = svg != null && theme == MapArtworkTheme.dusk
        ? _preparePortOverlay(
            geometry,
            selected.$1,
            selected.$2,
            svg,
            theme,
            previewCell,
            palette,
            hasMaterials: materials != null,
            buildClips: usePreparedFrame,
          )
        : null;
    final fill = materials?.meadow() ?? (Paint()..color = palette['meadow']!);
    final stroke = Paint()
      ..color = palette['bankLight']!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final extraUnderlayFill = duskSurface != null
        ? materials?.meadow(antiAlias: false)
        : null;
    final land = {for (final part in parts) part.$1: part.$1.land};
    return _ForestPaintFrame(
      selected.$1,
      selected.$2,
      fragments,
      parts,
      walls,
      marks,
      ports,
      fill,
      stroke,
      extraUnderlayFill,
      land,
      stopwatch?.elapsedMicroseconds ?? 0,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stopwatch = onPaintStats == null ? null : (Stopwatch()..start());
    Map<String, Object?> meshStats = const {};
    final side = camera.calibrationSide;
    final hasFragments = geometry.fragments.isNotEmpty;
    final drop = perspective
        ? side * camera.zoom / 7 * (theme == MapArtworkTheme.dusk ? .14 : .09)
        : 0.0;
    final frame = _preparedFrame ?? _prepareFrame();
    final visibleGroundPieces = frame.ground;
    final visibleBasicPieces = frame.basic;
    final visibleFragments = frame.fragments;
    final parts = frame.parts;
    final materials = theme == MapArtworkTheme.dusk
        ? svgPictures?.duskMaterials
        : null;
    if (materials != null && preparedShoreMesh != null) {
      preparedShoreMesh!.paint(
        canvas,
        diagnosticNow: diagnosticNow,
        onStats: stopwatch == null ? null : (stats) => meshStats = stats,
      );
    } else if (materials != null && duskSurface != null) {
      paintDuskShore(
        canvas,
        duskSurface!.shore,
        materials,
        camera,
        perspective: perspective,
        diagnosticNow: diagnosticNow,
        onStats: stopwatch == null ? null : (stats) => meshStats = stats,
      );
    } else if (perspective) {
      final wall = Paint()..color = palette['bankShade']!;
      final highlight = Paint()..color = palette['bankLight']!;
      final (walls, highlights) =
          frame.walls ?? _prepareWalls(visibleFragments, parts, drop);
      canvas.drawPath(walls, wall);
      canvas.drawPath(highlights, highlight);
    }

    final m = camera.matrix..scaleByDouble(1 / 128, 1 / 128, 1, 1);
    canvas.save();
    canvas.transform(m.storage);
    final fill = frame.fill;
    final stroke = frame.stroke;
    if (materials != null && preparedGround != null) {
      canvas.drawPath(preparedGround!.coverage, fill);
    } else if (hasFragments) {
      for (final fragment in visibleFragments) {
        pictures[fragment]!.draw(canvas, origin: fragment.origin);
      }
    } else {
      for (final (part, bounds, block) in parts) {
        canvas.save();
        if (bounds != null) canvas.clipRect(bounds, doAntiAlias: false);
        if (block != null) {
          pictures[block]!.draw(canvas);
        } else {
          canvas.drawPath(frame.land[part]!, fill);
          if (materials == null) canvas.drawPath(frame.land[part]!, stroke);
        }
        canvas.restore();
      }
    }
    if (materials != null && duskSurface != null) {
      canvas.drawPath(duskSurface!.extraLand, frame.extraUnderlayFill!);
      canvas.drawPath(duskSurface!.extraLand, fill);
    }
    String assetFor(String asset) =>
        materials == null ? theme.asset(asset) : theme.groundAsset(asset);
    final svg = svgPictures;
    if (svg != null) {
      final submitted = onDrawn == null ? null : <ForestDraw>[];
      var attempts = 0;
      var successes = 0;
      var visiblePieces = 0;
      var offscreenDrawn = 0;
      Map<Cell, List<Rect>>? portMasks;
      bool draw(
        String asset,
        Rect rect, {
        int turns = 0,
        double opacity = 1,
        Cell? owner,
      }) {
        if (stopwatch != null) attempts++;
        final mask = portMasks?[owner];
        if (mask != null) {
          canvas.save();
          final Path clip;
          if (usePreparedFrame) {
            clip = frame.ports!.clips[(owner!, rect)]!;
          } else {
            clip = Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(rect.inflate(8));
            for (final excluded in mask) {
              clip.addRect(excluded);
            }
          }
          canvas.clipPath(clip, doAntiAlias: false);
        }
        if (opacity < 1) {
          final paint = Paint();
          paint.color = paint.color.withValues(alpha: opacity);
          canvas.saveLayer(rect, paint);
        }
        final drawn = svg.draw(
          canvas,
          assetFor(asset),
          rect,
          quarterTurns: turns,
        );
        if (stopwatch != null && drawn) successes++;
        if (opacity < 1) canvas.restore();
        if (mask != null) canvas.restore();
        return drawn;
      }

      for (final piece in visibleBasicPieces) {
        if (stopwatch != null &&
            camera
                .clippedWorldPolygon(
                  Rect.fromLTWH(
                    piece.cell.column.toDouble(),
                    piece.cell.row.toDouble(),
                    1,
                    1,
                  ),
                )
                .isNotEmpty) {
          visiblePieces++;
        }
        final rect = Rect.fromLTWH(
          piece.cell.column * 128.0,
          piece.cell.row * 128.0,
          128,
          128,
        );
        if (piece.preview && basicPreviewDecoration != null) {
          final painter = basicPreviewDecoration!.createBoxPainter();
          painter.paint(
            canvas,
            rect.topLeft,
            ImageConfiguration(size: rect.size),
          );
          painter.dispose();
        }
        if (materials == null || piece.preview) {
          draw(
            'assets/artwork/milestones/sea/sand_base.svg',
            rect,
            opacity: WaterVisual.sandOpacity(piece.preview),
          );
        }
      }
      if (theme == MapArtworkTheme.dusk) {
        final overlay = frame.ports!;
        final fill = Paint()..isAntiAlias = false;
        for (final (rect, color) in overlay.joins) {
          canvas.drawRect(rect, fill..color = color);
        }
        if (overlay.masks.isNotEmpty) portMasks = overlay.masks;
      }

      for (final piece in visibleBasicPieces) {
        final rect = Rect.fromLTWH(
          piece.cell.column * 128.0,
          piece.cell.row * 128.0,
          128,
          128,
        );
        final drawn = draw(
          piece.road,
          rect,
          turns: piece.turns,
          opacity: WaterVisual.roadOpacity(piece.preview),
          owner: piece.cell,
        );
        if (drawn &&
            submitted != null &&
            camera
                .clippedWorldPolygon(
                  Rect.fromLTWH(
                    piece.cell.column.toDouble(),
                    piece.cell.row.toDouble(),
                    1,
                    1,
                  ),
                )
                .isNotEmpty) {
          submitted.add((
            cell: piece.cell,
            kind: 'road',
            asset: assetFor(piece.road),
            preview: piece.preview,
          ));
        }
      }
      for (final piece in visibleGroundPieces) {
        final artwork = geometry.catalog.artworks[piece.artworkId]!;
        final visible = stopwatch == null
            ? null
            : camera
                  .clippedWorldPolygon(
                    Rect.fromLTWH(
                      piece.cell.column.toDouble(),
                      piece.cell.row.toDouble(),
                      artwork.extent.toDouble(),
                      artwork.extent.toDouble(),
                    ),
                  )
                  .isNotEmpty;
        if (visible == true) visiblePieces++;
        final drawn = draw(
          artwork.ground,
          Rect.fromLTWH(
            piece.cell.column * 128.0,
            piece.cell.row * 128.0,
            artwork.extent * 128.0,
            artwork.extent * 128.0,
          ),
          turns: piece.turns,
          owner: piece.cell,
        );
        if (drawn && visible == false) offscreenDrawn++;
        if (drawn &&
            submitted != null &&
            camera
                .clippedWorldPolygon(
                  Rect.fromLTWH(
                    piece.cell.column.toDouble(),
                    piece.cell.row.toDouble(),
                    artwork.extent.toDouble(),
                    artwork.extent.toDouble(),
                  ),
                )
                .isNotEmpty) {
          final road =
              artwork.id.startsWith('straight_') ||
              artwork.id.startsWith('curve_') ||
              artwork.id.startsWith('tee_');
          submitted.add((
            cell: piece.cell,
            kind: road ? 'road' : 'station',
            asset: assetFor(artwork.ground),
            preview: road && piece.cell == previewCell,
          ));
        }
      }
      portMasks = null;
      for (final mark in frame.marks) {
        canvas.save();
        canvas.translate(mark.worldPin.dx, mark.worldPin.dy);
        canvas.rotate(mark.rotation * math.pi / 180);
        draw(
          mark.sprite.asset,
          Rect.fromLTWH(
            -mark.sprite.pin.dx * mark.scale,
            -mark.sprite.pin.dy * mark.scale,
            mark.sprite.size.width * mark.scale,
            mark.sprite.size.height * mark.scale,
          ),
        );
        canvas.restore();
      }
      final cinema = legacyCinemaGround;
      if (cinema != null) {
        final drawn = draw(
          cinema.asset,
          Rect.fromLTWH(
            cinema.cell.column * 128.0,
            cinema.cell.row * 128.0,
            cinema.extent * 128.0,
            cinema.extent * 128.0,
          ),
        );
        if (drawn &&
            submitted != null &&
            camera
                .clippedWorldPolygon(
                  Rect.fromLTWH(
                    cinema.cell.column.toDouble(),
                    cinema.cell.row.toDouble(),
                    cinema.extent.toDouble(),
                    cinema.extent.toDouble(),
                  ),
                )
                .isNotEmpty) {
          submitted.add((
            cell: cinema.cell,
            kind: 'station',
            asset: assetFor(cinema.asset),
            preview: false,
          ));
        }
      }
      if (stopwatch != null) {
        stopwatch.stop();
        final stats = <String, Object?>{
          if (diagnosticNow != null) 'draw_submit_us': diagnosticNow!(),
          'paint_us': stopwatch.elapsedMicroseconds,
          ...meshStats,
          'pieces_visited':
              visibleGroundPieces.length + visibleBasicPieces.length,
          'pieces_total': geometry.pieces.length + basicPieces.length,
          'pieces_visible': visiblePieces,
          'offscreen_drawn': offscreenDrawn,
          'pictures_attempted': attempts,
          'pictures_drawn': successes,
          'fragments_total': geometry.fragments.length,
          'fragments_visited': visibleFragments.length,
          'fragments_visible': visibleFragments.length,
          'shore_visited': frame.marks.length,
          'frame_preparation': usePreparedFrame ? 'before_paint' : 'paint',
          'frame_prepare_us': frame.prepareUs,
        };
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => onPaintStats!(stats),
        );
      }
      if (submitted != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => onDrawn!(submitted),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ForestPainter old) =>
      old.camera != camera ||
      old.geometry != geometry ||
      old.origin != origin ||
      old.projection != projection ||
      old.perspective != perspective ||
      old.svgPictures != svgPictures ||
      old.duskSurface != duskSurface ||
      old.preparedShoreMesh != preparedShoreMesh ||
      old.preparedGround != preparedGround ||
      old.preparedCoast != preparedCoast ||
      old.basicPieces != basicPieces ||
      old.basicPreviewDecoration != basicPreviewDecoration ||
      old.legacyCinemaGround != legacyCinemaGround ||
      old.theme != theme ||
      old.palette != palette ||
      old.usePreparedFrame != usePreparedFrame;
}
