import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/water_visual.dart';

const forestCatalogAsset = 'assets/artwork/milestones/forest/catalog.json';
const forestTemplateRoot = 'assets/artwork/milestones/forest/templates';

typedef ForestPreparedScene = ({
  Set<String> artworks,
  Set<String> geometry,
  Set<String> roads,
  Set<String> cards,
  Set<String> cinema,
});

ImageProvider<Object> forestScreenImage(String asset) =>
    ResizeImage(AssetImage(asset), width: 528, height: 230);

class ForestSprite {
  const ForestSprite(this.asset, this.size, this.pin);
  final String asset;
  final Size size;
  final Offset pin;
}

class ForestDecoration {
  const ForestDecoration(
    this.sprite,
    this.point,
    this.scale,
    this.rotation,
    this.requiresOpen,
  );
  final String sprite;
  final Offset point;
  final double scale, rotation;
  final List<String> requiresOpen;
}

class ForestActor {
  const ForestActor(this.sprite, this.worldPin, this.scale);
  final ForestSprite sprite;
  final Offset worldPin;
  final double scale;
}

class ForestScreenSurface {
  const ForestScreenSurface(
    this.sprite,
    this.worldPin,
    this.scale,
    this.quadLocal,
    this.contentAsset,
  );
  final String sprite, contentAsset;
  final Offset worldPin;
  final double scale;
  final List<Offset> quadLocal;
}

class ForestArtwork {
  const ForestArtwork({
    required this.id,
    required this.ground,
    required this.preview,
    required this.extent,
    required this.land,
    required this.waterCuts,
    required this.openWaterCuts,
    required this.props,
    required this.shoreSlots,
    required this.ports,
    this.cardPin,
    this.actor,
    this.screenSurface,
  });
  final String id, ground, preview, land;
  final int extent;
  final Offset? cardPin;
  final ForestActor? actor;
  final ForestScreenSurface? screenSurface;
  final List<String> waterCuts;
  final Map<String, String> openWaterCuts;
  final List<ForestDecoration> props, shoreSlots;
  final List<({Offset point, int side, String surface})> ports;
}

/// The supplied catalog is the only runtime source of forest paths and assets.
class ForestCatalog {
  ForestCatalog._(
    this.root,
    this.artworks,
    this.sprites,
    this.palette,
    this.stationCards,
  );
  final String root;
  final Map<String, ForestArtwork> artworks;
  final Map<String, ForestSprite> sprites;
  final Map<String, Color> palette;
  final Map<String, dynamic> stationCards;
  ForestPreparedScene? preparedScene;
  Map<String, Uint8List>? templateArchives;
  static final Map<String, Uint8List> _templates = {};
  final Map<String, Future<Uint8List>> _loadingTemplates = {};

  static Future<ForestCatalog> load() async {
    final catalog = ForestCatalog.fromJson(
      jsonDecode(await rootBundle.loadString(forestCatalogAsset, cache: false))
          as Map<String, dynamic>,
    );
    catalog.templateArchives = _templates;
    return catalog;
  }

  Future<void> prepareTemplates(Set<String> ids) async {
    if (templateArchives == null) return;
    await Future.wait(
      ids.map((id) async {
        if (_templates.containsKey(id)) return;
        final future = _loadingTemplates.putIfAbsent(id, () async {
          final value = await rootBundle.load('$forestTemplateRoot/$id.r04');
          return value.buffer.asUint8List(
            value.offsetInBytes,
            value.lengthInBytes,
          );
        });
        try {
          _templates[id] = await future;
        } finally {
          if (identical(_loadingTemplates[id], future)) {
            _loadingTemplates.remove(id);
          }
        }
      }),
    );
  }

  static void invalidate() => rootBundle.evict(forestCatalogAsset);

