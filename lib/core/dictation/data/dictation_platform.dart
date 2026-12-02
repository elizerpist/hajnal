import 'dart:async';

import 'package:flutter/services.dart';

import '../../voice/application/voice_diagnostics.dart';
import '../../voice/application/voice_ports.dart';
import '../application/dictation_ports.dart';
import '../domain/dictation_engine.dart';

abstract interface class ModelResolver {
  Future<bool> available(DictationEngine engine);
  Future<Map<String, String>> prepare(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  );
}

class NativeModelResolver implements ModelResolver {
  static const _channel = MethodChannel(
    'hu.elizerpist.hajnal/dictation_models',
  );

  @override
  Future<bool> available(DictationEngine engine) async {
    try {
      return await _channel.invokeMethod<bool>('available', {
            'engine': engine.id,
          }) ==
          true;
    } on PlatformException catch (error) {
      if (error.code == 'model') return false;
      rethrow;
    }
  }

  @override
  Future<Map<String, String>> prepare(
    DictationEngine engine,
    int attempt,
    DictationCancellation cancellation,
  ) async {
    var active = true;
    unawaited(
      cancellation.whenCancelled.then((_) async {
        if (active) {
          try {
            await _channel.invokeMethod<void>('cancel', {'attempt': attempt});
          } catch (_) {}
        }
      }),
    );
    try {
      if (cancellation.isCancelled) throw StateError('Cancelled');
      final raw = await _channel.invokeMapMethod<String, String>('prepare', {
        'engine': engine.id,
        'attempt': attempt,
      });
      if (raw == null || raw.isEmpty) throw StateError('Model unavailable');
      return raw;
    } finally {
      active = false;
    }
  }
}

abstract interface class SystemSpeech {
  Stream<VoiceInterruption> get interruptions;
  Future<DictationAvailability> availability();
  Future<DictationSession> begin(int id, DictationCancellation cancellation);
  Future<void> close();
}

class NativeSystemSpeech implements SystemSpeech {
  NativeSystemSpeech() {
    _channel.setMethodCallHandler(_event);
  }
  static const _channel = MethodChannel(
    'hu.elizerpist.hajnal/dictation_speech',
  );
  final _interruptions = StreamController<VoiceInterruption>.broadcast();
  final Map<int, _SystemSession> _sessions = {};

  @override
  Stream<VoiceInterruption> get interruptions => _interruptions.stream;

  @override
  Future<DictationAvailability> availability() async {
    final status = await _channel.invokeMethod<String>('availability');
    return switch (status) {
      'available' => DictationAvailability.available,
      'unavailable' => DictationAvailability.unavailable,
      _ => DictationAvailability.unknown,
    };
  }

  @override
  Future<DictationSession> begin(
    int id,
    DictationCancellation cancellation,
  ) async {
    final session = _SystemSession(id, () => _sessions.remove(id));
    _sessions[id] = session;
    unawaited(
      cancellation.whenCancelled.then((_) async {
        try {
          await session.cancel();
        } catch (_) {}
      }),
    );
    try {
      if (cancellation.isCancelled) throw StateError('Cancelled');
      await _channel.invokeMethod<void>('start', {'attempt': id});
      if (cancellation.isCancelled) throw StateError('Cancelled');
      return session;
    } catch (_) {
      try {
        await session.cancel();
      } catch (_) {
        throw const DictationMicrophoneHeld();
      }
      rethrow;
    }
  }

  Future<void> _event(MethodCall call) async {
    if (call.method != 'event' || call.arguments is! Map) return;
    final data = Map<Object?, Object?>.from(call.arguments as Map);
    final id = data['attempt'];
    final type = data['type'];
    if (id is! int || type is! String) return;
    final session = _sessions[id];
    if (session == null) return;
    if (type == 'result' && data['text'] is String) {
      session.deliver(_SpeechOutcome(data['text'] as String));
      if (!session.finishing) {
        _interruptions.add(VoiceInterruption(id, VoiceOutcome.nativeStop));
      }
    } else if (type == 'error' || type == 'interrupted') {
      session.deliver(const _SpeechOutcome(null));
      _interruptions.add(
        VoiceInterruption(
          id,
          type == 'interrupted' ? VoiceOutcome.focus : VoiceOutcome.nativeError,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    for (final session in _sessions.values.toList()) {
      await session.cancel();
    }
    _channel.setMethodCallHandler(null);
    await _interruptions.close();
  }
}

class _SpeechOutcome {
  const _SpeechOutcome(this.text);
  final String? text;
}

class _SystemSession implements DictationSession {
  _SystemSession(this.id, this._remove);
  final int id;
  final void Function() _remove;
  final _result = Completer<_SpeechOutcome>();
  bool finishing = false, _closed = false;
  Future<void>? _cancelling;

  void deliver(_SpeechOutcome value) {
    if (!_result.isCompleted) _result.complete(value);
  }

  @override
  Future<String> finish() async {
    finishing = true;
    try {
      if (!_result.isCompleted) {
        await NativeSystemSpeech._channel.invokeMethod<void>('finish', {
          'attempt': id,
        });
      }
      final outcome = await _result.future.timeout(const Duration(seconds: 20));
      return outcome.text ?? (throw StateError('System recognition failed'));
    } finally {
      await cancel();
    }
  }

  @override
  Future<void> cancel() => _cancelling ??= _cancel();

  Future<void> _cancel() async {
    if (_closed) return;
    _closed = true;
    deliver(const _SpeechOutcome(null));
    _remove();
    await NativeSystemSpeech._channel.invokeMethod<void>('cancel', {
      'attempt': id,
    });
  }
}
