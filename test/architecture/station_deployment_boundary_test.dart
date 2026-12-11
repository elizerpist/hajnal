import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('station placement has one domain pass and typed store boundaries', () {
    String read(String relative) =>
        File('lib/features/milestones/$relative').readAsStringSync();
    final rules = read('domain/path_rules.dart');
    final store = read('application/water_board_store.dart');
    final controller = read('application/water_controller.dart');
    final repo = read('data/water_board_repository.dart');
    final ui = read('presentation/water_page.dart');
    expect(rules, contains('stationCandidates('));
    expect(store, contains('deployStationResult('));
    expect(store, contains('deployResult('));
    expect(controller, contains('stationAvailability('));
    expect(controller, contains('deployStationResult('));
    expect(repo, contains('PathRules.stationCandidates('));
    expect(
      RegExp(r'PathRules\.stationCandidates\(').allMatches(repo),
      hasLength(1),
    );
    expect(
      RegExp(r'\b(?:store|revisioned)\.deployStation\(').hasMatch(controller),
      isFalse,
    );
    expect(RegExp(r'\bstore\.deploy\(').hasMatch(controller), isFalse);
    expect(ui, contains('stationAvailability('));
    for (final forbidden in [
      'PathRules',
      'WaterBoardRepository',
      'customStatement',
      'waterMilestones',
    ]) {
      expect(ui, isNot(contains(forbidden)), reason: forbidden);
    }
    for (final forbidden in ['BuildContext', 'package:drift/', '/data/']) {
      expect(controller, isNot(contains(forbidden)), reason: forbidden);
    }
    for (final forbidden in ['package:flutter/', 'package:drift/', 'dart:io']) {
      expect(rules, isNot(contains(forbidden)), reason: forbidden);
    }
    final values = read('domain/water_view_data.dart');
    expect(values, isNot(contains('import ')));
    expect(values, isNot(contains('PathRules')));
    expect(controller, contains('get lastStationDeployment'));
    expect(ui, isNot(contains('StationCandidates(')));
    expect(
      RegExp(
        r'\b(?:search|cinemaCandidates|stationCandidates)\s*\(',
      ).allMatches(ui),
      isEmpty,
    );
  });
}