  factory ForestCatalog.fromJson(Map<String, dynamic> json) {
    final root = json['assetsRoot'] as String;
    ForestDecoration decoration(dynamic value) {
      final x = value as Map<String, dynamic>;
      return ForestDecoration(
        x['sprite'] as String,
        Offset((x['x'] as num).toDouble(), (x['y'] as num).toDouble()),
        (x['scale'] as num).toDouble(),
        (x['rotation'] as num?)?.toDouble() ?? 0,
        ((x['requiresOpen'] as List?) ?? const []).cast<String>(),
      );
    }

    ForestArtwork artwork(dynamic value) {
      final x = value as Map<String, dynamic>;
      return ForestArtwork(
        id: x['id'] as String,
        ports: List.unmodifiable([
          if (x['zeroMask'] != null)
            for (var side = 0; side < 4; side++)
              if (((x['zeroMask'] as int) & (1 << side)) != 0)
                (
                  point: const [
                    Offset(64, 0),
                    Offset(128, 64),
                    Offset(64, 128),
                    Offset(0, 64),
                  ][side],
                  side: side,
                  surface: 'earth',
                ),
          if (x['zeroMask'] == null)
            for (final gate in (x['gates'] as List? ?? const []))
              (
                point: Offset(
                  (gate['point'][0] as num).toDouble(),
                  (gate['point'][1] as num).toDouble(),
                ),
                side: const [
                  'N',
                  'E',
                  'S',
                  'W',
                ].indexOf(gate['side'] as String),
                surface: (gate['surface'] as String?) ?? 'earth',
              ),
        ]),
        ground: '$root${x['ground']}',
        preview: '$root${x['preview']}',
        extent: x['size'] as int? ?? 1,
        cardPin: x['cardPin'] == null
            ? null
            : Offset(
                (x['cardPin'][0] as num).toDouble(),
                (x['cardPin'][1] as num).toDouble(),
              ),
        actor: x['actor'] == null
            ? null
            : ForestActor(
                ForestSprite(
                  x['actor']['asset'] as String,
                  const Size(128, 128),
                  Offset(
                    (x['actor']['pin'][0] as num).toDouble(),
                    (x['actor']['pin'][1] as num).toDouble(),
                  ),
                ),
                Offset(
                  (x['actor']['worldPin'][0] as num).toDouble(),
                  (x['actor']['worldPin'][1] as num).toDouble(),
                ),
                (x['actor']['scale'] as num).toDouble(),
              ),
        screenSurface: x['screenSurface'] == null
            ? null
            : ForestScreenSurface(
                x['screenSurface']['sprite'] as String,
                Offset(
                  (x['screenSurface']['worldPin'][0] as num).toDouble(),
                  (x['screenSurface']['worldPin'][1] as num).toDouble(),
                ),
                (x['screenSurface']['scale'] as num).toDouble(),
                List.unmodifiable(
                  (x['screenSurface']['quadLocal'] as List).map(
                    (p) => Offset(
                      (p[0] as num).toDouble(),
                      (p[1] as num).toDouble(),
                    ),
                  ),
                ),
                x['screenSurface']['contentAsset'] as String,
              ),
        land: x['isolatedLand'] as String,
        waterCuts: (x['waterCuts'] as List).cast<String>(),
        openWaterCuts: {
          for (final entry in (x['openWaterCuts'] as List? ?? const []))
            (entry as Map<String, dynamic>)['side'] as String:
                entry['path'] as String,
        },
        props: (x['props'] as List).map(decoration).toList(),
        shoreSlots: (x['shoreSlots'] as List).map(decoration).toList(),
      );
    }

    final artworks = <String, ForestArtwork>{};
    for (final item in [
      ...json['tiles'] as List,
      ...json['stations'] as List,
    ]) {
      final value = artwork(item);
      artworks[value.id] = value;
    }
    final sprites = <String, ForestSprite>{};
    (json['sprites'] as Map<String, dynamic>).forEach((key, raw) {
      final item = raw as Map<String, dynamic>;
      final box = item['viewBox'] as List;
      final pin = item['pin'] as List;
      sprites[key] = ForestSprite(
        '$root${item['file']}',
        Size((box[2] as num).toDouble(), (box[3] as num).toDouble()),
        Offset((pin[0] as num).toDouble(), (pin[1] as num).toDouble()),
      );
    });
    return ForestCatalog._(
      root,
      Map.unmodifiable(artworks),
      Map.unmodifiable(sprites),
      Map.unmodifiable(
        (json['palette'] as Map<String, dynamic>).map(
          (key, value) =>
              MapEntry(key, WaterVisual.forestPaletteColor(value as String)),
        ),
      ),
      Map.unmodifiable(json['stationCards'] as Map<String, dynamic>),
    );
  }
}
