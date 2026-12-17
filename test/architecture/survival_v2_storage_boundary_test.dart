import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'one versioned survival owner uses ports and the shared voice engine',
    () {
      final source = File(
        'lib/features/panic/application/survival_controller.dart',
      ).readAsStringSync();
      expect(source, contains('SurvivalVariant'));
      expect(source, contains('remainingListenable'));
      expect(source, contains('VoiceOwner.panic'));
      for (final forbidden in [
        'data/panic_repository',
        'package:drift/',
        'package:flutter/material.dart',
        'BuildContext',
        'Record(',
        'AudioRecorder(',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: forbidden);
      }
      final domain = File(
        'lib/features/panic/domain/survival_session.dart',
      ).readAsStringSync();
      expect(domain, isNot(contains('SurvivalVariant')));
      expect(domain, isNot(contains('package:flutter/')));
      final variant = File(
        'lib/features/panic/application/survival_variant.dart',
      ).readAsStringSync();
      expect(variant, contains('enum SurvivalVariant'));
      expect(variant, contains("import '../domain/survival_v2_station.dart'"));
      expect(variant, isNot(contains('package:flutter/')));
      final controller = File(
        'lib/features/panic/application/panic_controller.dart',
      ).readAsStringSync();
      expect(controller, contains("export 'survival_variant.dart'"));
      expect(controller, isNot(contains("export '../domain/")));
      final repo = File(
        'lib/features/panic/data/panic_repository.dart',
      ).readAsStringSync();
      expect(repo, contains('variant.sessionKey'));
      expect(repo, contains('published'));
      expect(repo, isNot(contains('dailyReflections')));
      expect(
        Directory(
          'lib/features/panic/application',
        ).listSync().whereType<File>().where(
          (f) => f.readAsStringSync().contains('DraftSaver<SurvivalSession>'),
        ),
        hasLength(1),
      );
    },
  );
}
