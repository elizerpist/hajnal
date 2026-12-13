import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('memo decoration is resolved by the shared theme', () {
    final panel = File(
      'lib/core/voice/presentation/voice_memos.dart',
    ).readAsStringSync();
    final theme = File('lib/core/theme/hajnal_theme.dart').readAsStringSync();
    expect(panel, contains('style.voiceMemoCard()'));
    expect(panel, isNot(contains('LinearGradient(')));
    expect(theme, contains('BoxDecoration voiceMemoCard()'));
    expect(theme, contains("color('brandAccent')"));
    expect(theme, contains("color('accent')"));
  });

  test('memo title writes follow the existing owner checked voice path', () {
    final controller = File(
      'lib/features/reflection/application/reflection_controller.dart',
    ).readAsStringSync();
    final adapter = File(
      'lib/features/reflection/presentation/voice_memos.dart',
    ).readAsStringSync();
    final coordinator = File(
      'lib/core/voice/application/voice_coordinator.dart',
    ).readAsStringSync();
    final repository = File(
      'lib/core/voice/data/voice_repository.dart',
    ).readAsStringSync();
    expect(adapter, contains('rename: controller.renameVoice'));
    expect(controller, contains('voice!.renameFor('));
    expect(coordinator, contains('_store.renameFor('));
    expect(repository, contains('Future<void> renameFor('));
    expect(repository, contains('displayTitle: Value('));
    expect(repository, contains('_owner(m, owner)'));
    expect(repository, isNot(contains('dart:io')));
    expect(controller, isNot(contains('displayTitle:')));
  });
  test('diagnostics is bounded, opt-in and does not own recording', () {
    final diagnostic = File(
      'lib/core/voice/application/voice_diagnostics.dart',
    );
    expect(diagnostic.existsSync(), isTrue);
    final source = diagnostic.readAsStringSync();
    expect(source, contains('HAJNAL_VOICE_DIAGNOSTICS'));
    expect(source, isNot(contains('VoiceStore')));
    expect(source, isNot(contains('VoicePlatform')));
    final panel = File(
      'lib/features/reflection/presentation/voice_diagnostics.dart',
    );
    expect(panel.existsSync(), isTrue);
    expect(panel.readAsStringSync(), isNot(contains('package:record/')));
    expect(panel.readAsStringSync(), isNot(contains('dart:io')));
    expect(panel.readAsStringSync(), isNot(contains('Clipboard.')));
    expect(panel.readAsStringSync(), isNot(contains('Timer(')));
    expect(source, isNot(contains('dart:io')));
    expect(source, isNot(contains('MethodChannel')));
    final coordinator = File(
      'lib/core/voice/application/voice_coordinator.dart',
    ).readAsStringSync();
    expect(coordinator, contains('_store.confirmStarted('));
    expect(coordinator, contains('_store.starting()'));
    expect(coordinator, contains('_platform.copyDiagnostics('));
  });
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

  test('iOS only reports record after AVAudioRecorder confirms startup', () {
    final delegate = File(
      'third_party/record_ios/ios/record_ios/Sources/record_ios/delegate/RecorderFileDelegate.swift',
    );
    expect(delegate.existsSync(), isTrue);
    final source = delegate.readAsStringSync();
    expect(
      source,
      contains('guard recorder.record(), recorder.isRecording else'),
    );
    expect(
      source.indexOf('guard recorder.record()'),
      lessThan(source.indexOf('m_onRecord()')),
    );
    expect(source, contains('audioRecorderEncodeErrorDidOccur'));
    expect(source, contains('m_onUnexpectedStop(!flag)'));
    final recorder = File(
      'third_party/record_ios/ios/record_ios/Sources/record_ios/Recorder.swift',
    ).readAsStringSync();
    expect(recorder, contains('onUnexpectedStop:'));
    expect(recorder, contains('FlutterError(code: "record"'));
  });
}
