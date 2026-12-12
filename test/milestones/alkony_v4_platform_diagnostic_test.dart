import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  testWidgets(
    '2x2 train keeps pins and shows its platform in both themes and projections',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = await ForestCatalog.load();
        final geometry = ForestGeometry(catalog, const [
          ForestPiece(Cell(0, 0), 'csillagvonat_2x2'),
        ]);
        for (final projection in [
          BoardProjection.flat(),
          BoardProjection.perspective(),
        ]) {
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 512, 512),
            calibrationSide: 896,
            worldFocus: const Offset(1, 1),
            viewportFocus: const Offset(256, 256),
            projection: projection,
          );
          final props = forestProjectedProps(
            geometry,
            const Cell(0, 0),
            projection,
            896,
            camera: camera,
          );
          final hero = props.singleWhere(
            (p) => p.mark.sprite.asset.endsWith('/csillagvonat_hero.svg'),
          );
          final annex = props.singleWhere(
            (p) => p.mark.sprite.asset.endsWith('/csillagvonat_annex.svg'),
          );
          expect(hero.mark.worldPin, const Offset(137, 149));
          expect(annex.mark.worldPin, const Offset(196, 107));
          expect(annex.depth, lessThan(hero.depth));
          final groups = forestProjectedPropGroups(props);
          final group = groups.singleWhere(
            (group) => group.props.contains(hero),
          );
          expect(group.props, [hero, annex]);
          expect(group.depth, hero.depth);
          expect(group.sortPin, hero.mark.worldPin);
          for (final missing in [hero, annex]) {
            final visible = props.where((p) => p != missing).toList();
            final remaining = missing == hero ? annex : hero;
            final single = forestProjectedPropGroups(
              visible,
            ).singleWhere((group) => group.props.contains(remaining));
            expect(single.props, [remaining]);
            expect(
              single.depth,
              identical(remaining, annex) ? hero.depth : remaining.depth,
            );
          }
          for (final other in props.where((p) => p != hero && p != annex)) {
            final single = groups.singleWhere(
              (group) => group.props.contains(other),
            );
            expect(single.props, [other]);
            expect(single.depth, other.depth);
          }
          for (final theme in MapArtworkTheme.values) {
            final heroPicture = await vg.loadPicture(
              SvgStringLoader(
                await rootBundle.loadString(
                  theme.asset(hero.mark.sprite.asset),
                ),
              ),
              null,
            );
            final annexPicture = await vg.loadPicture(
              SvgStringLoader(
                await rootBundle.loadString(
                  theme.asset(annex.mark.sprite.asset),
                ),
              ),
              null,
            );
            Future<List<int>> render(List<ForestProjectedProp> order) async {
              final recorder = ui.PictureRecorder();
              final canvas = Canvas(recorder);
              for (final prop in order) {
                final picture = identical(prop, hero)
                    ? heroPicture
                    : annexPicture;
                canvas.save();
                canvas.translate(prop.bounds.left, prop.bounds.top);
                canvas.scale(
                  prop.bounds.width / picture.size.width,
                  prop.bounds.height / picture.size.height,
                );
                canvas.drawPicture(picture.picture);
                canvas.restore();
              }
              final picture = recorder.endRecording();
              final image = await picture.toImage(512, 512);
              final data = List<int>.of(
                (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!.buffer.asUint8List(),
              );
              image.dispose();
              picture.dispose();
              return data;
            }

            final actual = await render(group.props);
            final old = await render([annex, hero]);
            final reference = await render([hero, annex]);
            expect(actual, reference);
            expect(
              actual,
              isNot(old),
              reason: 'platform must not be hidden by the train',
            );
            heroPicture.picture.dispose();
            annexPicture.picture.dispose();
          }
        }
      });
    },
  );
  testWidgets('other station artwork retains independent depth-sorted props', (
    tester,
  ) async {
    final catalog = (await tester.runAsync(ForestCatalog.load))!;
    for (final id in ['lookout_2x2', 'csillagvonat_3x3']) {
      final geometry = ForestGeometry(catalog, [
        ForestPiece(const Cell(2, 2), id),
      ]);
      for (final projection in [
        BoardProjection.flat(),
        BoardProjection.perspective(),
      ]) {
        final props = forestProjectedProps(
          geometry,
          const Cell(0, 0),
          projection,
          896,
        );
        final groups = forestProjectedPropGroups(props);
        expect(groups.length, props.length, reason: id);
        for (var i = 0; i < props.length; i++) {
          expect(groups[i].props, [props[i]], reason: id);
          expect(groups[i].depth, props[i].depth, reason: id);
          expect(groups[i].sortPin, props[i].mark.worldPin, reason: id);
        }
      }
    }
  });
  testWidgets(
    'partially visible 2x2 platform keeps hero depth across viewport edge',
    (tester) async {
      final catalog = (await tester.runAsync(ForestCatalog.load))!;
      const root = StationFootprint(Cell(5, 7), 1, key: 'lookout');
      const train = StationFootprint(Cell(6, 6), 2, key: 'csillagvonat');
      expect(PathRules.geometryValid([], stations: [root, train]), isTrue);
      expect(
        PathRules.network([], stations: [root, train]).reachedStationKeys,
        containsAll(['lookout', 'csillagvonat']),
      );
      final geometry = ForestGeometry(catalog, const [
        ForestPiece(Cell(6, 6), 'csillagvonat_2x2'),
        ForestPiece(Cell(5, 7), 'lookout_1x1'),
      ]);
      for (final projection in [
        BoardProjection.flat(),
        BoardProjection.perspective(),
      ]) {
        BoardCamera camera(Rect viewport, {double pan = 0}) => BoardCamera(
          viewport: viewport,
          calibrationSide: 896,
          worldFocus: const Offset(7, 7),
          viewportFocus: Offset(256 + pan, 256),
          projection: projection,
        );
        final fullCamera = camera(const Rect.fromLTWH(0, 0, 1024, 512));
        final full = forestProjectedProps(
          geometry,
          const Cell(0, 0),
          projection,
          896,
          camera: fullCamera,
        );
        final hero = full.singleWhere(
          (p) => p.mark.sprite.asset.endsWith('/csillagvonat_hero.svg'),
        );
        final annex = full.singleWhere(
          (p) => p.mark.sprite.asset.endsWith('/csillagvonat_annex.svg'),
        );
        // A legal connected neighbour does not overlap this cropped strip;
        // this verifies the sort key, not a visible occlusion against it.
        final fullGroups = forestProjectedPropGroups(full);
        final fullTrain = fullGroups.singleWhere(
          (g) => g.props.contains(annex),
        );
        expect(fullTrain.depth, greaterThan(annex.depth));
        final partialCamera = camera(
          const Rect.fromLTWH(0, 0, 512, 512),
          pan: -hero.bounds.right - .5,
        );
        final partial = forestProjectedProps(
          geometry,
          const Cell(0, 0),
          projection,
          896,
          camera: partialCamera,
        );
        expect(
          partial.where(
            (p) => p.mark.sprite.asset.endsWith('/csillagvonat_hero.svg'),
          ),
          isEmpty,
        );
        final visibleAnnex = partial.singleWhere(
          (p) => p.mark.sprite.asset.endsWith('/csillagvonat_annex.svg'),
        );
        final partialGroups = forestProjectedPropGroups(partial);
        final partialTrain = partialGroups.singleWhere(
          (g) => g.props.contains(visibleAnnex),
        );
        expect(partialTrain.depth, closeTo(fullTrain.depth, 0.0001));
        expect(partialTrain.sortPin, fullTrain.sortPin);
        expect(
          partialTrain.depth,
          greaterThan(visibleAnnex.depth),
          reason:
              'viewport cropping must retain the hero depth, not the annex depth',
        );
      }
    },
  );
}
