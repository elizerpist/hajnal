import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'bounded lag recording has one application owner and no persistence',
    () {
      final files = Directory('lib/features/milestones')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      final owners = <String>[];
      for (final file in files) {
        final source = file.readAsStringSync();
        if (source.contains('void startLagCapture(')) owners.add(file.path);
        if (file.path.contains('/domain/') || file.path.contains('/data/')) {
          expect(source, isNot(contains('startLagCapture')), reason: file.path);
        }
      }
      expect(owners, [
        'lib/features/milestones/application/board_diagnostics.dart',
      ]);
      final owner = File(owners.single).readAsStringSync();
      for (final forbidden in [
        'dart:ui',
        'package:flutter/material.dart',
        'water_board_repository',
        'hajnal_database',
        'BuildContext',
      ]) {
        expect(owner, isNot(contains(forbidden)));
      }
      expect(
        File(
          'lib/features/milestones/presentation/board_diagnostic_console.dart',
        ).readAsStringSync(),
        isNot(contains('Timer(')),
      );
    },
  );
}
