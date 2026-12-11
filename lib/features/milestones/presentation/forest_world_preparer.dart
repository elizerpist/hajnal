import 'package:flutter/foundation.dart';
import '../application/water_controller.dart';
import 'board_frame.dart';
import 'world_scene.dart';
import '../application/world_preparation_coordinator.dart';
import '../application/serial_preparation.dart';
import 'forest_catalog.dart';
import 'forest_picture_catalog.dart';
import 'map_artwork_theme.dart';

const _assets = 'assets/artwork/milestones/sea';

class ForestWorldPreparation {
  const ForestWorldPreparation(this.failed, this.assets, this.hits);
  final Set<String> failed, assets;
  final int hits;
}

/// Owns the deduplicated template and ground-resource preparation for a scene.
class ForestWorldPreparer extends ChangeNotifier {
  Object? _viewOwner;
  void claimView(Object owner) => _viewOwner = owner;
  void releaseView(Object owner) {
    if (identical(_viewOwner, owner)) {
      _viewOwner = null;
      cancel();
    }
  }

  BoardFrame? _publishedFrame;
  MapArtworkTheme? _publishedTheme;
  int? _publishedCameraRevision;
  int? _publishedEditRevision;

  bool matches(WaterController controller, MapArtworkTheme theme) {
    final frame = _publishedFrame;
    return frame != null &&
        _publishedTheme == theme &&
        _publishedCameraRevision == controller.cameraChanges.value &&
        _publishedEditRevision ==
            controller.diagnosticState()['editRevision'] &&
        sameWorldInputs(frame.state, controller.state) &&
        frame.selection == controller.target &&
        frame.selected == controller.selected &&
        frame.turns == controller.turns &&
        frame.previewVariantId == controller.previewChoice?.variantId;
  }

  void publish(
    BoardFrame frame,
    MapArtworkTheme theme,
    int cameraRevision,
    int editRevision, {
    required bool usable,
  }) {
    final old = _publishedFrame;
    if (!usable) {
      if (old == null) return;
      _publishedFrame = null;
    } else {
      if (old != null &&
          sameWorldInputs(old.state, frame.state) &&
          old.selection == frame.selection &&
          old.selected == frame.selected &&
          old.turns == frame.turns &&
          old.previewVariantId == frame.previewVariantId &&
          _publishedTheme == theme &&
          _publishedCameraRevision == cameraRevision &&
          old.camera == frame.camera &&
          _publishedEditRevision == editRevision) {
        return;
      }
      _publishedFrame = frame;
      _publishedTheme = theme;
      _publishedCameraRevision = cameraRevision;
      _publishedEditRevision = editRevision;
    }
    notifyListeners();
  }

  final _owner = WorldPreparationCoordinator<Object, ForestWorldPreparation>();
  void cancel() => _owner.cancel();
  void complete(Object key) => _owner.complete(key);
  void fail(Object key, Object error) => _owner.fail(key, error);

  Future<void> prepareTemplates(
    ForestCatalog catalog,
    Set<String> ids, {
    required bool scheduled,
    required bool Function() current,
  }) async {
    if (scheduled) {
      final archives = catalog.templateArchives;
      await prepareSerially(
        ids.where((id) => archives != null && !archives.containsKey(id)),
        (id) => catalog.prepareTemplates({id}),
        current,
      );
    } else {
      await catalog.prepareTemplates(ids);
    }
  }

  Future<void> prepareExtras(
    List<Future<void> Function()> jobs, {
    required bool scheduled,
    required bool Function() current,
  }) async {
    if (scheduled) {
      // Cached SVG/prop adapters can finish in microseconds. Keep a bounded
      // batch instead of spending a separate event turn for every cache hit.
      await prepareSerially(jobs, (job) => job(), current, maxTasksPerTurn: 4);
    } else {
      await Future.wait(jobs.map((job) => job()));
    }
  }

  Future<ForestWorldPreparation?> prepare({
    required Object key,
    required ForestCatalog catalog,
    required ForestPreparedScene scene,
    required ForestPreparedScene initialScene,
    required ForestPictureCatalog pictures,
    required MapArtworkTheme theme,
    required bool scheduled,
    required bool Function() current,
    Future<void> Function()? prepareInitialExtras,
    void Function()? onTemplatesReady,
    Future<void> Function(ForestWorldPreparation)? onUsable,
    void Function(Map<String, int>)? onTimings,
  }) => _owner.request(key, (usable) async {
    Future<ForestWorldPreparation> stage(
      ForestPreparedScene target, {
      required bool report,
    }) async {
      await prepareTemplates(
        catalog,
        target.geometry,
        scheduled: scheduled,
        current: current,
      );
      if (!current()) throw StateError('superseded');
      if (report) onTemplatesReady?.call();
      final assets = <String>{
        if (target.roads.isNotEmpty) '$_assets/sand_base.svg',
        ...target.roads,
        for (final id in target.artworks) catalog.artworks[id]!.ground,
        for (final id in target.artworks)
          for (final mark in catalog.artworks[id]!.shoreSlots)
            catalog.sprites[mark.sprite]!.asset,
        for (final asset in target.cinema)
          if (asset.endsWith('_ground.svg')) asset,
      }.map(theme.groundAsset).toSet();
      final hits = assets.where(pictures.contains).length;
      if (theme == MapArtworkTheme.dusk) await pictures.prepareDuskMaterials();
      if (!current()) throw StateError('superseded');
      final failed = await pictures.prepareAvailable(
        assets,
        onTimings: report ? onTimings : null,
        current: current,
      );
      if (failed == null || !current()) throw StateError('superseded');
      return ForestWorldPreparation(failed, assets, hits);
    }

    if (scheduled) {
      final initial = await stage(initialScene, report: true);
      if (!current()) throw StateError('superseded');
      if (initial.failed.isEmpty) {
        await prepareInitialExtras?.call();
        if (!current()) throw StateError('superseded');
        usable(initial);
        await onUsable?.call(initial);
      }
      if (!current()) throw StateError('superseded');
      return stage(scene, report: false);
    }
    return stage(scene, report: true);
  }, completeOnReturn: !scheduled);
}
