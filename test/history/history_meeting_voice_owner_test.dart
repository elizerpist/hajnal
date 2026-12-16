import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/data/voice_repository.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_repository.dart';

void main() {
  test('history occurrence7 carries actual memory2 voice ownership', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO recovery_periods(id,start_local_date,created_at_utc) VALUES(1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO meetings(id,name,start_local_date,start_minute,end_minute) VALUES(1,'Meeting','2026-01-02',600,660)",
    );
    await db.customStatement(
      "INSERT INTO meeting_occurrences VALUES(7,1,'2026-01-02',600,660)",
    );
    await db.customStatement('INSERT INTO meeting_attendances VALUES(7,1)');
    const document =
        '{"version":1,"format":"quill-delta","ops":[{"insert":"Memory\\n"}]}';
    await db.customStatement(
      "INSERT INTO meeting_memories(id,occurrence_id,period_id,body,body_document) VALUES(2,7,1,'Memory',?)",
      [document],
    );
    await db.customStatement(
      "INSERT INTO voice_memos(memo_id,meeting_memory_id,created_at_utc,duration_ms,byte_length,state) VALUES('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',2,1,1000,128,'ready')",
    );
    final history = HistoryRepository(db);
    final period = (await history.watch().first).single;
    expect(period.meetings.single.occurrenceId, 7);
    expect(period.meetings.single.memoryId, 2);
    expect(period.meetings.single.note, 'Memory');
    expect(period.meetings.single.document, document);
    final controller = HistoryController(history, DateTime.now);
    addTearDown(controller.dispose);
    final ready = Completer<void>();
    void receive() {
      if (!controller.loading && !ready.isCompleted) ready.complete();
    }

    controller.addListener(receive);
    receive();
    await ready.future;
    controller.removeListener(receive);
    final event = controller
        .events(period)
        .singleWhere((e) => e.type == HistoryEventType.meeting);
    expect(event.meetingOccurrenceId, 7);
    expect(event.meetingMemoryId, 2);
    expect(event.note, 'Memory');
    expect(event.noteDocument, document);
    final voices = VoiceRepository(db, (_) async => true);
    expect(
      (await voices
              .watchOwner(VoiceOwner.meeting(event.meetingMemoryId!))
              .first)
          .single
          .owner
          .id,
      2,
    );
    expect(await voices.watchOwner(const VoiceOwner.meeting(7)).first, isEmpty);
  });
}
