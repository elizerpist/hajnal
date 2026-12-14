import 'dart:async';
import 'package:flutter/material.dart';
import '../application/voice_coordinator.dart';
import '../application/voice_diagnostics.dart';
import '../application/voice_ports.dart';
import 'voice_time.dart';

class VoiceSeekTrack extends StatefulWidget {
  const VoiceSeekTrack({
    super.key,
    required this.voice,
    this.hitboxKey,
    required this.disabled,
  });
  final VoiceCoordinator voice;
  final GlobalKey? hitboxKey;
  final bool disabled;

  @override
  State<VoiceSeekTrack> createState() => _VoiceSeekTrackState();
}

class _VoiceSeekTrackState extends State<VoiceSeekTrack> {
  double? _preview;
  int _previewRevision = 0, _geometryRevision = 0;
  int? _session;
  VoiceSeekDrag? _drag;
  Object? _handoff;
  int? _pointer;
  bool _pointerCancelled = false, _pointerBlocked = false;

  @override
  void didUpdateWidget(covariant VoiceSeekTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.voice != widget.voice) {
      if (_drag case final drag?) oldWidget.voice.abandonSeekDrag(drag);
      _previewRevision++;
      _preview = null;
      _session = null;
      _drag = null;
      _handoff = null;
      _pointer = null;
      _pointerCancelled = false;
      _pointerBlocked = false;
    }
  }

  @override
  void dispose() {
    if (_drag case final drag?) widget.voice.abandonSeekDrag(drag);
    super.dispose();
  }

  void _cancelPreview() {
    if (!mounted || _handoff != null) return;
    final drag = _drag;
    setState(() {
      _previewRevision++;
      _preview = null;
    });
    if (drag != null) unawaited(_finishDrag(drag, null));
  }

  Future<void> _finishDrag(VoiceSeekDrag drag, Duration? target) async {
    final token = Object();
    setState(() => _handoff = token);
    try {
      await widget.voice.finishSeekDrag(drag, target);
    } finally {
      if (mounted && _session == drag.session && identical(_handoff, token)) {
        setState(() {
          _handoff = null;
          if (identical(_drag, drag)) _drag = null;
        });
      }
    }
  }

  Future<void> _commit(
    double target,
    int session, {
    VoiceSeekDrag? drag,
  }) async {
    if (_handoff != null) return;
    final revision = ++_previewRevision;
    setState(() => _preview = target);
    if (drag == null) {
      await widget.voice.seek(
        Duration(milliseconds: target.round()),
        session: session,
      );
    } else {
      await _finishDrag(drag, Duration(milliseconds: target.round()));
    }
    if (mounted && revision == _previewRevision && _session == session) {
      setState(() {
        _preview = null;
        if (identical(_drag, drag)) _drag = null;
      });
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<VoicePlaybackFrame?>(
    valueListenable: widget.voice.playback,
    builder: (context, frame, _) {
      if (_session != frame?.session) {
        _session = frame?.session;
        _previewRevision++;
        _preview = null;
        _drag = null;
        _handoff = null;
        _pointer = null;
        _pointerCancelled = false;
        _pointerBlocked = false;
      }
      final duration = frame?.duration;
      final max = duration != null && duration > Duration.zero
          ? duration.inMilliseconds.toDouble()
          : 1.0;
      final actual = duration != null && duration > Duration.zero
          ? (frame?.position.inMilliseconds.toDouble() ?? 0).clamp(0.0, max)
          : 0.0;
      final value = (_preview ?? actual).clamp(0.0, max);
      final isPreview = _preview != null;
      final enabled =
          frame != null &&
          widget.voice.canSeek(frame.session) &&
          _handoff == null &&
          !widget.disabled;
      String label(double position) =>
          '${voiceTime(Duration(milliseconds: position.round()))} / ${duration == null ? 'ismeretlen időtartam' : voiceTime(duration)}';
      final step = max / 20;
      final increased = (value + step).clamp(0.0, max);
      final decreased = (value - step).clamp(0.0, max);
      final labelStyle = DefaultTextStyle.of(
        context,
      ).style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
      final digits = (duration?.inMinutes ?? 0).toString().length;
      final labelPainter = TextPainter(
        text: TextSpan(text: '${'8' * digits}:88', style: labelStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final labelWidth = labelPainter.width.ceilToDouble();
      labelPainter.dispose();
      void traceGeometry(BuildContext trackContext) {
        if (frame == null || !widget.voice.diagnostics.enabled) return;
        final geometryRevision = ++_geometryRevision;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              !trackContext.mounted ||
              _session != frame.session ||
              geometryRevision != _geometryRevision) {
            return;
          }
          final box = trackContext.findRenderObject();
          if (box is! RenderBox || !box.hasSize) return;
          final origin = box.localToGlobal(Offset.zero);
          widget.voice.diagnostics.event(
            0,
            VoiceEvent.renderFrame,
            session: frame.session,
            seekRevision: frame.seekRevision,
            originX: origin.dx,
            trackWidth: box.size.width,
            fillEndX: origin.dx + box.size.width * value / max,
            positionMs: value.round(),
            durationMs: duration?.inMilliseconds,
            playbackState: frame.state.index,
            preview: isPreview,
          );
        });
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                voiceTime(Duration(milliseconds: value.round())),
                style: labelStyle,
                maxLines: 1,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                key: const Key('voice-playback-track'),
                slider: true,
                enabled: enabled,
                excludeSemantics: true,
                label: 'Hangmemó lejátszási helye',
                value: label(value),
                increasedValue: enabled ? label(increased) : null,
                decreasedValue: enabled ? label(decreased) : null,
                onIncrease: enabled
                    ? () => unawaited(_commit(increased, frame.session))
                    : null,
                onDecrease: enabled
                    ? () => unawaited(_commit(decreased, frame.session))
                    : null,
                child: SizedBox(
                  key: widget.hitboxKey,
                  height: 48,
                  // The shared hitbox may move; an old pointer must not follow its source.
                  child: KeyedSubtree(
                    key: ValueKey(frame?.session),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        traceGeometry(context);
                        double target(double dx) => constraints.maxWidth > 0
                            ? (dx / constraints.maxWidth * max).clamp(0.0, max)
                            : 0;
                        void preview(double dx, {bool start = false}) {
                          if (_handoff != null || _pointerBlocked) return;
                          if (start) {
                            final drag = widget.voice.beginSeekDrag(
                              frame!.session,
                            );
                            if (drag == null) return;
                            _drag = drag;
                            _previewRevision++;
                          }
                          if (_drag == null) return;
                          setState(() => _preview = target(dx));
                        }

                        return Listener(
                          onPointerDown: (event) {
                            if (_pointer == null) {
                              _pointer = event.pointer;
                              _pointerCancelled = false;
                              _pointerBlocked = _handoff != null;
                            }
                          },
                          onPointerUp: (event) {
                            if (_pointer == event.pointer) _pointer = null;
                          },
                          onPointerCancel: (event) {
                            if (_pointer != event.pointer) return;
                            _pointer = null;
                            _pointerCancelled = true;
                            _cancelPreview();
                          },
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTapUp: enabled
                                ? (details) {
                                    if (_pointerBlocked) return;
                                    unawaited(
                                      _commit(
                                        target(details.localPosition.dx),
                                        frame.session,
                                      ),
                                    );
                                  }
                                : null,
                            onHorizontalDragStart: enabled
                                ? (details) => preview(
                                    details.localPosition.dx,
                                    start: true,
                                  )
                                : null,
                            onHorizontalDragUpdate: enabled
                                ? (details) => preview(details.localPosition.dx)
                                : null,
                            // Absolute final position includes the first drag event and finger exit.
                            onHorizontalDragEnd: enabled
                                ? (details) {
                                    if (_pointerCancelled ||
                                        _pointerBlocked ||
                                        _drag == null ||
                                        _handoff != null) {
                                      return;
                                    }
                                    unawaited(
                                      _commit(
                                        target(details.localPosition.dx),
                                        frame.session,
                                        drag: _drag,
                                      ),
                                    );
                                  }
                                : null,
                            onHorizontalDragCancel: enabled
                                ? _cancelPreview
                                : null,
                            child: Center(
                              child: LinearProgressIndicator(
                                key: const Key('voice-playback-progress'),
                                value: value / max,
                                minHeight: 6,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: labelWidth,
              child: Text(
                duration == null ? '–:––' : voiceTime(duration),
                style: labelStyle,
                maxLines: 1,
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      );
    },
  );
}
