import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../application/board_diagnostics.dart';
import '../application/world_preparation_coordinator.dart';
import '../domain/water_view_data.dart';
import 'board_frame.dart';
import 'board_metrics.dart';
import 'forest_catalog.dart';
import 'forest_geometry.dart';
import 'forest_picture_catalog.dart';
import 'forest_asset_manifest.dart';
import 'forest_world_preparer.dart';
import 'map_artwork_theme.dart';
import 'world_scene.dart';

const _assets = 'assets/artwork/milestones/sea';
const _photo = 'assets/artwork/milestones/rewards/rambo_panda_preview.webp';

/// The renderer supplies one immutable frame and its resource intent.
class ForestWorldRequest {
  const ForestWorldRequest({
    required this.frame,
    required this.theme,
    required this.requestedTheme,
    required this.scheduled,
    required this.cardAssets,
    required this.cameraRevision,
    this.diagnostics,
  });
  final BoardFrame frame;
  final MapArtworkTheme theme, requestedTheme;
  final bool scheduled;
  final Map<String, List<String>> cardAssets;
  final int cameraRevision;
  final BoardDiagnostics? diagnostics;
}

/// A read-only readiness decision for the renderer's current frame.
class ForestWorldPreparationView {
  const ForestWorldPreparationView({
    required this.catalog,
    required this.status,
    required this.loading,
    required this.assetsReady,
    required this.sceneReady,
    required this.usingPartial,
    required this.resourcesComplete,
    required this.scene,
    required this.initiallyVisible,
    required this.failedAsset,
  });
  final ForestCatalog? catalog;
  final WorldPreparationStatus status;
  final bool loading, assetsReady, sceneReady, usingPartial, resourcesComplete;
  final ForestPreparedScene? scene;
  final Set<Cell> initiallyVisible;
  final String? failedAsset;
  bool get hasError => status == WorldPreparationStatus.error;
}

class _Publication {
  const _Publication(
    this.state,
    this.catalog,
    this.theme,
    this.requested,
    this.scene, {
    this.partial = false,
  });
  final WaterState state;
  final ForestCatalog catalog;
  final MapArtworkTheme theme;
  final ForestPreparedScene requested, scene;
  final bool partial;
  bool matches(ForestWorldRequest input, ForestPreparedScene requestedScene) =>
      state.revision == input.frame.state.revision &&
      sameWorldInputs(state, input.frame.state) &&
      theme == input.theme &&
      ForestWorldPreparationSession._sameScene(requested, requestedScene);
}

enum _ExtraKind { svg, image, card }

typedef _ExtraKey = (_ExtraKind, String);

class _ExtraJob {
  const _ExtraJob(this.kind, this.asset, this.load);
  final _ExtraKind kind;
  final String asset;
  final Future<void> Function() load;
  _ExtraKey get key => (kind, asset);
}

class _LoadTicket {
  _LoadTicket(this.input, this.pictures, this.previousComplete);
  final ForestWorldRequest input;
  final ForestPictureCatalog pictures;
  final _Publication? previousComplete;
  // A bounded proof for this ticket's jobs, never a platform resource cache.
  final Set<_ExtraKey> completedExtras = {};
  ForestPreparedScene? scene;
}

class _Failure {
  const _Failure(this.input, this.scene, this.asset);
  final ForestWorldRequest input;
  final ForestPreparedScene? scene;
  final String? asset;

  bool matches(
    ForestWorldRequest requested,
    ForestPreparedScene requestedScene,
  ) =>
      input.theme == requested.theme &&
      input.requestedTheme == requested.requestedTheme &&
      sameWorldInputs(input.frame.state, requested.frame.state) &&
      ForestWorldPreparationSession._sameScene(scene, requestedScene);
}

