import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'history meeting edit targets the exact memory instead of a meeting definition',
    () {
      final app = File('lib/app/hajnal_app.dart').readAsStringSync();
      final controller = File(
        'lib/features/meetings/application/meeting_memory_controller.dart',
      ).readAsStringSync();
      final page = File(
        'lib/features/meetings/presentation/meeting_detail.dart',
      ).readAsStringSync();
      expect(app, contains('expectedMemoryId: memoryId'));
      expect(app, isNot(contains('_editMeetingFromHistory')));
      expect(controller, contains('expectedMemoryId'));
      expect(page, contains('expectedMemoryId: widget.expectedMemoryId'));
    },
  );

  test('meeting UI and application do not depend on storage adapters', () {
    final directory = Directory('lib/features/meetings');
    expect(directory.existsSync(), isTrue);
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path.contains('/presentation/') ||
          file.path.contains('/application/')) {
        for (final forbidden in [
          'package:drift/',
          'core/database/',
          '/data/',
        ]) {
          expect(source, isNot(contains(forbidden)), reason: file.path);
        }
      }
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
      }
    }
  });
  test('voice has one shared panel, typed owners and platform adapter', () {
    final ports = File(
      'lib/core/voice/application/voice_ports.dart',
    ).readAsStringSync();
    expect(ports, contains('class VoiceOwner'));
    expect(ports, contains('VoiceOwner.meeting'));
    expect(
      File('lib/core/voice/presentation/voice_memos.dart').existsSync(),
      isTrue,
    );
    expect(
      File('lib/core/voice/data/voice_repository.dart').readAsStringSync(),
      contains('implements VoiceStore'),
    );
    final files = Directory('lib/features/meetings')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in [
        'package:record/',
        'package:just_audio/',
        'package:audio_session/',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
    }
  });
  test('meeting route teardown drains operations before service closure', () {
    final controllers = File(
      'lib/features/meetings/application/meetings_controller.dart',
    ).readAsStringSync();
    final detail = File(
      'lib/features/meetings/presentation/meeting_detail.dart',
    ).readAsStringSync();
    final app = File('lib/app/hajnal_app.dart').readAsStringSync();
    expect(controllers, contains('OperationTracker'));
    expect(controllers, contains('Future<void> close()'));
    expect(detail, contains('widget.trackRoute?.call('));
    expect(app, contains('await controller.close()'));
  });
  test(
    'meetings and sponsor planning use the same calendar and view switch owner',
    () {
      final meeting = File(
        'lib/features/meetings/presentation/meetings_page.dart',
      ).readAsStringSync();
      final sponsor = File(
        'lib/features/sponsor/presentation/sponsor_appointments.dart',
      ).readAsStringSync();
      final historySwitch = File(
        'lib/features/history/presentation/history_switch.dart',
      ).readAsStringSync();
      expect(meeting, contains('HajnalMonthCalendar('));
      expect(sponsor, contains('HajnalMonthCalendar('));
      expect(sponsor, contains('HajnalViewSwitch('));
      expect(historySwitch, contains('hajnal_view_switch.dart'));
      expect(meeting, isNot(contains('GridView.builder(')));
      expect(sponsor, isNot(contains('GridView.builder(')));
    },
  );
}
