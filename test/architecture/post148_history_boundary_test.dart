import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shared event owner guard can only read an exact original pair', () {
    final source = File(
      'lib/features/history/data/history_event_owner.dart',
    ).readAsStringSync();
    expect(source, contains('id = ? AND period_id = ?'));
    expect(source, contains('customSelect('));
    for (final forbidden in [
      'customStatement(',
      '.into(',
      '.update(',
      '.delete(',
      'INSERT ',
      'UPDATE ',
      'DELETE ',
    ]) {
      expect(source, isNot(contains(forbidden)), reason: forbidden);
    }
  });
  test(
    'history resolves the exact original event once for menu and reader',
    () {
      final directory = 'lib/features/history/presentation';
      final actions = File(
        '$directory/history_event_actions.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'Repository',
        'core/database/',
        'package:drift/',
      ]) {
        expect(actions, isNot(contains(forbidden)));
      }
      for (final file in [
        'history_event_tile.dart',
        'history_event_reader.dart',
      ]) {
        final source = File('$directory/$file').readAsStringSync();
        expect(source, contains('HistoryEventActions.resolve('), reason: file);
        expect(source, isNot(contains('VoiceOwner.reflection(')), reason: file);
        expect(source, isNot(contains('VoiceOwner.panic(')), reason: file);
      }
      final page = File('$directory/history_page.dart').readAsStringSync();
      expect(page, isNot(contains('p.isScrollFixture')));
      expect(page, isNot(contains('PopupMenuButton<HistoryListLayout>')));
      expect(page, contains('HistoryListLayout.monthIndex'));
      expect(page, contains("style.spacing('compactActionGap')"));
      expect(page, contains('HistoryReaderAnchor('));
      final reader = File(
        '$directory/history_event_reader.dart',
      ).readAsStringSync();
      expect(reader, isNot(contains('height * .84')));
      expect(reader, contains('maxVisibleMemos: 3'));
    },
  );
}