/// Owns the scene request, ticket, resources and all asynchronous preparation.
/// Widget/platform resource work is injected; no widget tree is needed here.
class ForestWorldPreparationSession extends ChangeNotifier {
  ForestWorldPreparationSession(
    this.preparer, {
    required this.waitForFrame,
    required this.loadSvg,
    required this.loadImage,
    required this.loadCard,
    required this.loadPalette,
    required this.loadCatalog,
    required this.invalidateCatalog,
    this.preparedCatalog,
    this.onCatalogReady,
    this.onThemeReady,
    this.onThemeError,
  });
  final ForestWorldPreparer preparer;
  final Future<void> Function() waitForFrame;
  final Future<void> Function(String) loadSvg, loadImage, loadCard;
  final Future<Map<String, Color>?> Function(MapArtworkTheme) loadPalette;
  final Future<ForestCatalog> Function() loadCatalog;
  final VoidCallback invalidateCatalog;
  final ForestCatalog? Function()? preparedCatalog;
  final ValueChanged<ForestCatalog>? onCatalogReady;
  final void Function(MapArtworkTheme, Map<String, Color>?)? onThemeReady;
  final ValueChanged<String>? onThemeError;

  ForestWorldRequest? _input;
  ForestPictureCatalog? _pictures;
  ForestCatalog? _catalog;
  // This is the only public scene status; the preparer coordinator is private
  // ticket/deduplication machinery and never decides renderer readiness.
  WorldPreparationStatus _status = WorldPreparationStatus.shell;
  _LoadTicket? _load;
  Object? _themeTicket;
  int _themeGeneration = 0;
  int get themeGeneration => _themeGeneration;
  _Publication? _publication;
  _Failure? _failure;
  bool _disposed = false;
  Object? _sceneInput;
  ForestPreparedScene? _sceneValue;
  WorldScene? _worldSceneValue;

  ForestWorldPreparationView get view {
    final input = _input;
    final catalog = _catalog ?? preparedCatalog?.call();
    final scene = input == null || catalog == null ? null : _scene(catalog);
    final publication = _publication;
    final matches =
        input != null &&
        scene != null &&
        publication != null &&
        publication.matches(input, scene);
    final resourcesMatch =
        input != null &&
        scene != null &&
        publication != null &&
        publication.theme == input.theme &&
        _sameScene(publication.requested, scene);
    final partial = matches && publication.partial;
    return ForestWorldPreparationView(
      catalog: catalog,
      status: _status,
      loading: _load != null || _themeTicket != null,
      assetsReady: _publication != null,
      sceneReady:
          input != null &&
          (!input.scheduled || input.requestedTheme == input.theme && matches),
      usingPartial: partial,
      scene: partial ? publication.scene : scene,
      initiallyVisible: _worldSceneValue?.initialVisible ?? const {},
      resourcesComplete:
          input != null &&
          _status == WorldPreparationStatus.complete &&
          (input.scheduled ? matches : resourcesMatch) &&
          input.requestedTheme == input.theme,
      failedAsset: _failure?.asset,
    );
  }

  void replaceResources(ForestPictureCatalog pictures) {
    if (identical(_pictures, pictures)) return;
    cancel();
    _pictures = pictures;
    _publication = null;
    _sceneInput = null;
  }

