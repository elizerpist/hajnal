import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('audio plugins and private files have one adapter owner', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final plugin in [
        'package:record/',
        'package:just_audio/',
        'package:audio_session/',
      ]) {
        if (source.contains(plugin)) {
          expect(
            file.path,
            'lib/core/voice/data/voice_platform.dart',
            reason: plugin,
          );
        }
      }
      if (file.path.contains('/presentation/') ||
          file.path.contains('/application/')) {
        expect(source, isNot(contains("import 'dart:io'")), reason: file.path);
        expect(source, isNot(contains('package:record/')), reason: file.path);
        expect(
          source,
          isNot(contains('package:just_audio/')),
          reason: file.path,
        );
        expect(
          source,
          isNot(contains('package:audio_session/')),
          reason: file.path,
        );
      }
    }
    expect(
      File('lib/core/voice/data/voice_platform.dart').existsSync(),
      isTrue,
    );
    expect(
      File('lib/core/voice/application/voice_coordinator.dart').existsSync(),
      isTrue,
    );
    expect(
      File('lib/core/voice/data/voice_repository.dart').existsSync(),
      isTrue,
    );
  });

  test('voice persistence has designated writers', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (RegExp(
        r'(?:into|update|delete)\([^)]*\.(?:voiceMemos|voiceCleanup)',
      ).hasMatch(source)) {
        expect(file.path, 'lib/core/voice/data/voice_repository.dart');
      }
    }
  });
}
