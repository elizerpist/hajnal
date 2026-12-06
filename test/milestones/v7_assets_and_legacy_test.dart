import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('production catalog and media retain the supplied design data', () {
    final artwork = _json('assets/artwork/milestones/forest/catalog.json');
    final design = _json(
      'docs/implementation/merfoldkovek/erdo-v7/allomasok.json',
    );
    final rewards =
        _json(
              'docs/implementation/merfoldkovek/erdo-v7/jutalmak.json',
            )['rewards']
            as List;
    final sprites = artwork['sprites'] as Map<String, dynamic>;
    for (final entry in (design['sprites'] as Map<String, dynamic>).entries) {
      expect(sprites[entry.key], entry.value, reason: entry.key);
    }
    final stations = artwork['stations'] as List;
    for (final item in design['stations'] as List) {
      expect(stations.singleWhere((value) => value['id'] == item['id']), item);
    }
    for (final key in ['leghajokikoto', 'viharkertesz']) {
      final supplied = rewards
          .where((item) => item['stationKey'] == key)
          .toList();
      final media = stationDefinitions[key]!.media;
      expect(media.length, 3);
      for (var index = 0; index < media.length; index++) {
        expect(media[index].key, supplied[index]['key']);
        expect(media[index].label, supplied[index]['label']);
        expect(media[index].asset, supplied[index]['fullArt']);
        expect(media[index].cardAsset, supplied[index]['card']);
      }
    }
  });

  test(
    'previous v18 board retains geometry, variants, stock and partial castle history',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-v7-old-v18-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/old.db';
      final old = sqlite.sqlite3.open(path);
      final schema = _json('drift_schemas/drift_schema_v18.json');
      for (final entity in schema['fixed_sql'] as List) {
        for (final statement in entity['sql'] as List) {
          if (statement['dialect'] == 'sqlite') {
            old.execute(statement['sql'] as String);
          }
        }
      }
      old.execute('''INSERT INTO water_game
      (id, revision, perspective, board_seed, placement_serial, tile_engine,
       show_station_cards, legacy_recovery_required)
      VALUES (1, 21, 1, 123, 7, 'extended', 0, 0)''');
      old.execute(
        "INSERT INTO water_inventory(type,count) VALUES ('straight',8),('curve',4)",
      );
      old.execute('''INSERT INTO water_tiles
      ("column","row",type,turns,variant_id,visual_seed,art_version)
      VALUES(5,6,'straight',0,'straight_gorge',987,1)''');
      old.execute(
        '''INSERT INTO water_milestones(key,"column","row",size,reached)
      VALUES ('lookout',4,6,1,1),('vampirkastely',8,5,2,1)''',
      );
      old.execute(
        '''INSERT INTO water_rewards(key,shown) VALUES
      ('rambo_panda',1),('vampir_tukor',0),('vampir_hajnal',1),('vampir_bastya',0)''',
      );
      old.execute('PRAGMA user_version=18');
      old.dispose();
      final db = HajnalDatabase(NativeDatabase(File(path)));
      addTearDown(db.close);
      final state = await WaterBoardRepository(db).load();
      expect(state.revision, 21);
      expect(state.boardSeed, 123);
      expect(state.placementSerial, 7);
      expect(state.extended, isTrue);
      expect(state.perspective, isTrue);
      expect(state.showStationCards, isFalse);
      expect(state.counts.values.reduce((a, b) => a + b), 12);
      expect(state.tiles.single.variantId, 'straight_gorge');
      expect(state.tiles.single.visualSeed, 987);
      expect(state.stations['lookout']!.anchor.column, 4);
      expect(state.stations['vampirkastely']!.size, 2);
      expect(state.stations['vampirkastely']!.reached, isTrue);
      expect(state.earnedRewards, {
        'rambo_panda',
        'vampir_tukor',
        'vampir_hajnal',
        'vampir_bastya',
      });
      expect(state.shownRewards, {'rambo_panda', 'vampir_hajnal'});
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        18,
      );
    },
  );
}
