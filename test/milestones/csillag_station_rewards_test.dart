import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/reward_image_sizes.dart';

const _legacy = {
  'garden_cinema': 'rambo_panda',
  'holdsteg': 'holdsteg_nagy_fogas',
  'fenyszovo': 'fenyszovo_aurora',
};
const _newStations = ['forditott_obszervatorium', 'csillagvonat'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all supplied reward PNGs fully decode one at a time', () async {
    final index =
        jsonDecode(
              File(
                'docs/implementation/merfoldkovek/HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    for (final item
        in (index['newRewards'] as List).cast<Map<String, dynamic>>()) {
      for (final field in ['asset', 'cardAsset']) {
        final path = item[field] as String;
        final codec = await ui.instantiateImageCodec(
          await File(path).readAsBytes(),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final expected = rewardImageSizes[path]!;
            expect(frame.image.width, expected.width.toInt(), reason: path);
            expect(frame.image.height, expected.height.toInt(), reason: path);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    }
  });

  test('five galleries match the supplied unique reward images and IHDR', () {
    final index =
        jsonDecode(
              File(
                'docs/implementation/merfoldkovek/HAJNAL_CSILLAG_ALLOMAS_ASSET_INDEX.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final supplied = (index['newRewards'] as List).cast<Map<String, dynamic>>();
    final allKeys = <String>{};
    for (final station in [..._newStations, ..._legacy.keys]) {
      final media = stationDefinitions[station]!.media;
      expect(media, hasLength(3), reason: station);
      if (_legacy.containsKey(station)) {
        expect(media.first.key, _legacy[station]);
      }
      final additions = supplied
          .where((item) => item['station'] == station)
          .toList();
      final actual = _legacy.containsKey(station)
          ? media.skip(1).toList()
          : media;
      expect(actual.length, additions.length);
      for (var i = 0; i < additions.length; i++) {
        final item = additions[i];
        final reward = actual[i];
        expect(reward.key, item['key']);
        expect(reward.label, item['label']);
        expect(reward.asset, item['asset']);
        expect(reward.cardAsset, item['cardAsset']);
        expect(reward.asset, isNot(reward.cardAsset));
        expect(allKeys.add(reward.key!), isTrue);
        for (final path in [reward.asset, reward.cardAsset]) {
          final data = File(path).readAsBytesSync();
          expect(data.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
          final bytes = ByteData.sublistView(data);
          expect(
            rewardImageSizes[path],
            Size(
              bytes.getUint32(16).toDouble(),
              bytes.getUint32(20).toDouble(),
            ),
            reason: path,
          );
        }
      }
    }
    expect(allKeys, hasLength(12));
  });

  for (final key in _newStations) {
    for (final size in [1, 2, 3]) {
      test('$key is selectable and deployable at size $size', () async {
        final definition = stationDefinitions[key]!;
        expect(definition.allowedSizes, [1, 2, 3]);
        expect(definition.entrances, 15);
        expect(
          StationFootprint(const Cell(2, 9), size, key: key).gates,
          hasLength(4),
        );
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(db, choose: (_) => 0);
        expect(await repo.deployStation('lookout', null), isNotNull);
        expect(await repo.deployStation(key, null, size: size), isNotNull);
        final state = await repo.load();
        expect(state.stations[key]!.size, size);
        expect(state.earnedRewards, isEmpty);
      });
    }
  }

  for (final entry in _legacy.entries) {
    for (final alreadyConnected in [false, true]) {
      test(
        '${entry.key} legacy ${alreadyConnected ? 'connected' : 'unconnected'} state retains original history and grants once',
        () async {
          final db = HajnalDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final repo = WaterBoardRepository(db, choose: (_) => 0);
          await repo.load();
          await db.customStatement(
            'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
            ['lookout', 2, 7, 1, 1],
          );
          await db.customStatement(
            'INSERT INTO water_milestones (key, "column", "row", size, reached) VALUES (?, ?, ?, ?, ?)',
            [entry.key, 6, 7, 1, 0],
          );
          for (var i = 0; i < 4; i++) {
            await repo.add(TileType.straight);
          }
          if (alreadyConnected) {
            for (final x in [3, 4, 5]) {
              expect(
                await repo.place(x, 7, TileType.straight, 0),
                PlaceResult.placed,
              );
            }
          }
          // Simulate the old version's single saved reward and seen flag.
          await db.customStatement('DELETE FROM water_rewards');
          await db.customStatement(
            'INSERT INTO water_rewards (key, shown) VALUES (?, 1)',
            [entry.value],
          );
          final before = await repo.load();
          expect(before.earnedRewards, {entry.value});
          expect(before.shownRewards, {entry.value});
          expect(before.counts[TileType.straight], alreadyConnected ? 1 : 4);
          expect(before.stations[entry.key]!.reached, alreadyConnected);
          if (alreadyConnected) {
            expect(await repo.deployStation('vampirkastely', null), isNotNull);
          } else {
            for (final x in [3, 4, 5]) {
              expect(
                await repo.place(x, 7, TileType.straight, 0),
                PlaceResult.placed,
              );
            }
          }
          var after = await repo.load();
          final rewards = stationDefinitions[entry.key]!.rewardKeys.toSet();
          expect(after.earnedRewards, rewards);
          expect(after.shownRewards, {entry.value});
          expect(after.counts[TileType.straight], 1);
          final rows = await db
              .customSelect('SELECT key, shown FROM water_rewards')
              .get();
          expect(rows, hasLength(3));
          final road = after.tiles.singleWhere(
            (tile) => tile.column == 4 && tile.row == 7,
          );
          expect(
            await repo.deletePlaced(
              PlacedSelection.road(road),
              expectedRevision: after.revision,
            ),
            isTrue,
          );
          expect(
            await repo.place(4, 7, TileType.straight, 0),
            PlaceResult.placed,
          );
          after = await repo.load();
          expect(after.earnedRewards, rewards);
          expect(after.shownRewards, {entry.value});
          expect(
            (await db.customSelect('SELECT key FROM water_rewards').get()),
            hasLength(3),
          );
        },
      );
    }
  }
}
