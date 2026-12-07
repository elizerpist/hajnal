import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/core/forest_template_archive.dart';

void main() {
  test('generate packaged forest cell templates', () async {
    final fingerprint = Platform.environment['HAJNAL_FOREST_FINGERPRINT'];
    if (fingerprint == null) {
      throw StateError('Use scripts/generate_forest_templates.sh');
    }
    final catalog = ForestCatalog.fromJson(
      jsonDecode(await File(forestCatalogAsset).readAsString())
          as Map<String, dynamic>,
    );
    final builders = <String, ForestTemplateArchiveBuilder>{};
    ForestBlockCache.generateTemplates(catalog, (artwork, key, value) {
      (builders[artwork] ??= ForestTemplateArchiveBuilder()).add(key, value);
    });
    final directory = Directory(forestTemplateRoot);
    await directory.create(recursive: true);
    for (final entry in builders.entries) {
      await File(
        '${directory.path}/${entry.key}.r04',
      ).writeAsBytes(entry.value.finish(fingerprint));
    }
  });
}
