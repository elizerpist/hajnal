import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import 'card_layout_camera_control_test.dart' as control;

// The widget-test global HTTP mock cannot handshake with the local VM service.
class _VmHttpOverrides extends HttpOverrides {}

/// Test-only standard-library client, kept outside the production logger.
class _TimelineRpc {
  _TimelineRpc(this.socket, this.http) {
    subscription = socket.listen(
      (message) {
        final response = jsonDecode(message as String) as Map<String, dynamic>;
        final pending = requests.remove(response['id']);
        if (pending == null) return;
        if (response['error'] case final error?) {
          pending.completeError(StateError(jsonEncode(error)));
        } else {
          pending.complete(response['result'] as Map<String, dynamic>);
        }
      },
      onError: (Object error) {
        for (final request in requests.values) {
          request.completeError(error);
        }
        requests.clear();
      },
      onDone: () {
        for (final request in requests.values) {
          request.completeError(StateError('VM service WebSocket closed'));
        }
        requests.clear();
      },
    );
  }
  final WebSocket socket;
  final HttpClient http;
  late final StreamSubscription<dynamic> subscription;
  final requests = <int, Completer<Map<String, dynamic>>>{};
  int sequence = 0;

  Future<Map<String, dynamic>> call(
    String method, [
    Map<String, Object?> parameters = const {},
  ]) async {
    final id = ++sequence;
    final response = Completer<Map<String, dynamic>>();
    requests[id] = response;
    socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': parameters,
      }),
    );
    try {
      return await response.future.timeout(const Duration(seconds: 5));
    } finally {
      requests.remove(id);
    }
  }

  Future<void> close() async {
    try {
      await socket.close();
      await subscription.cancel();
    } finally {
      http.close(force: true);
    }
  }
}

void main() {
  final enabled = Platform.environment['CARD_LAYOUT_PHASE'] == 'timeline';
  final artifact = <String, Object?>{
    'environment':
        'Synthetic Flutter WidgetTest on Ubuntu proot ARM64; separate timeline run, never an A/B performance sample',
    'frameAssociation': 'unknown',
    'engineUiRasterAssociation':
        'unpaired; no app/engine clock or frame identity inferred',
  };
  _TimelineRpc? rpc;
  List<dynamic>? previousStreams;
  var active = false, timingsInstalled = false, schedulerSequence = 0;
  final engineSamples = <Map<String, int>>[];
  void timings(List<ui.FrameTiming> timings) {
    if (!active) return;
    for (final timing in timings) {
      engineSamples.add({
        'observed_vm_us': developer.Timeline.now,
        'ui_us': timing.buildDuration.inMicroseconds,
        'raster_us': timing.rasterDuration.inMicroseconds,
      });
    }
  }

  setUpAll(() async {
    if (!enabled) return;
    var stage = 'Service.getInfo';
    try {
      var info = await developer.Service.getInfo().timeout(
        const Duration(seconds: 5),
      );
      if (info.serverWebSocketUri == null) {
        stage = 'Service.controlWebServer';
        info = await developer.Service.controlWebServer(
          enable: true,
          silenceOutput: true,
        ).timeout(const Duration(seconds: 5));
      }
      final endpoint = info.serverWebSocketUri;
      if (endpoint == null) {
        throw UnsupportedError(
          'VM service did not expose a WebSocket endpoint (protocol ${info.majorVersion}.${info.minorVersion})',
        );
      }
      stage = 'WebSocket.connect';
      final http = _VmHttpOverrides().createHttpClient(null);
      try {
        rpc = _TimelineRpc(
          await WebSocket.connect(
            endpoint.toString(),
            customClient: http,
          ).timeout(const Duration(seconds: 5)),
          http,
        );
      } catch (_) {
        http.close(force: true);
        rethrow;
      }
      stage = 'getVMTimelineFlags';
      final flags = await rpc!.call(stage);
      artifact['initialFlags'] = flags;
      previousStreams = flags['recordedStreams'] as List<dynamic>?;
      final available = (flags['availableStreams'] as List<dynamic>)
          .cast<String>()
          .toSet();
      final streams = [
        'Dart',
        'Embedder',
        'GC',
      ].where(available.contains).toList();
      if (!streams.contains('Dart')) {
        throw UnsupportedError('Dart timeline stream unavailable');
      }
      stage = 'setVMTimelineFlags';
      await rpc!.call(stage, {'recordedStreams': streams});
      artifact['recordedStreams'] = streams;
      stage = 'clearVMTimeline';
      await rpc!.call(stage);
      active = true;
      SchedulerBinding.instance.addTimingsCallback(timings);
      timingsInstalled = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        if (!active) return;
        final sequence = ++schedulerSequence;
        developer.Timeline.instantSync(
          'card_control.after_draw_callback',
          arguments: {
            'syntheticSchedulerSequence': sequence,
            'schedulerPhase': SchedulerBinding.instance.schedulerPhase.name,
            'renderViews': RendererBinding.instance.renderViews.length,
            'layoutDirtyViews': RendererBinding.instance.renderViews
                .where((view) => view.debugNeedsLayout)
                .length,
            'paintDirtyViews': RendererBinding.instance.renderViews
                .where((view) => view.debugNeedsPaint)
                .length,
            'frameAssociation': 'unknown',
          },
        );
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!active) return;
          developer.Timeline.instantSync(
            'card_control.post_frame_callback',
            arguments: {
              'syntheticSchedulerSequence': sequence,
              'schedulerPhase': SchedulerBinding.instance.schedulerPhase.name,
              'frameAssociation': 'unknown',
            },
          );
        });
      });
      artifact['status'] = 'recording';
    } catch (error) {
      artifact['status'] = 'unsupported';
      artifact['failure'] = {
        'stage': stage,
        'error': error.toString().replaceAll(
          RegExp(r'(?:ws|http)s?://\S+'),
          '[local VM endpoint]',
        ),
      };
    }
  });

  tearDownAll(() async {
    if (!enabled) return;
    active = false;
    if (timingsInstalled) {
      SchedulerBinding.instance.removeTimingsCallback(timings);
    }
    if (artifact['status'] == 'recording') {
      var stage = 'getVMTimelineMicros';
      try {
        final now = (await rpc!.call(stage))['timestamp'] as int;
        final origin = now > 20000000 ? now - 20000000 : 0;
        stage = 'getVMTimeline';
        artifact['window'] = {
          'timeOriginMicros': origin,
          'timeExtentMicros': now - origin,
        };
        engineSamples.removeWhere(
          (sample) =>
              sample['observed_vm_us']! < origin ||
              sample['observed_vm_us']! > now,
        );
        artifact['timeline'] = await rpc!.call(stage, {
          'timeOriginMicros': origin,
          'timeExtentMicros': now - origin,
        });
        artifact['status'] = 'captured';
      } catch (error) {
        artifact['status'] = 'unsupported';
        artifact['failure'] = {'stage': stage, 'error': error.toString()};
      }
    }
    if (rpc != null) {
      try {
        if (previousStreams != null) {
          await rpc!.call('setVMTimelineFlags', {
            'recordedStreams': previousStreams,
          });
        }
      } catch (error) {
        artifact['restoreError'] = error.toString();
      } finally {
        try {
          await rpc!.close().timeout(const Duration(seconds: 5));
        } catch (error) {
          artifact['closeError'] = error.toString();
        }
      }
    }
    artifact['engineUiRasterSamples'] = engineSamples;
    artifact['syntheticSchedulerCallbacks'] = schedulerSequence;
    final output = File('evidence/osveny-hotpaths-holdsteg/card-timeline.json');
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(jsonEncode(artifact));
  });
  control.main();
}
