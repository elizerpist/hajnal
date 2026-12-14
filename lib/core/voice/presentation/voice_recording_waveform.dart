import 'package:flutter/material.dart';
import '../../theme/hajnal_theme.dart';
import '../application/voice_coordinator.dart';
import '../application/voice_recording_levels.dart';

class VoiceRecordingWaveform extends StatelessWidget {
  const VoiceRecordingWaveform({
    super.key,
    required this.voice,
    this.width = 112,
    this.height = 40,
  });
  final VoiceCoordinator voice;
  final double width, height;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: voice,
    builder: (context, _) => voice.recording
        ? _ActiveWaveform(
            levels: voice.recordingLevels,
            width: width,
            height: height,
          )
        : const SizedBox.shrink(),
  );
}

class _ActiveWaveform extends StatefulWidget {
  const _ActiveWaveform({
    required this.levels,
    required this.width,
    required this.height,
  });
  final VoiceRecordingLevels levels;
  final double width, height;
  @override
  State<_ActiveWaveform> createState() => _ActiveWaveformState();
}

class _ActiveWaveformState extends State<_ActiveWaveform>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: VoiceRecordingLevels.window,
    animationBehavior: AnimationBehavior.preserve,
  );
  @override
  void initState() {
    super.initState();
    widget.levels.addListener(_levelsChanged);
    _levelsChanged();
  }

  void _levelsChanged() {
    if (widget.levels.bars.isEmpty) {
      _animation.stop();
    } else {
      _animation.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant _ActiveWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.levels != widget.levels) {
      oldWidget.levels.removeListener(_levelsChanged);
      widget.levels.addListener(_levelsChanged);
      _levelsChanged();
    }
  }

  @override
  void dispose() {
    widget.levels.removeListener(_levelsChanged);
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Hangfelvétel folyamatban',
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: CustomPaint(
            key: const Key('voice-recording-waveform-paint'),
            painter: _WavePainter(
              widget.levels,
              _animation,
              HajnalStyle.of(context).color('accent'),
            ),
          ),
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels, Animation<double> animation, this.color)
    : super(repaint: Listenable.merge([levels, animation]));
  final VoiceRecordingLevels levels;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final now = levels.elapsed;
    for (final bar in levels.bars) {
      final x =
          size.width *
          (1 -
              (now - bar.at).inMicroseconds /
                  VoiceRecordingLevels.window.inMicroseconds);
      final height = (size.height - 4) * bar.level;
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      oldDelegate.levels != levels || oldDelegate.color != color;
}
