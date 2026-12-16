import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  for (final version in [22, 23]) {
    test(
      'v$version moves legacy practice privately while preserving reflection and other drafts',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'practice-move-v$version-',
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
        const document =
            '{"version":1,"format":"quill-delta","ops":[{"insert":"Legacy private text\\n"}]}';
        old.execute(
          "INSERT INTO recovery_periods(id,start_local_date,created_at_utc) VALUES(8,'2026-01-01',1)",
        );
        old.execute(
          "INSERT INTO daily_reflections(id,period_id,local_date,mood,body,title,practice_snapshot,observation,note,note_document,completed) VALUES(21,8,'2026-01-02',4,'Daily writing','Own reflection title',?,'remembered','Legacy private text',?,1)",
          [
            '{"title":"Original legacy card","text":"Original legacy content"}',
            document,
          ],
        );
        old.execute(
          "INSERT INTO reflection_practice_answers(reflection_id,card_id,title,card_text,observation,note) VALUES(21,51,'Known card','Known content','attempted','Known private text')",
        );
        old.execute(
          "INSERT INTO voice_memos(memo_id,reflection_id,created_at_utc,duration_ms,byte_length,state) VALUES('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',21,1,1000,128,'ready')",
        );
        old.execute("INSERT INTO water_rewards VALUES('existing',1)");
        old.execute('PRAGMA user_version=$version');
        old.dispose();
        final db = HajnalDatabase(NativeDatabase(file));
        addTearDown(db.close);
        final repository = ReflectionRepository(db, PracticeRepository(db));
        final entries = await db.select(db.practiceEntries).get();
        expect(entries, hasLength(2));
        final legacy = entries.singleWhere((e) => e.cardId == null);
        expect(legacy.periodId, 8);
        expect(legacy.localDate, '2026-01-02');
        expect(legacy.cardTitle, 'Original legacy card');
        expect(legacy.cardText, 'Original legacy content');
        expect(legacy.answer, 'remembered');
        expect(legacy.note, 'Legacy private text');
        expect(legacy.noteDocument, document);
        expect(legacy.title, isNull);
        final reflection = await db.select(db.dailyReflections).getSingle();
        expect(reflection.practiceSnapshot, isNull);
        expect(reflection.observation, isNull);
        expect(reflection.note, isEmpty);
        expect(reflection.noteDocument, isNull);
        expect(reflection.mood, 4);
        expect(reflection.body, 'Daily writing');
        expect(reflection.title, 'Own reflection title');
        expect(reflection.completed, isTrue);
        expect(
          (await db.select(db.voiceMemos).getSingle()).memoId,
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        );
        expect(await db.select(db.waterRewards).get(), hasLength(1));
        await repository.practiceEntries.delete(legacy.id);
        expect((await db.select(db.practiceEntries).getSingle()).cardId, 51);
        expect(
          (await db.select(db.reflectionPracticeAnswers).getSingle()).note,
          'Known private text',
        );
        await repository.practiceEntries.delete(
          (await db.select(db.practiceEntries).getSingle()).id,
        );
        expect(await db.select(db.reflectionPracticeAnswers).get(), isEmpty);
        expect(
          (await db.select(db.dailyReflections).getSingle()).body,
          'Daily writing',
        );
        expect(await db.select(db.voiceMemos).get(), hasLength(1));
      },
    );
  }
}
