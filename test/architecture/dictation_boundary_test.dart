import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dictation presentation cannot own persistence or audio adapters', () {
    final presentation = Directory('lib/features/dictation/presentation');
    expect(presentation.existsSync(), isTrue);
    for (final file
        in presentation.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final forbidden in [
        "import 'dart:io'",
        'package:drift/',
        'package:record/',
        'package:flutter_whisper_ggml/',
        'package:sherpa_onnx/',
        '/data/',
        'MethodChannel(',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
    }
  });

  test('dictation workflow and microphone lease have single owners', () {
    final coordinator = File(
      'lib/core/dictation/application/dictation_coordinator.dart',
    );
    final lease = File('lib/core/voice/application/microphone_lease.dart');
    expect(coordinator.existsSync(), isTrue);
    expect(lease.existsSync(), isTrue);
    for (final file in [coordinator, lease]) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('BuildContext')), reason: file.path);
      expect(source, isNot(contains("import 'dart:io'")), reason: file.path);
      expect(source, isNot(contains('package:record/')), reason: file.path);
      expect(source, isNot(contains('package:drift/')), reason: file.path);
    }
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (RegExp(r'class\s+MicrophoneLease\b').hasMatch(source)) {
        expect(file.path, lease.path);
      }
      if (RegExp(r'class\s+DictationCoordinator\b').hasMatch(source)) {
        expect(file.path, coordinator.path);
      }
    }
  });

  test('speech engine packages are confined to adapter layer', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (source.contains('package:flutter_whisper_ggml/') ||
          source.contains('package:sherpa_onnx/')) {
        expect(file.path, startsWith('lib/core/dictation/data/'));
      }
    }
  });
}
