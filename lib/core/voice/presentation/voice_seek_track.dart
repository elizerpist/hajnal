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
  int _previewRevision = 0;
  int? _session;

  @override
  void didUpdateWidget(covariant VoiceSeekTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.voice != widget.voice) {
      _previewRevision++;
      _preview = null;
      _session = null;
    }
  }

  Future<void> _commit(double target, int session) async {
    final revision = ++_previewRevision;
    setState(() => _preview = target);
    await widget.voice.seek(
      Duration(milliseconds: target.round()),
      session: session,
    );
    if (mounted && revision == _previewRevision && _session == session) {
      setState(() => _preview = null);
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
      }
      final duration = frame?.duration;
      final max = duration != null && duration > Duration.zero
          ? duration.inMilliseconds.toDouble()
          : 1.0;
      final actual = duration != null && duration > Duration.zero
          ? (frame?.position.inMilliseconds.toDouble() ?? 0).clamp(0.0, max)
          : 0.0;
      final value = (_preview ?? actual).clamp(0.0, max);
      final enabled =
          frame != null &&
          widget.voice.canSeek(frame.session) &&
          !widget.disabled;
      String label(double position) =>
          '${voiceTime(Duration(milliseconds: position.round()))} / ${duration == null ? 'ismeretlen időtartam' : voiceTime(duration)}';
      final step = max / 20;
      final increased = (value + step).clamp(0.0, max);
      final decreased = (value - step).clamp(0.0, max);
      if (frame != null) {
        widget.voice.diagnostics.event(
          0,
          VoiceEvent.renderFrame,
          session: frame.session,
          positionMs: value.round(),
          durationMs: duration?.inMilliseconds,
          playbackState: frame.state.index,
          preview: _preview != null,
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            Text(voiceTime(Duration(milliseconds: value.round()))),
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
                        double target(double dx) => constraints.maxWidth > 0
                            ? (dx / constraints.maxWidth * max).clamp(0.0, max)
                            : 0;
                        void preview(double dx, {bool start = false}) =>
                            setState(() {
                              if (start) _previewRevision++;
                              _preview = target(dx);
                            });
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          onTapUp: enabled
                              ? (details) => unawaited(
                                  _commit(
                                    target(details.localPosition.dx),
                                    frame.session,
                                  ),
                                )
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
                              ? (details) => unawaited(
                                  _commit(
                                    target(details.localPosition.dx),
                                    frame.session,
                                  ),
                                )
                              : null,
                          onHorizontalDragCancel: enabled
                              ? () => setState(() {
                                  _previewRevision++;
                                  _preview = null;
                                })
                              : null,
                          child: Center(
                            child: LinearProgressIndicator(
                              key: const Key('voice-playback-progress'),
                              value: value / max,
                              minHeight: 6,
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
            Text(duration == null ? '–:––' : voiceTime(duration)),
          ],
        ),
      );
    },
  );
}
