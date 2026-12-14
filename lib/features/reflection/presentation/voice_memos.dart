import 'package:flutter/material.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../../../core/voice/presentation/voice_recording_waveform.dart';
import '../application/reflection_controller.dart';

class VoiceMemosSection extends StatelessWidget {
  const VoiceMemosSection({
    super.key,
    required this.controller,
    required this.reflectionId,
    this.compact = false,
    this.seekTrackKey,
  });
  final ReflectionController controller;
  final int reflectionId;
  final bool compact;
  final GlobalKey? seekTrackKey;
  @override
  Widget build(BuildContext context) => VoiceMemosPanel(
    voice: controller.voice!,
    compact: compact,
    seekTrackKey: seekTrackKey,
    owner: VoiceOwner.reflection(reflectionId),
    saving: controller.saving || controller.navigating,
    start: controller.startVoice,
    stop: controller.stopVoice,
    play: controller.playVoice,
    remove: controller.deleteVoice,
    rename: controller.renameVoice,
    recover: controller.recoverVoice,
  );
}

class ReflectionVoiceButton extends StatelessWidget {
  const ReflectionVoiceButton({super.key, required this.controller});
  final ReflectionController controller;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final waveform = VoiceRecordingWaveform(voice: controller.voice!);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (constraints.hasBoundedWidth)
            Expanded(child: waveform)
          else
            waveform,
          VoiceMemoRecordButton(
            voice: controller.voice!,
            floating: true,
            saving: controller.saving || controller.navigating,
            start: controller.startVoice,
            stop: controller.stopVoice,
          ),
        ],
      );
    },
  );
}
