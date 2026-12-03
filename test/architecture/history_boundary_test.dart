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
      'lib/features/history/presentation/history_event_list.dart',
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
    expect(page, contains('deletePeriod(p.id)'));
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
}
