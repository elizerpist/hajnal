import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('history keeps persistence out of UI and state', () {
    final files = Directory('lib/features/history')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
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
      if (file.path.endsWith('/history_repository.dart')) {
        for (final mutation in ['.into(', '.update(', '.delete(']) {
          expect(source, isNot(contains(mutation)), reason: file.path);
        }
      }
    }
  });

  test('deletion goes through an application contract and one adapter', () {
    final ui = File(
      'lib/features/history/presentation/history_event_menu.dart',
    ).readAsStringSync();
    final tile = File(
      'lib/features/history/presentation/history_event_tile.dart',
    ).readAsStringSync();
    final reader = File(
      'lib/features/history/presentation/history_event_reader.dart',
    ).readAsStringSync();
    final page = File(
      'lib/features/history/presentation/history_page.dart',
    ).readAsStringSync();
    final controller = File(
      'lib/features/history/application/history_controller.dart',
    ).readAsStringSync();
    final adapter = File(
      'lib/features/history/data/history_deletion_repository.dart',
    ).readAsStringSync();
    expect(ui, contains('onConfirm: () => onDelete!(event)'));
    expect(tile, contains('HistoryEventMenu('));
    expect(reader, contains('HistoryEventMenu('));
    expect(tile, isNot(contains('confirmHistoryDeletion(')));
    expect(reader, isNot(contains('confirmHistoryDeletion(')));
    expect(page, contains('HistoryPeriodMenu('));
    final periodMenu = File(
      'lib/features/history/presentation/history_period_menu.dart',
    ).readAsStringSync();
    expect(periodMenu, contains('controller.deletePeriod(period.id)'));
    expect(
      periodMenu,
      contains('!period.active && controller.deletion != null'),
    );
    expect(controller, contains('HistoryDeletion'));
    expect(adapter, contains('_db.transaction('));
  });

  test('timeline has one bounded list and one filter owner', () {
    final page = File(
      'lib/features/history/presentation/history_page.dart',
    ).readAsStringSync();
    final rows = File(
      'lib/features/history/presentation/history_event_list.dart',
    ).readAsStringSync();
    final controller = File(
      'lib/features/history/application/history_controller.dart',
    ).readAsStringSync();
    final repository = File(
      'lib/features/history/data/history_repository.dart',
    ).readAsStringSync();
    expect(rows, contains('ListView.separated('));
    expect(page, contains('onTypeTap: widget.controller.toggleFilter'));
    expect(controller, contains('void toggleFilter('));
    expect(repository, contains('UNION ALL'));
    expect(repository, isNot(contains('leftOuterJoin(')));
  });
  test('timeline variants share one card and an indexed lazy viewport', () {
    final tile = File(
      'lib/features/history/presentation/history_event_tile.dart',
    );
    final timeline = File(
      'lib/features/history/presentation/history_timeline.dart',
    );
    final model = File(
      'lib/features/history/application/history_timeline_rows.dart',
    );
    expect(tile.existsSync(), isTrue);
    expect(timeline.existsSync(), isTrue);
    expect(model.existsSync(), isTrue);
    final grouped = timeline.readAsStringSync();
    final rows = model.readAsStringSync();
    expect(grouped, contains('ScrollablePositionedList.builder('));
    expect(grouped, contains('jumpTo(index:'));
    expect(
      grouped,
      isNot(contains('HistoryTimelineRows(widget.events)')),
      reason: 'layout changes reuse the chapter data index',
    );
    for (final forbidden in [
      'GlobalKey',
      'ensureVisible',
      'visibleEvents(',
      'toggleFilter(',
      'showDialog',
      'jumpToPosition',
      'itemExtent:',
    ]) {
      expect(grouped, isNot(contains(forbidden)));
    }
    for (final forbidden in [
      'package:flutter/',
      'package:drift/',
      '/data/',
      'sort(',
      '.where(',
    ]) {
      expect(rows, isNot(contains(forbidden)));
    }
    final original = File(
      'lib/features/history/presentation/history_event_list.dart',
    ).readAsStringSync();
    expect(original, contains('HistoryEventTile('));
    expect(grouped, contains('HistoryEventTile('));
    expect(original, isNot(contains('showDialog')));
    final page = File(
      'lib/features/history/presentation/history_page.dart',
    ).readAsStringSync();
    expect(page, contains('PageView.builder('));
    expect(page, contains('HistoryListLayout.monthIndex'));
    expect(page, isNot(contains('SharedPreferences')));
  });
  test('history and voice share only the neutral memo popup renderer', () {
    final primitive = File(
      'lib/core/theme/presentation/hajnal_context_menu.dart',
    );
    expect(primitive.existsSync(), isTrue);
    final source = primitive.readAsStringSync();
    expect(source, contains('class HajnalContextMenu'));
    for (final forbidden in [
      'voice/',
      'features/',
      'HistoryController',
      'Repository',
    ]) {
      expect(source, isNot(contains(forbidden)));
    }
    for (final path in [
      'lib/core/voice/presentation/voice_memos.dart',
      'lib/features/history/presentation/history_event_menu.dart',
      'lib/features/history/presentation/history_period_menu.dart',
    ]) {
      final consumer = File(path).readAsStringSync();
      expect(consumer, contains('HajnalContextMenu<'), reason: path);
      expect(consumer, contains('hajnalContextMenuItem('), reason: path);
      expect(consumer, isNot(contains('PopupMenuButton<')), reason: path);
    }
  });
  test('compact history cards own one icon divider and action-date column', () {
    final tile = File(
      'lib/features/history/presentation/history_event_tile.dart',
    ).readAsStringSync();
    final appearance = File(
      'lib/features/history/presentation/history_event_appearance.dart',
    ).readAsStringSync();
    final periodMenu = File(
      'lib/features/history/presentation/history_period_menu.dart',
    ).readAsStringSync();
    expect(RegExp(r'HistoryEventIcon\(').allMatches(tile).length, 1);
    expect(tile, contains("Key('history-event-divider')"));
    expect(tile, contains("Key('history-event-actions')"));
    expect(tile, contains('HistoryVisual.eventMinimumHeight'));
    expect(appearance, contains('HistoryVisual.eventGlyphSize'));
    expect(appearance, contains('HistoryVisual.metricGlyphSize'));
    expect(periodMenu, isNot(contains('!period.isScrollFixture')));
    expect(periodMenu, contains('controller.renamePeriod(period.id, title)'));
    expect(periodMenu, isNot(contains('Repository')));
  });
}
