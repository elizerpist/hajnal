import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';

Map<String, dynamic> read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  test(
    'Kockavölgy catalog, sprite pins and all three rewards use committed source values',
    () {
      final runtime = read('assets/artwork/milestones/forest/catalog.json');
      final design = read(
        'docs/implementation/merfoldkovek/erdo-v8/allomasok.json',
      );
      final rewards = read(
        'docs/implementation/merfoldkovek/erdo-v8/jutalmak.json',
      );
      final sprites = runtime['sprites'] as Map<String, dynamic>;
      for (final entry in (design['sprites'] as Map<String, dynamic>).entries) {
        expect(sprites[entry.key], entry.value, reason: entry.key);
      }
      final stations = runtime['stations'] as List;
      for (final item in design['stations'] as List) {
        expect(stations.singleWhere((s) => s['id'] == item['id']), item);
      }
      final media = stationDefinitions['kockavolgy']!.media;
      final items = rewards['rewards'] as List;
      expect(media.length, 3);
      for (var i = 0; i < media.length; i++) {
        expect(media[i].key, items[i]['key']);
        expect(media[i].label, items[i]['label']);
        expect(media[i].asset, items[i]['fullArt']);
        expect(media[i].cardAsset, items[i]['card']);
      }
      expect(
        runtime['stationCards']['kockavolgy']['rewardKey'],
        'kocka_zaroko',
      );
    },
  );
}
