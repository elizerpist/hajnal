import 'package:flutter/material.dart';
import '../application/voice_coordinator.dart';
import 'voice_memos.dart';
import 'voice_recording_waveform.dart';

class VoiceMemoFloatingControl extends StatelessWidget {
  const VoiceMemoFloatingControl({
    super.key,
    required this.voice,
    required this.saving,
    required this.start,
    required this.stop,
  });
  final VoiceCoordinator voice;
  final bool saving;
  final Future<void> Function() start, stop;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final waveform = VoiceRecordingWaveform(voice: voice);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (constraints.hasBoundedWidth)
            Expanded(child: waveform)
          else
            waveform,
          VoiceMemoRecordButton(
            voice: voice,
            floating: true,
            saving: saving,
            start: start,
            stop: stop,
          ),
        ],
      );
    },
  );
}
