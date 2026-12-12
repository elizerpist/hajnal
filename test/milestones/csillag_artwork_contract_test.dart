import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const indexPath =
      'docs/implementation/merfoldkovek/HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json';
  final index = _readJson(indexPath);

  for (final theme in ['forest', 'dusk']) {
    test('$theme catalog uses the exact indexed station geometry', () {
      final expected = index[theme] as Map<String, dynamic>;
      final raw = _readJson('assets/artwork/milestones/$theme/catalog.json');
      final sprites = raw['sprites'] as Map<String, dynamic>;
      final stations = (raw['stations'] as List).cast<Map<String, dynamic>>();
      final cards = raw['stationCards'] as Map<String, dynamic>;
      final catalog = ForestCatalog.fromJson(raw);
      for (final entry
          in (expected['sprites'] as Map<String, dynamic>).entries) {
        expect(sprites[entry.key], entry.value, reason: entry.key);
        expect(catalog.sprites, contains(entry.key));
      }
      for (final entry
          in (expected['stationCards'] as Map<String, dynamic>).entries) {
        expect(cards[entry.key], entry.value, reason: entry.key);
      }
      for (final station
          in (expected['stations'] as List).cast<Map<String, dynamic>>()) {
        final id = station['id'] as String;
        final matches = stations.where((entry) => entry['id'] == id);
        expect(matches, hasLength(1), reason: id);
        expect(matches.single, station, reason: id);
        final artwork = catalog.artworks[id]!;
        expect(artwork.extent, station['size']);
        expect(artwork.land, station['isolatedLand']);
        expect(artwork.ports, hasLength(4));
        expect(artwork.ports.map((p) => p.surface), everyElement('earth'));
      }
    });
  }

  test('dusk overlays map each indexed station to its exact viewBox', () {
    final stations = (index['dusk']['stations'] as List)
        .cast<Map<String, dynamic>>();
    final overlays =
        (_readJson(
                  'assets/artwork/milestones/dusk/materials/composition_map.json',
                )['overlays']
                as List)
            .cast<Map<String, dynamic>>();
    for (final indexed in (index['dusk']['compositionOverlays'] as List)) {
      final source = 'stations/${indexed['basename']}';
      final station = stations.singleWhere(
        (entry) => entry['ground'] == source,
      );
      final matches = overlays.where((entry) => entry['source'] == source);
      expect(matches, hasLength(1), reason: source);
      expect(
        matches.single['art'],
        (indexed['output'] as String).replaceFirst('.svg', '_detail_v4.svg'),
      );
      expect(matches.single['viewBox'], (station['viewBox'] as List).join(' '));
    }
  });

  test('both palette assets, previews and dusk compositions decode', () async {
    for (final theme in ['forest', 'dusk']) {
      final expected = index[theme] as Map<String, dynamic>;
      final root = 'assets/artwork/milestones/$theme/';
      final vectors = <String>{
        for (final sprite in (expected['sprites'] as Map).values)
          '$root${sprite['file']}',
        for (final station in expected['stations'] as List)
          '$root${station['ground']}',
        if (theme == 'dusk')
          for (final overlay in expected['compositionOverlays'] as List)
            '$root${overlay['output']}',
      };
      for (final path in vectors) {
        final picture = await vg.loadPicture(
          SvgStringLoader(await rootBundle.loadString(path)),
          null,
        );
        expect(picture.size.isEmpty, isFalse, reason: path);
        picture.picture.dispose();
      }
      for (final station in expected['stations'] as List) {
        final path = '$root${station['preview']}';
        final bytes = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0), reason: path);
        expect(frame.image.height, greaterThan(0), reason: path);
        frame.image.dispose();
        codec.dispose();
      }
    }
  });
}
