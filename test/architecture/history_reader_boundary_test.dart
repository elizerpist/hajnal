import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'one reader and event menu serve timeline and calendar without owning storage',
    () {
      final directory = Directory('lib/features/history/presentation');
      final reader = File(
        '${directory.path}/history_event_reader.dart',
      ).readAsStringSync();
      final tile = File(
        '${directory.path}/history_event_tile.dart',
      ).readAsStringSync();
      expect(reader, contains('VoiceMemosPanel.playback('));
      expect(reader, contains('HajnalEditorReader('));
      expect(reader, contains('shape: HistoryVisual.readerShape'));
      expect(reader, contains('findEvent('));
      expect(tile, contains('showHistoryEventReader('));
      expect(tile, contains('HistoryEventMenu('));
      expect(
        reader,
        isNot(contains('owner = VoiceOwner.meeting(id);')),
        reason: 'Meeting occurrence and memory have separate ID sequences.',
      );
      expect(
        File('${directory.path}/history_event_actions.dart').readAsStringSync(),
        contains('event.meetingMemoryId'),
      );
      for (final file in directory.listSync().whereType<File>().where(
        (f) => f.path.endsWith('.dart'),
      )) {
        final source = file.readAsStringSync();
        for (final forbidden in [
          'data/history_repository.dart',
          'core/database/',
          'VoiceCoordinator(',
          'HajnalEditorController(',
          'ReflectionController(',
          'PanicRepository(',
        ]) {
          expect(
            source,
            isNot(contains(forbidden)),
            reason: '${file.path}: $forbidden',
          );
        }
      }
    },
  );
  test(
    'history day markers reuse the onboarding visual token without the calendar rail',
    () {
      final calendar = File(
        'lib/features/history/presentation/history_calendar.dart',
      ).readAsStringSync();
      expect(calendar, contains('style.calendarMarker('));
      expect(calendar, isNot(contains("secondLabel: 'Sáv'")));
      expect(calendar, isNot(contains('bool rail')));
      expect(calendar, isNot(contains('HistoryVisual.calendarCorner')));
      expect(
        File(
          'lib/features/history/presentation/history_page.dart',
        ).readAsStringSync(),
        contains("firstLabel: 'Idővonal'"),
      );
    },
  );
}