  void cancel() {
    _load = null;
    _themeTicket = null;
    _themeGeneration++;
    _status = WorldPreparationStatus.shell;
    preparer.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    cancel();
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  ForestWorldPreparationView update(
    ForestWorldRequest input, {
    required bool needsCatalog,
  }) {
    final old = _input;
    _input = input;
    if (old != null &&
        (old.requestedTheme != input.requestedTheme ||
            old.frame.state.revision != input.frame.state.revision)) {
      _themeGeneration++;
      _themeTicket = null;
    }
    if (_load case final ticket?) {
      if (!_current(ticket) ||
          !sameWorldInputs(ticket.input.frame.state, input.frame.state) ||
          ticket.input.frame.state.revision != input.frame.state.revision) {
        _load = null;
        preparer.cancel();
      }
    }
    if (old != null &&
        (old.theme != input.theme || old.scheduled != input.scheduled)) {
      _sceneInput = null;
    }
    final catalog = _catalog ?? preparedCatalog?.call();
    if (needsCatalog && catalog != null) {
      final scene = _scene(catalog);
      if (input.scheduled &&
          _load != null &&
          _load!.scene != null &&
          !_sameScene(_load!.scene, scene)) {
        _load = null;
        preparer.cancel();
      }
      if (catalog.preparedScene == null && preparedCatalog?.call() != null ||
          _sameScene(catalog.preparedScene, scene)) {
        catalog.preparedScene = scene;
      }
      if (_status == WorldPreparationStatus.error &&
          !(_failure?.matches(input, scene) ?? false)) {
        _status = WorldPreparationStatus.shell;
        _failure = null;
      }
      final publication = _publication;
      if (input.scheduled &&
          _load == null &&
          _themeTicket == null &&
          _status == WorldPreparationStatus.complete &&
          input.requestedTheme == input.theme &&
          publication != null &&
          !publication.partial &&
          identical(publication.catalog, catalog) &&
          publication.theme == input.theme &&
          _sameScene(publication.requested, scene) &&
          !publication.matches(input, scene)) {
        // The world changed, but its complete resource intent did not. Rebind
        // readiness to this immutable revision; terrain still prepares from
        // the new frame before paint. Pending/error/theme transitions cannot
        // use this path and resource replacement clears the publication.
        _publication = _Publication(
          input.frame.state,
          catalog,
          input.theme,
          scene,
          scene,
        );
      }
      if (input.requestedTheme != input.theme && _themeTicket == null) {
        _status = WorldPreparationStatus.loading;
        final ticket = Object();
        _themeTicket = ticket;
        unawaited(_prepareTheme(ticket, catalog));
      }
      if (input.requestedTheme == input.theme &&
          _load == null &&
          _status != WorldPreparationStatus.error &&
          (!_sameScene(catalog.preparedScene, scene) ||
              _status != WorldPreparationStatus.complete ||
              (input.scheduled
                  ? !(_publication?.matches(input, scene) ?? false) ||
                        _publication!.partial
                  : _publication?.theme != input.theme ||
                        !_sameScene(_publication?.requested, scene)))) {
        _startLoad();
      }
    } else if (needsCatalog &&
        _load == null &&
        _status != WorldPreparationStatus.error) {
      _startLoad();
    }
    return view;
  }

  bool _current(_LoadTicket ticket) =>
      !_disposed &&
      identical(_load, ticket) &&
      identical(_pictures, ticket.pictures) &&
      _input?.scheduled == ticket.input.scheduled &&
      _input?.theme == ticket.input.theme &&
      _input?.requestedTheme == ticket.input.requestedTheme;

  void _startLoad() {
    final input = _input, pictures = _pictures;
    if (input == null || pictures == null) return;
    final publication = _publication;
    final previousComplete =
        input.scheduled &&
            _status == WorldPreparationStatus.complete &&
            _themeTicket == null &&
            input.requestedTheme == input.theme &&
            publication != null &&
            !publication.partial &&
            publication.theme == input.theme
        ? publication
        : null;
    final ticket = _LoadTicket(input, pictures, previousComplete);
    _load = ticket;
    _status = WorldPreparationStatus.loading;
    unawaited(_loadForest(ticket));
  }

  void retry() {
    cancel();
    invalidateCatalog();
    _failure = null;
    _startLoad();
    _changed();
  }

  bool _sceneVisible(Cell cell, int extent) {
    final visible = _input?.frame.visibleCells;
    if (visible == null) return true;
    for (var y = 0; y < extent; y++) {
      for (var x = 0; x < extent; x++) {
        if (visible.contains(Cell(cell.column + x, cell.row + y))) return true;
      }
    }
    return false;
  }

  bool geometryVisible(Cell cell, int extent) {
    final visible = _input?.frame.visibleCells;
    if (visible == null) return true;
    return visible.any(
      (v) =>
          v.column >= cell.column - 2 &&
          v.column < cell.column + extent + 2 &&
          v.row >= cell.row - 2 &&
          v.row < cell.row + extent + 2,
    );
  }

  ForestPreparedScene _scene(ForestCatalog catalog) {
    final trace = _input!.diagnostics;
    final operation = trace?.activeMeasurement;
    final started = operation == null ? null : trace!.now;
    final state = _input!.frame.state;
    final preview = _input!.frame.previewVariantId;
    final input = (
      state,
      catalog,
      preview,
      _input!.scheduled ? null : _input?.frame.camera,
      _input?.frame.selection,
      _input!.theme,
    );
    void report(bool hit) {
      if (started == null) return;
      trace!.event(
        'board',
        'scene_prepare',
        op: operation,
        data: {
          'duration_us': trace.now - started,
          'hit': hit,
          'worldRevision': state.revision,
          'cameraRevision': _input!.cameraRevision,
          'visibleCells': _input?.frame.visibleCells.length,
        },
      );
    }

    if (_sceneInput == input) {
      report(true);
      return _sceneValue!;
    }
    _sceneInput = input;
    if (_input!.scheduled) {
      _worldSceneValue = WorldScene(
        state: state,
        catalog: catalog,
        preview: preview,
        selection: _input?.frame.selection,
        selected: _input!.frame.selected,
        initiallyVisible: _input?.frame.visibleCells.toSet() ?? const {},
        cardAssets: {
          for (final station in state.stations.values)
            station.key: [...?_input!.cardAssets[station.key]],
        },
      );
      _sceneValue = _worldSceneValue!.resources;
    } else {
      _worldSceneValue = null;
      _sceneValue = _legacyScene(catalog);
    }
    report(false);
    return _sceneValue!;
  }

  static bool _sameScene(ForestPreparedScene? a, ForestPreparedScene b) =>
      identical(a, b) ||
      a != null &&
          setEquals(a.artworks, b.artworks) &&
          setEquals(a.geometry, b.geometry) &&
          setEquals(a.roads, b.roads) &&
          setEquals(a.cards, b.cards) &&
          setEquals(a.cinema, b.cinema);
  ForestPreparedScene _legacyScene(ForestCatalog catalog) {
    final input = _input!;
    final frame = input.frame;
    final state = frame.state;
    final preview = frame.previewVariantId;
    final pieces = <(Cell, int, String)>[
      if (state.extended)
        for (final tile in state.tiles)
          (Cell(tile.column, tile.row), 1, tile.variantId),
      for (final station in state.stations.values)
        (
          station.anchor,
          station.size,
          '${station.key}_${station.size}x${station.size}',
        ),
    ];
    final size = state.cinemaSize;
    return (
      artworks: {
        for (final (cell, extent, id) in pieces)
          if (_sceneVisible(cell, extent) && catalog.artworks.containsKey(id))
            id,
        if (state.extended &&
            preview != null &&
            frame.selection != null &&
            _sceneVisible(frame.selection!, 1) &&
            catalog.artworks.containsKey(preview))
          preview,
      },
      geometry: {
        for (final (cell, extent, id) in pieces)
          if ((input.theme == MapArtworkTheme.dusk ||
                  geometryVisible(cell, extent)) &&
              catalog.artworks.containsKey(id))
            id,
        if (state.extended &&
            preview != null &&
            catalog.artworks.containsKey(preview))
          preview,
      },
      roads: {
        if (!state.extended)
          for (final tile in state.tiles)
            if (_sceneVisible(Cell(tile.column, tile.row), 1))
              basicRoadAssets[tile.type]!,
        if (!state.extended &&
            preview != null &&
            frame.selection != null &&
            _sceneVisible(frame.selection!, 1))
          basicRoadAssets[frame.selected]!,
      },
      cards: {
        if (state.showStationCards)
          for (final station in state.stations.values)
            if (_sceneVisible(station.anchor, station.size))
              ...?input.cardAssets[station.key],
      },
      cinema: {
        if (state.cinema != null &&
            size <= 2 &&
            _sceneVisible(state.cinema!, size))
          for (final part in ['ground', 'screen', 'foreground'])
            '$_assets/garden_cinema_${size}x${size}_$part.svg',
      },
    );
  }

  Future<void> _prepareTheme(Object ticket, ForestCatalog catalog) async {
    await Future<void>.value();
    if (_disposed || !identical(ticket, _themeTicket)) return;
    final input = _input!;
    final theme = input.requestedTheme;
    final requestRevision = input.frame.state.revision;
    final pictures = _pictures;
    if (pictures == null) return;
    bool current() =>
        !_disposed &&
        identical(ticket, _themeTicket) &&
        requestRevision == _input?.frame.state.revision &&
        _input?.requestedTheme == theme &&
        identical(pictures, _pictures);
    try {
      final scene = _scene(catalog);
      final grounds = <String>{
        if (scene.roads.isNotEmpty) '$_assets/sand_base.svg',
        ...scene.roads,
        for (final id in scene.artworks) catalog.artworks[id]!.ground,
        for (final id in scene.artworks)
          for (final mark in catalog.artworks[id]!.shoreSlots)
            catalog.sprites[mark.sprite]!.asset,
        for (final asset in scene.cinema)
          if (asset.endsWith('_ground.svg')) asset,
      };
      final wanted = <String>{
        for (final asset in grounds) input.theme.groundAsset(asset),
        for (final asset in grounds) theme.groundAsset(asset),
      };
      final extras = forestAssetsFor(catalog, scene.artworks);
      final paletteFuture = loadPalette(theme);
      if (theme == MapArtworkTheme.dusk) {
        final state = input.frame.state;
        await preparer.prepareTemplates(
          catalog,
          {
            ...scene.geometry,
            if (state.extended)
              for (final tile in state.tiles)
                if (catalog.artworks.containsKey(tile.variantId))
                  tile.variantId,
            for (final station in state.stations.values)
              if (catalog.artworks.containsKey(
                '${station.key}_${station.size}x${station.size}',
              ))
                '${station.key}_${station.size}x${station.size}',
          },
          scheduled: input.scheduled,
          current: current,
        );
        if (!current()) return;
        await pictures.prepareDuskMaterials();
      }
      if (!current()) return;
      final jobs = <Future<void> Function()>[
        if (theme.waterAsset != null) () => loadSvg(theme.waterAsset!),
        for (final asset in extras.svg)
          if (!grounds.contains(asset)) () => loadSvg(theme.asset(asset)),
        for (final asset in scene.cinema)
          if (!asset.endsWith('_ground.svg')) () => loadSvg(theme.asset(asset)),
      ];
      final Set<String>? failed;
      final Map<String, Color>? palette;
      if (input.scheduled) {
        failed = await pictures.prepareAvailable(wanted, current: current);
        palette = await paletteFuture;
        if (!current()) return;
        await preparer.prepareExtras(jobs, scheduled: true, current: current);
      } else {
        final results = await Future.wait<Object?>([
          pictures.prepareAvailable(wanted, current: current),
          paletteFuture,
          for (final job in jobs) job(),
        ]);
        failed = results.first as Set<String>?;
        palette = results[1] as Map<String, Color>?;
      }
      if (!current()) return;
      if (failed == null) {
        _themeTicket = null;
        _changed();
        return;
      }
      if (failed.isNotEmpty) throw StateError(failed.first);
      _themeTicket = null;
      if (!_sameScene(scene, _scene(catalog))) {
        _changed();
        return;
      }
      onThemeReady?.call(theme, palette);
    } catch (error) {
      if (!current()) return;
      _themeTicket = null;
      onThemeError?.call(error.toString());
    }
  }

  void _fail(ForestPreparedScene? scene, [String? asset]) {
    _status = WorldPreparationStatus.error;
    _failure = _Failure(_input!, scene, asset);
    _load = null;
    _changed();
  }

  Future<void> _loadForest(_LoadTicket ticket) async {
    // Requests can originate in layout; publish only after it has finished.
    await Future<void>.value();
    if (!_current(ticket)) return;
    final input = ticket.input;
    final pictures = ticket.pictures;
    final theme = input.theme;
    final scheduled = input.scheduled;
    input.diagnostics?.openingStage('erőforrások betöltése');
    final requestTrace = input.diagnostics;
    final requestOp = requestTrace?.activeMeasurement;
    final requestCapture = requestTrace?.captureId;
    if (requestOp != null) {
      requestTrace!.event('assets', 'asset_request', op: requestOp);
    }
    ForestPreparedScene? requested;
    try {
      final catalog =
          _catalog ?? preparedCatalog?.call() ?? await loadCatalog();
      if (!_current(ticket)) return;
      if (requestOp != null) {
        requestTrace!.event(
          'assets',
          'catalog_ready',
          op: requestOp,
          captureToken: requestCapture,
        );
      }
      await waitForFrame();
      if (!_current(ticket)) return;
      ForestBlockCache.prepare(catalog);
      input.diagnostics?.openingStage('geometria kész');
      if (!identical(_catalog, catalog)) {
        _catalog = catalog;
        _changed();
      }
      // Theme resources use the same catalog generation; finish the theme
      // transition before starting a regular world request.
      if (_input!.requestedTheme != _input!.theme) {
        _load = null;
        _changed();
        return;
      }
      requested = _scene(catalog);
      ticket.scene = requested;
      final readyScene = requested;
      final requestState = _input!.frame.state;
      final requestRevision = requestState.revision;
      bool sceneCurrent() =>
          _current(ticket) &&
          sameWorldInputs(requestState, _input?.frame.state) &&
          requestRevision == _input?.frame.state.revision &&
          _sameScene(readyScene, _scene(catalog));
      final previousComplete = ticket.previousComplete;
      if (scheduled &&
          previousComplete != null &&
          identical(previousComplete.catalog, catalog)) {
        final wanted = {
          for (final job in [
            ..._extraJobs(catalog, readyScene, theme),
            ..._cardJobs(readyScene),
          ])
            job.key,
        };
        ticket.completedExtras.addAll([
          for (final job in [
            ..._extraJobs(catalog, previousComplete.requested, theme),
            ..._cardJobs(previousComplete.requested),
          ])
            if (wanted.contains(job.key)) job.key,
        ]);
      }
      final trace = _input!.diagnostics;
      final operation = trace?.activeMeasurement;
      final captureToken = trace?.captureId;
      final templateStart = operation == null ? null : trace!.now;
      if (operation != null) {
        trace!.event(
          'assets',
          'asset_request',
          op: operation,
          captureToken: captureToken,
        );
      }
      int? assetStart;
      final preparationsBefore = BoardMetrics.imagePreparations;
      // Prioritize an initial subset only on first entry. Replacing an already
      // published world must not remove/re-add its remote cells during an edit.
      final initialScene = _publication == null
          ? _worldSceneValue?.initialResources ?? readyScene
          : readyScene;
      final preparationKey = (
        this,
        requestRevision,
        requestState,
        theme,
        readyScene,
      );
      final prepared = await preparer.prepare(
        key: preparationKey,
        catalog: catalog,
        scene: readyScene,
        initialScene: initialScene,
        pictures: pictures,
        theme: theme,
        scheduled: scheduled,
        current: sceneCurrent,
        prepareInitialExtras: () => preparer.prepareExtras(
          [
            for (final job in _pendingExtras(
              ticket,
              _extraJobs(catalog, initialScene, theme),
            ))
              () => _prepareExtra(ticket, job, sceneCurrent),
          ],
          scheduled: true,
          current: sceneCurrent,
        ),
        onUsable: (initial) async {
          if (!sceneCurrent()) return;
          if (_publication != null) return;
          _publication = _Publication(
            requestState,
            catalog,
            theme,
            readyScene,
            initialScene,
            partial: !_sameScene(initialScene, readyScene),
          );
          _status = WorldPreparationStatus.usable;
          _changed();
          await waitForFrame();
        },
        onTemplatesReady: templateStart == null
            ? null
            : () {
                assetStart = trace!.now;
                trace.event(
                  'assets',
                  'templates_ready',
                  op: operation,
                  captureToken: captureToken,
                  data: {
                    'duration_us': trace.now - templateStart,
                    'worldRevision': requestRevision,
                  },
                );
              },
        onTimings: operation == null
            ? null
            : (timings) => trace!.event(
                'assets',
                'decode_timings',
                op: operation,
                captureToken: captureToken,
                data: {...timings, 'worldRevision': requestRevision},
              ),
      );
      if (!sceneCurrent()) return;
      if (prepared == null) {
        _fail(readyScene);
        return;
      }
      final failed = prepared.failed;
      if (failed.isNotEmpty) {
        preparer.fail(preparationKey, StateError(failed.first));
        if (scheduled) {
          _fail(readyScene, failed.first);
          return;
        }
      }
      if (operation != null && assetStart != null) {
        trace!.event(
          'assets',
          'ground_ready',
          op: operation,
          captureToken: captureToken,
          data: {
            'wait_us': trace.now - assetStart!,
            'hits': prepared.hits,
            'misses': prepared.assets.length - prepared.hits,
            'failed': failed.length,
            'worldRevision': requestRevision,
          },
        );
      }
      input.diagnostics?.openingStage(
        failed.isEmpty ? 'pályaképek készek' : 'pályakép hiányzik',
      );
      if (failed.isNotEmpty) _reportFailedAssets(catalog, failed);
      catalog.preparedScene = readyScene;
      _failure = failed.isEmpty
          ? null
          : _Failure(input, readyScene, failed.first);
      _status = failed.isEmpty
          ? WorldPreparationStatus.usable
          : WorldPreparationStatus.error;
      if (!scheduled) {
        _publication = _Publication(
          requestState,
          catalog,
          theme,
          readyScene,
          readyScene,
        );
      }
      _changed();
      if (preparedCatalog?.call() == null) {
        onCatalogReady?.call(catalog);
      }
      Future<void> extra(_ExtraJob job) async {
        try {
          if (scheduled) {
            await _prepareExtra(ticket, job, sceneCurrent);
          } else {
            await job.load();
          }
        } catch (_) {
          if (!sceneCurrent()) return;
          preparer.fail(preparationKey, StateError(job.asset));
          _status = WorldPreparationStatus.error;
          _failure ??= _Failure(input, readyScene, job.asset);
          _changed();
        }
      }

      List<Future<void> Function()> jobs(List<_ExtraJob> requested) => [
        for (final job
            in scheduled ? _pendingExtras(ticket, requested) : requested)
          () => extra(job),
      ];
      final extraJobs = jobs(_extraJobs(catalog, readyScene, theme));
      final cardJobs = jobs(_cardJobs(readyScene));
      if (!scheduled) extraJobs.addAll(cardJobs);
      await preparer.prepareExtras(
        extraJobs,
        scheduled: scheduled,
        current: sceneCurrent,
      );
      if (!sceneCurrent()) return;
      if (_status == WorldPreparationStatus.error && scheduled) {
        _load = null;
        _changed();
        return;
      }
      if (scheduled) {
        _publication = _Publication(
          requestState,
          catalog,
          theme,
          readyScene,
          readyScene,
        );
        _changed();
        await preparer.prepareExtras(
          cardJobs,
          scheduled: true,
          current: sceneCurrent,
        );
      }
      if (!sceneCurrent()) return;
      _load = null;
      if (_status == WorldPreparationStatus.error && scheduled) {
        _changed();
        return;
      }
      if (_status != WorldPreparationStatus.error) {
        preparer.complete(preparationKey);
        _status = WorldPreparationStatus.complete;
      }
      _changed();
      if (assetStart != null) {
        trace!.event(
          'assets',
          'ready',
          op: operation,
          captureToken: captureToken,
          data: {
            'duration_us': trace.now - assetStart!,
            'imagePreparations':
                BoardMetrics.imagePreparations - preparationsBefore,
            'artworks': readyScene.artworks.length,
            'cards': readyScene.cards.length,
            'cinema': readyScene.cinema.length,
          },
        );
      }
    } catch (error, stack) {
      if (!_current(ticket)) return;
      debugPrint('A pálya grafikájának betöltése sikertelen: $error\n$stack');
      input.diagnostics?.openingStage('asset_error', error: 'katalógus');
      _fail(requested);
    }
  }

  List<_ExtraJob> _pendingExtras(_LoadTicket ticket, List<_ExtraJob> jobs) {
    final seen = <_ExtraKey>{};
    return [
      for (final job in jobs)
        if (!ticket.completedExtras.contains(job.key) && seen.add(job.key)) job,
    ];
  }

  Future<void> _prepareExtra(
    _LoadTicket ticket,
    _ExtraJob job,
    bool Function() current,
  ) async {
    if (!current() || ticket.completedExtras.contains(job.key)) return;
    await job.load();
    if (current()) ticket.completedExtras.add(job.key);
  }

  List<_ExtraJob> _cardJobs(ForestPreparedScene scene) => [
    for (final asset in scene.cards)
      _ExtraJob(_ExtraKind.card, asset, () => loadCard(asset)),
  ];

  List<_ExtraJob> _extraJobs(
    ForestCatalog catalog,
    ForestPreparedScene scene,
    MapArtworkTheme theme,
  ) {
    final extras = forestAssetsFor(catalog, scene.artworks);
    final grounds = {
      for (final id in scene.artworks) catalog.artworks[id]!.ground,
    };
    return [
      for (final asset in extras.svg)
        if (!grounds.contains(asset))
          _ExtraJob(
            _ExtraKind.svg,
            theme.asset(asset),
            () => loadSvg(theme.asset(asset)),
          ),
      for (final asset in extras.images)
        _ExtraJob(_ExtraKind.image, asset, () => loadImage(asset)),
      for (final asset in scene.cinema)
        if (!asset.endsWith('_ground.svg'))
          _ExtraJob(
            _ExtraKind.svg,
            theme.asset(asset),
            () => loadSvg(theme.asset(asset)),
          ),
      if (scene.cinema.isNotEmpty)
        _ExtraJob(_ExtraKind.image, _photo, () => loadImage(_photo)),
    ];
  }

  void _reportFailedAssets(ForestCatalog catalog, Set<String> failed) {
    final input = _input!;
    final snapshot = input.frame;
    void report(Cell cell, String? asset) {
      if (asset != null && failed.contains(input.theme.groundAsset(asset))) {
        input.diagnostics?.assetFailed([
          cell.column,
          cell.row,
        ], input.theme.groundAsset(asset));
      }
    }

    for (final tile in snapshot.state.tiles) {
      report(
        Cell(tile.column, tile.row),
        snapshot.state.extended
            ? catalog.artworks[tile.variantId]?.ground
            : basicRoadAssets[tile.type],
      );
    }
    for (final station in snapshot.state.stations.values) {
      report(
        station.anchor,
        catalog
            .artworks['${station.key}_${station.size}x${station.size}']
            ?.ground,
      );
    }
    if (snapshot.selection case final selection?) {
      report(
        selection,
        snapshot.state.extended
            ? catalog.artworks[snapshot.previewVariantId]?.ground
            : basicRoadAssets[snapshot.selected],
      );
    }
  }
}
