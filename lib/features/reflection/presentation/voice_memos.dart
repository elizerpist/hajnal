import 'package:flutter/material.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../../../core/voice/presentation/voice_memos.dart';
import '../application/reflection_controller.dart';

class VoiceMemosSection extends StatelessWidget {
  const VoiceMemosSection({
    super.key,
    required this.controller,
    required this.reflectionId,
  });
  final ReflectionController controller;
  final int reflectionId;
  @override
  Widget build(BuildContext context) => VoiceMemosPanel(
    voice: controller.voice!,
    owner: VoiceOwner.reflection(reflectionId),
    saving: controller.saving,
    start: controller.startVoice,
    stop: controller.stopVoice,
    play: controller.playVoice,
    remove: controller.deleteVoice,
    recover: controller.recoverVoice,
  );
}
