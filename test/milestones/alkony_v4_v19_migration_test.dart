import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/migration_row_projection.dart';
import '../helpers/daily_slots_fixture.dart';

// Generated with the aa10bb3 app and its v18 schema, not a personal save.
const _fixture = 'test/fixtures/alkony_v4/synthetic_v18.db';

Map<String, List<String>> _allRows(sqlite.Database db) {
  final tables = db.select(
    "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_stat%' ORDER BY name",
  );
  if (db
      .select("PRAGMA table_info(daily_reflections)")
      .any((column) => column['name'] == 'title')) {
    expect(
      db
          .select('SELECT title FROM daily_reflections')
          .map((row) => row['title']),
      everyElement(isNull),
    );
  }
  return {
    for (final table in tables)
      table['name'] as String: [
        for (final row in db.select(
          'SELECT rowid AS __old_rowid__, * FROM "${table['name']}"',
        ))
          jsonEncode([
            for (final entry in row.entries)
              if (!isV25DailySlotColumn(table['name'] as String, entry.key) &&
                  !(table['name'] == 'daily_reflections' &&
                      [
                        'title',
                        'practice_selected_card_id',
                      ].contains(entry.key)) &&
                  !(table['name'] == 'survival_notes' &&
                      ['title', 'published'].contains(entry.key)) &&
                  !(table['name'] == 'voice_memos' &&
                      entry.key == 'survival_note_id'))
                entry.value,
          ]),
      ]..sort(),
  };
}

Future<({Directory dir, String path})> _copyFixture() async {
  final dir = await Directory.systemTemp.createTemp('hajnal-v19-synthetic-');
  final path = '${dir.path}/old.db';
  await File(_fixture).copy(path);
  return (dir: dir, path: path);
}

