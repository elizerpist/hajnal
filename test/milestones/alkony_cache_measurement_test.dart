import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

void main() {
  testWidgets(
    'classic mounted artwork has separately measured cold and warm cache paths',
    (tester) async {
      await tester.runAsync(() async {
        for (final asset in [
          'assets/artwork/milestones/forest/tiles/straight_meadow.svg',
          'assets/artwork/milestones/forest/stations/lookout_1x1_ground.svg',
        ]) {
          final cold = <Map<String, int>>[];
          final warm = <Map<String, int>>[];
          for (var i = 0; i < 5; i++) {
            final catalog = ForestPictureCatalog();
            expect(
              await catalog.prepareAvailable([asset], onTimings: cold.add),
              isEmpty,
            );
            expect(
              await catalog.prepareAvailable([asset], onTimings: warm.add),
              isEmpty,
            );
            catalog.dispose();
          }
          expect(cold.every((sample) => sample['misses'] == 1), isTrue);
          expect(warm.every((sample) => sample['hits'] == 1), isTrue);
          stdout.writeln(
            'ALKONY_CACHE ${jsonEncode({'asset': asset, 'cold': cold, 'warm': warm})}',
          );
        }
      });
    },
  );
}
