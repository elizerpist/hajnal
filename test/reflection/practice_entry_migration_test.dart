import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  for (final version in [22, 23]) {
    test(
      'v$version forward migration preserves legacy meanings, panic and portable snapshots',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'practice-v$version-',
        );
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/old.db');
        final old = sqlite.sqlite3.open(file.path);
        final schema =
            jsonDecode(
                  File(
                    'drift_schemas/drift_schema_v$version.json',
                  ).readAsStringSync(),
                )
                as Map;
        for (final entity in schema['fixed_sql'] as List) {
          for (final statement in entity['sql'] as List) {
            if (statement['dialect'] == 'sqlite') {
              old.execute(statement['sql'] as String);
            }
          }
        }
        old.execute(
          "INSERT INTO recovery_periods(id,start_local_date,created_at_utc) VALUES(8,'2026-01-01',1)",
        );
        old.execute(
          "INSERT INTO daily_reflections(id,period_id,local_date,completed) VALUES(21,8,'2026-01-02',1),(22,8,'2026-01-03',1)",
        );
        old.execute(
          "INSERT INTO reflection_practice_answers(reflection_id,card_id,title,card_text,observation,note) VALUES(21,51,'Card title','Original snapshot','remembered','Legacy note'),(22,52,'Another card','Second snapshot','attempted','')",
        );
        old.execute(
          "INSERT INTO survival_sessions VALUES(1,'{\"version\":1,\"legacy\":true}'),(2,'{\"version\":1,\"v2\":true}')",
        );
        old.execute(
          "INSERT INTO survival_notes(id,body,created_at_utc,period_id) VALUES(91,'Panic survives',1,8)",
        );
        if (version == 23) {
          old.execute(
            "INSERT INTO voice_memos(memo_id,survival_note_id,created_at_utc,duration_ms,byte_length,state) VALUES('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',91,1,1000,128,'ready')",
          );
        }
        old.execute("INSERT INTO water_rewards VALUES('existing',1)");
        old.execute('PRAGMA user_version=$version');
        old.dispose();
        var db = HajnalDatabase(NativeDatabase(file));
        final practices = await db.select(db.practiceEntries).get();
        expect(practices.map((e) => e.answer), ['remembered', 'attempted']);
        expect(practices.every((e) => e.completed), isTrue);
        expect(practices.every((e) => e.title == null), isTrue);
        expect(practices.first.cardTitle, 'Card title');
        expect(practices.first.cardText, 'Original snapshot');
        expect(practices.first.periodId, 8);
        expect(
          (await db.select(db.dailyReflections).get()).every(
            (e) => !e.completed,
          ),
          isTrue,
        );
        expect(
          (await db.select(db.survivalNotes).getSingle()).body,
          'Panic survives',
        );
        expect(await db.select(db.survivalSessions).get(), hasLength(2));
        if (version == 23) {
          final memo = await db.select(db.voiceMemos).getSingle();
          expect(memo.memoId, 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
          expect(memo.survivalNoteId, 91);
          expect(memo.durationMs, 1000);
        }
        expect(await db.select(db.waterRewards).get(), hasLength(1));
        expect(
          await db.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
        final ids = practices.map((e) => e.id).toList();
        await db.close();
        // Portable synthetic known-format DB snapshot, not an Android/encrypted backup claim.
        final portable = await file.copy('${dir.path}/portable.db');
        db = HajnalDatabase(NativeDatabase(portable));
        expect(
          (await db.select(db.practiceEntries).get()).map((e) => e.id),
          ids,
        );
        expect(await db.select(db.survivalSessions).get(), hasLength(2));
        if (version == 23) {
          expect(
            (await db.select(db.voiceMemos).getSingle()).survivalNoteId,
            91,
          );
        }
        expect(await db.select(db.waterRewards).get(), hasLength(1));
        await db.close();
      },
    );
  }
}
