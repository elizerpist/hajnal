import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'pcm_windows.dart';

/// Keeps sample conversion and window assembly outside the UI isolate.
class PcmWindowWorker {
  PcmWindowWorker._(
    this._isolate,
    this._receive,
    this._send,
    this._done,
    this._failure,
  );
  final Isolate _isolate;
  final ReceivePort _receive;
  final SendPort _send;
  final Completer<void> _done;
  final List<Object> _failure;
  bool _closed = false, _finishing = false;

  static Future<PcmWindowWorker> start(
    void Function(Float32List) onWindow, {
    int samplesPerWindow = 16000 * 30,
  }) async {
    final receive = ReceivePort();
    final ready = Completer<SendPort>();
    final done = Completer<void>();
    final failure = <Object>[];
    receive.listen((message) {
      if (message is SendPort) {
        if (!ready.isCompleted) ready.complete(message);
      } else if (message is TransferableTypedData) {
        onWindow(message.materialize().asFloat32List());
      } else if (message == 'done') {
        if (!done.isCompleted) done.complete();
      } else {
        failure.add(StateError('PCM worker failed'));
        if (!ready.isCompleted) ready.completeError(failure.last);
        if (!done.isCompleted) done.complete();
      }
    });
    final isolate = await Isolate.spawn(
      _pcmWorker,
      [receive.sendPort, samplesPerWindow],
      onError: receive.sendPort,
      errorsAreFatal: true,
    );
    try {
      final send = await ready.future.timeout(const Duration(seconds: 10));
      return PcmWindowWorker._(isolate, receive, send, done, failure);
    } catch (_) {
      isolate.kill(priority: Isolate.immediate);
      receive.close();
      rethrow;
    }
  }

  void add(List<int> data) {
    if (_closed || _finishing) return;
    final bytes = data is Uint8List ? data : Uint8List.fromList(data);
    _send.send(TransferableTypedData.fromList([bytes]));
  }

  Future<void> finish() async {
    if (_closed || _finishing) return;
    _finishing = true;
    _send.send(null);
    await _done.future;
    _closed = true;
    _receive.close();
    if (_failure.isNotEmpty) throw _failure.first;
  }

  void cancel() {
    if (_closed) return;
    _closed = true;
    _isolate.kill(priority: Isolate.immediate);
    _receive.close();
    if (!_done.isCompleted) _done.complete();
  }
}

void _pcmWorker(List<Object> arguments) {
  final output = arguments[0] as SendPort;
  final windows = PcmWindows(samplesPerWindow: arguments[1] as int);
  final input = ReceivePort();
  output.send(input.sendPort);
  void send(Float32List values) {
    if (values.isNotEmpty) {
      output.send(
        TransferableTypedData.fromList([
          values.buffer.asUint8List(values.offsetInBytes, values.lengthInBytes),
        ]),
      );
    }
  }

  input.listen((message) {
    try {
      if (message == null) {
        send(windows.finish());
        output.send('done');
        input.close();
      } else {
        final bytes = (message as TransferableTypedData)
            .materialize()
            .asUint8List();
        for (final window in windows.add(bytes)) {
          send(window);
        }
      }
    } catch (_) {
      output.send('error');
      input.close();
    }
  });
}
