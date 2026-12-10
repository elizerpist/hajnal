import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'manual clipboard uses the application export owner, never the legacy summary',
    () {
      final console = File(
        'lib/features/milestones/presentation/board_diagnostic_console.dart',
      ).readAsStringSync();
      expect(console, isNot(contains('widget.session.shortReport')));
      expect(console, contains('widget.session.exportReport'));
      expect(console, isNot(contains('Timer(')));
      expect(console, isNot(contains('startLagCapture(')));
      final owner = File(
        'lib/features/milestones/application/board_diagnostics.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'dart:ui',
        'package:flutter/material.dart',
        'BuildContext',
        'hajnal_database',
        'water_board_repository',
        'File(',
      ]) {
        expect(owner, isNot(contains(forbidden)), reason: forbidden);
      }
    },
  );
}
