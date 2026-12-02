import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/dictation/data/dictation_settings_repository.dart';
import 'package:hajnal/core/dictation/domain/dictation_engine.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('engine choice persists, default is Whisper Base', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final settings = DictationSettingsRepository(db);
    expect(await settings.load(), DictationEngine.whisperBase);
    await settings.save(DictationEngine.parakeetV3);
    expect(
      await DictationSettingsRepository(db).load(),
      DictationEngine.parakeetV3,
    );
    await db.close();
  });

  test('v10 migrates without changing reflection documents', () async {
    final dir = await Directory.systemTemp.createTemp('hajnal-dictation-v10-');
    final file = File('${dir.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (id,period_id,local_date,body) VALUES (1,1,'2026-01-02','régi')",
    );
    await db.close();
    final old = sqlite.sqlite3.open(file.path);
    old.execute('DROP TABLE IF EXISTS dictation_settings');
    old.execute('PRAGMA user_version=10');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    expect((await db.select(db.dailyReflections).getSingle()).body, 'régi');
    expect(
      await DictationSettingsRepository(db).load(),
      DictationEngine.whisperBase,
    );
    await db.close();
    await dir.delete(recursive: true);
  });
}
