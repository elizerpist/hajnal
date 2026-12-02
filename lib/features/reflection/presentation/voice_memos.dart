import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/voice/application/voice_ports.dart';
import '../../../core/voice/application/voice_coordinator.dart';
import '../application/reflection_controller.dart';
import 'voice_diagnostics.dart';

class VoiceMemosSection extends StatefulWidget {
  const VoiceMemosSection({
    super.key,
    required this.controller,
    required this.reflectionId,
  });
  final ReflectionController controller;
  final int reflectionId;
  @override
  State<VoiceMemosSection> createState() => _VoiceMemosSectionState();
}

class _VoiceMemosSectionState extends State<VoiceMemosSection> {
  late Stream<List<VoiceMemo>> _memos;
  @override
  void initState() {
    super.initState();
    _memos = widget.controller.voice!.watchReady(widget.reflectionId);
  }

  @override
  void didUpdateWidget(covariant VoiceMemosSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reflectionId != widget.reflectionId ||
        oldWidget.controller != widget.controller) {
      _memos = widget.controller.voice!.watchReady(widget.reflectionId);
    }
  }

  String _time(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';
  String _memoTime(Duration value) =>
      value > Duration.zero && value < const Duration(seconds: 1)
      ? '<0:01'
      : _time(value);
  Future<void> _delete(String id, int number) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hangmemó törlése?'),
        content: Text('Törlöd a(z) $number. hangmemót?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Mégse'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Törlés'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      FocusManager.instance.primaryFocus?.unfocus();
      await widget.controller.deleteVoice(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = widget.controller.voice!;
    final style = HajnalStyle.of(context);
    return ListenableBuilder(
      listenable: voice,
      builder: (context, _) => StreamBuilder<List<VoiceMemo>>(
        stream: _memos,
        builder: (context, snapshot) {
          final memos = snapshot.data ?? const <VoiceMemo>[];
          final disabled =
              voice.recording || voice.busy || widget.controller.saving;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Hangmemók',
                      style: style.text(TextRole.cardTitle),
                    ),
                  ),
                  if (voice.diagnostics.enabled)
                    IconButton(
                      tooltip: 'Diagnosztika',
                      onPressed: () => showVoiceDiagnostics(context, voice),
                      icon: Icon(
                        Icons.monitor_heart_outlined,
                        color: style.color('accent'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < memos.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: disabled ? .45 : 1,
                    child: Container(
                      decoration: style.card(CardRole.small),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip:
                                    voice.playingId == memos[index].id &&
                                        voice.isPlaying
                                    ? 'Hangmemó szüneteltetése'
                                    : 'Hangmemó lejátszása',
                                onPressed: disabled
                                    ? null
                                    : () => unawaited(
                                        widget.controller.playVoice(
                                          memos[index].id,
                                        ),
                                      ),
                                icon: Icon(
                                  voice.playingId == memos[index].id &&
                                          voice.isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_fill,
                                  color: style.color('accent'),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Hangmemó ${index + 1}',
                                  style: style.text(TextRole.body),
                                ),
                              ),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 72),
                                child: Text(
                                  _memoTime(memos[index].duration),
                                  style: style.text(TextRole.helper),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hangmemó ${index + 1} törlése',
                                onPressed: disabled
                                    ? null
                                    : () => _delete(memos[index].id, index + 1),
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: style.color('accent'),
                                ),
                              ),
                            ],
                          ),
                          if (voice.playingId == memos[index].id)
                            ValueListenableBuilder<Duration>(
                              valueListenable: voice.position,
                              builder: (context, position, _) => Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    Text(_time(position)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value:
                                            memos[index]
                                                    .duration
                                                    .inMilliseconds ==
                                                0
                                            ? 0
                                            : (position.inMilliseconds /
                                                      memos[index]
                                                          .duration
                                                          .inMilliseconds)
                                                  .clamp(0, 1),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (voice.recording)
                Container(
                  decoration: style
                      .card(CardRole.small)
                      .copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.errorContainer.withValues(alpha: .35),
                      ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: ValueListenableBuilder<Duration>(
                    valueListenable: voice.elapsed,
                    builder: (context, elapsed, _) => Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 4,
                      children: [
                        IntrinsicWidth(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 10,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Felvétel folyamatban',
                                  style: style.text(TextRole.body),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(_time(elapsed)),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: voice.busy
                              ? null
                              : () => unawaited(widget.controller.stopVoice()),
                          icon: const Icon(Icons.stop),
                          label: const Text('Leállítás'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (voice.saving)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Mentés…'),
                )
              else
                OutlinedButton.icon(
                  onPressed: disabled
                      ? null
                      : () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          unawaited(widget.controller.startVoice());
                        },
                  icon: const Icon(Icons.mic_none),
                  label: const Text('Új felvétel'),
                ),
              if (voice.error != null) ...[
                Text(voice.error!, style: style.text(TextRole.helper)),
                if (!voice.recording &&
                    voice.failure != VoiceFailure.interrupted)
                  TextButton(
                    onPressed: voice.busy
                        ? null
                        : () {
                            switch (voice.failure) {
                              case VoiceFailure.start:
                                FocusManager.instance.primaryFocus?.unfocus();
                                unawaited(widget.controller.startVoice());
                              case VoiceFailure.playback:
                                if (voice.retryId != null) {
                                  unawaited(
                                    widget.controller.playVoice(voice.retryId!),
                                  );
                                }
                              case VoiceFailure.deletion:
                                if (voice.retryId != null) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  unawaited(
                                    widget.controller.deleteVoice(
                                      voice.retryId!,
                                    ),
                                  );
                                }
                              case VoiceFailure.saving:
                              case null:
                                unawaited(widget.controller.recoverVoice());
                              case VoiceFailure.interrupted:
                                break;
                            }
                          },
                    child: const Text('Újrapróbálás'),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