void main() {
  test('station rowids survive a non-contiguous v18 save', () async {
    final fixture = await _copyFixture();
    addTearDown(() => fixture.dir.delete(recursive: true));
    final old = sqlite.sqlite3.open(fixture.path);
    // A prior deletion can leave gaps in SQLite rowids.
    old.execute("UPDATE water_milestones SET rowid=37 WHERE key='fenyszovo'");
    final before = _allRows(old);
    old.dispose();
    final db = HajnalDatabase(NativeDatabase(File(fixture.path)));
    await WaterBoardRepository(db).load();
    await db.close();
    final upgraded = sqlite.sqlite3.open(fixture.path);
    expect(projectEmptyPracticeEntryCounter(upgraded, _allRows(upgraded)), {
      ...before,
      'reflection_practice_answers': <String>[],
      'practice_entries': <String>[],
    });
    upgraded.dispose();
  });

  test(
    'old application v18 save upgrades with every table row preserved',
    () async {
      final fixture = await _copyFixture();
      addTearDown(() => fixture.dir.delete(recursive: true));
      final old = sqlite.sqlite3.open(fixture.path);
      expect(old.select('PRAGMA user_version').single.values.single, 18);
      expect(old.select('PRAGMA integrity_check').single.values.single, 'ok');
      final before = _allRows(old);
      expect(before['water_milestones'], hasLength(2));
      expect(before['water_tiles'], hasLength(4));
      expect(before['water_rewards'], isNotEmpty);
      expect(before['water_inventory'], isNotEmpty);
      expect(before['recovery_periods'], hasLength(1));
      expect(before['sponsor_topics'], hasLength(1));
      expect(before['sqlite_sequence'], isNotEmpty);
      old.dispose();

      final db = HajnalDatabase(NativeDatabase(File(fixture.path)));
      final state = await WaterBoardRepository(db).load();
      expect(state.stations['lookout']!.anchor, const Cell(4, 6));
      expect(state.stations['fenyszovo']!.anchor, const Cell(8, 5));
      expect(state.stations['fenyszovo']!.size, 2);
      expect(state.stations['fenyszovo']!.reached, isTrue);
      expect(state.shownRewards, contains('fenyszovo_aurora'));
      await db.close();
      final upgraded = sqlite.sqlite3.open(fixture.path);
      expect(upgraded.select('PRAGMA user_version').single.values.single, 25);
      expect(
        upgraded.select('PRAGMA integrity_check').single.values.single,
        'ok',
      );
      expect(upgraded.select('PRAGMA foreign_key_check'), isEmpty);
      expect(projectEmptyPracticeEntryCounter(upgraded, _allRows(upgraded)), {
        ...before,
        'reflection_practice_answers': <String>[],
        'practice_entries': <String>[],
      });
      upgraded.dispose();
    },
  );

  test(
    'new edge stations persist and 3x3 beyond the board is rejected',
    () async {
      final fixture = await _copyFixture();
      addTearDown(() => fixture.dir.delete(recursive: true));
      var db = HajnalDatabase(NativeDatabase(File(fixture.path)));
      var repo = WaterBoardRepository(db);
      final state = await repo.load();
      final existing = [
        for (final s in state.stations.values)
          StationFootprint(s.anchor, s.size, key: s.key),
      ];
      final edge = StationFootprint(const Cell(13, 13), 3, key: 'holdsteg');
      final small = StationFootprint(
        const Cell(15, 0),
        1,
        key: 'vampirkastely',
      );
      expect(
        PathRules.geometryValid(
          state.tiles,
          stations: [...existing, edge, small],
        ),
        isTrue,
      );
      expect(
        PathRules.geometryValid(
          state.tiles,
          stations: [
            ...existing,
            const StationFootprint(Cell(14, 13), 3, key: 'holdsteg'),
          ],
        ),
        isFalse,
      );
      await db
          .into(db.waterMilestones)
          .insert(
            WaterMilestonesCompanion.insert(
              key: 'holdsteg',
              column: 13,
              row: 13,
              size: const Value(3),
            ),
          );
      await db
          .into(db.waterMilestones)
          .insert(
            WaterMilestonesCompanion.insert(
              key: 'vampirkastely',
              column: 15,
              row: 0,
            ),
          );
      await expectLater(
        db
            .into(db.waterMilestones)
            .insert(
              WaterMilestonesCompanion.insert(
                key: 'csillagvonat',
                column: 14,
                row: 13,
                size: const Value(3),
              ),
            ),
        throwsA(
          predicate<Object>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );
      await db.close();
      db = HajnalDatabase(NativeDatabase(File(fixture.path)));
      repo = WaterBoardRepository(db);
      final reloaded = await repo.load();
      expect(reloaded.stations['holdsteg']!.anchor, const Cell(13, 13));
      expect(reloaded.stations['holdsteg']!.size, 3);
      expect(reloaded.stations['vampirkastely']!.anchor, const Cell(15, 0));
      expect(reloaded.stations, isNot(contains('csillagvonat')));
      expect(reloaded.shownRewards, state.shownRewards);
      await db.close();
    },
  );

  test('failed v19 rebuild rolls back all rows, schema and version', () async {
    final fixture = await _copyFixture();
    addTearDown(() => fixture.dir.delete(recursive: true));
    final old = sqlite.sqlite3.open(fixture.path);
    // Deliberately corrupt a disposable test copy to exercise rollback.
    old.execute('PRAGMA ignore_check_constraints=ON');
    old.execute(
      "UPDATE water_milestones SET \"column\"=15 WHERE key='fenyszovo'",
    );
    final before = _allRows(old);
    final oldSchema = old
        .select("SELECT sql FROM sqlite_master WHERE name='water_milestones'")
        .single
        .values
        .single;
    old.dispose();
    final db = HajnalDatabase(NativeDatabase(File(fixture.path)));
    await expectLater(
      WaterBoardRepository(db).load(),
      throwsA(
        predicate<Object>(
          (e) => e.toString().contains('CHECK constraint failed'),
        ),
      ),
    );
    await db.close();
    final failed = sqlite.sqlite3.open(fixture.path);
    expect(failed.select('PRAGMA user_version').single.values.single, 18);
    expect(
      failed
          .select("SELECT sql FROM sqlite_master WHERE name='water_milestones'")
          .single
          .values
          .single,
      oldSchema,
    );
    expect(
      failed.select(
        "SELECT name FROM sqlite_master WHERE name='old_water_milestones_v18'",
      ),
      isEmpty,
    );
    expect(_allRows(failed), before);
    failed.dispose();
  });
}
