import 'dart:async';
import 'package:flutter/material.dart';
import '../../artwork/reflection_dawn.dart';
import '../../theme/domain/style_roles.dart';
import '../../theme/hajnal_theme.dart';
import '../../theme/presentation/hajnal_context_menu.dart';
import '../application/voice_ports.dart';
import '../application/voice_coordinator.dart';
import 'voice_diagnostics.dart';
import 'voice_seek_track.dart';
import 'voice_time.dart';

String _memoTitle(VoiceMemo memo, int number) =>
    memo.displayTitle ?? 'Hangmemó $number';

enum _MemoAction { rename, delete }

const _memoRowGap = 8.0;

class VoiceMemosPanel extends StatefulWidget {
  const VoiceMemosPanel({
    super.key,
    required this.voice,
    required this.owner,
    required this.saving,
    required this.start,
    required this.stop,
    required this.play,
    required this.remove,
    required this.recover,
    this.compact = false,
    this.rename,
    this.seekTrackKey,
  }) : _readOnly = false,
       maxVisibleMemos = null;

  const VoiceMemosPanel.playback({
    super.key,
    required this.voice,
    required this.owner,
    required this.play,
    this.seekTrackKey,
    this.maxVisibleMemos,
  }) : assert(maxVisibleMemos == null || maxVisibleMemos > 0),
       _readOnly = true,
       saving = false,
       compact = true,
       start = null,
       stop = null,
       remove = null,
       recover = null,
       rename = null;

  final bool _readOnly;
  final int? maxVisibleMemos;
  final VoiceCoordinator voice;
  final VoiceOwner owner;
  final bool saving;
  final bool compact;
  final Future<void> Function()? start, stop, recover;
  final Future<void> Function(String) play;
  final Future<bool> Function(String)? remove;
  final Future<bool> Function(String id, String title)? rename;
  final GlobalKey? seekTrackKey;
  @override
  State<VoiceMemosPanel> createState() => _VoiceMemosPanelState();
}

class _VoiceMemosPanelState extends State<VoiceMemosPanel> {
  late Stream<List<VoiceMemo>> _memos;
  final _rowKeys = <String, GlobalKey>{};
  double? _visibleMemoHeight;
  @override
  void initState() {
    super.initState();
    _memos = widget.voice.watchOwner(widget.owner);
  }

  @override
  void didUpdateWidget(covariant VoiceMemosPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.owner != widget.owner || oldWidget.voice != widget.voice) {
      _memos = widget.voice.watchOwner(widget.owner);
      _rowKeys.clear();
      _visibleMemoHeight = null;
    }
  }

  Widget _memoViewport(List<VoiceMemo> memos, Widget content) {
    final limit = widget.maxVisibleMemos;
    if (limit == null) return content;
    if (memos.length <= limit) {
      return SingleChildScrollView(
        key: const Key('voice-memos-scroll'),
        child: content,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      var height = 0.0;
      for (final memo in memos.take(limit)) {
        final row = _rowKeys[memo.id]?.currentContext?.findRenderObject();
        if (row is! RenderBox || !row.hasSize) return;
        height += row.size.height + _memoRowGap;
      }
      if (_visibleMemoHeight != height) {
        setState(() => _visibleMemoHeight = height);
      }
    });
    return ConstrainedBox(
      key: const Key('voice-memos-bounded-viewport'),
      constraints: BoxConstraints(
        maxHeight: _visibleMemoHeight ?? double.infinity,
      ),
      child: SingleChildScrollView(
        key: const Key('voice-memos-scroll'),
        child: content,
      ),
    );
  }

  String _memoTime(Duration value) =>
      value > Duration.zero && value < const Duration(seconds: 1)
      ? '<0:01'
      : voiceTime(value);

  Future<void> _rename(String id, String title) async {
    var edited = title;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Hangmemó átnevezése'),
          content: TextFormField(
            initialValue: title,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Hangmemó neve'),
            onChanged: (value) => update(() => edited = value),
            onFieldSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                Navigator.pop(context, value.trim());
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Mégse'),
            ),
            FilledButton(
              onPressed: edited.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, edited.trim()),
              child: const Text('Mentés'),
            ),
          ],
        ),
      ),
    );
    final onRename = widget.rename;
    if (value == null || !mounted || onRename == null) return;
    bool saved;
    try {
      saved = await onRename(id, value);
    } catch (_) {
      saved = false;
    }
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Az átnevezés nem sikerült. Próbáld újra.'),
        ),
      );
    }
  }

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
      await widget.remove!(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = widget.voice;
    final style = HajnalStyle.of(context);
    return ListenableBuilder(
      listenable: voice,
      builder: (context, _) => StreamBuilder<List<VoiceMemo>>(
        stream: _memos,
        builder: (context, snapshot) {
          final memos = snapshot.data ?? const <VoiceMemo>[];
          final disabled = voice.recording || voice.busy || widget.saving;
          return _memoViewport(
            memos,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: widget.compact
                  ? MainAxisSize.min
                  : MainAxisSize.max,
              children: [
                if (!widget.compact) ...[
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
                ],
                for (var index = 0; index < memos.length; index++)
                  Padding(
                    key: ValueKey('voice-memo-${memos[index].id}'),
                    padding: const EdgeInsets.only(bottom: _memoRowGap),
                    child: Opacity(
                      key:
                          widget.maxVisibleMemos != null &&
                              index < widget.maxVisibleMemos!
                          ? _rowKeys.putIfAbsent(memos[index].id, GlobalKey.new)
                          : null,
                      opacity: !widget.compact && disabled ? .45 : 1,
                      child: Container(
                        key: const Key('voice-memo-card'),
                        decoration: widget.compact
                            ? style.card(CardRole.small)
                            : style.voiceMemoCard(),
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
                                  onPressed:
                                      !voice.canPlay(memos[index].id) ||
                                          widget.saving
                                      ? null
                                      : () => unawaited(
                                          widget.play(memos[index].id),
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _memoTitle(memos[index], index + 1),
                                        style: style.text(TextRole.body),
                                      ),
                                      if (widget.compact)
                                        const ReflectionVoiceWave(),
                                    ],
                                  ),
                                ),
                                if (voice.playingId != memos[index].id)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 72,
                                    ),
                                    child: Text(
                                      _memoTime(memos[index].duration),
                                      style: style.text(TextRole.helper),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                if (widget.compact && !widget._readOnly)
                                  HajnalContextMenu<_MemoAction>(
                                    tooltip: 'Hangmemó ${index + 1} menüje',
                                    enabled: !disabled,
                                    onSelected: (action) {
                                      switch (action) {
                                        case _MemoAction.rename:
                                          unawaited(
                                            _rename(
                                              memos[index].id,
                                              _memoTitle(
                                                memos[index],
                                                index + 1,
                                              ),
                                            ),
                                          );
                                        case _MemoAction.delete:
                                          unawaited(
                                            _delete(memos[index].id, index + 1),
                                          );
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      hajnalContextMenuItem(
                                        context,
                                        value: _MemoAction.rename,
                                        label: 'Átnevezés',
                                        icon: Icons.edit_outlined,
                                        enabled: widget.rename != null,
                                      ),
                                      const PopupMenuDivider(height: 1),
                                      hajnalContextMenuItem(
                                        context,
                                        value: _MemoAction.delete,
                                        label: 'Törlés',
                                        icon: Icons.delete_outline,
                                        destructive: true,
                                      ),
                                    ],
                                  )
                                else if (!widget._readOnly)
                                  IconButton(
                                    tooltip: 'Hangmemó ${index + 1} törlése',
                                    onPressed: disabled
                                        ? null
                                        : () => _delete(
                                            memos[index].id,
                                            index + 1,
                                          ),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: style.color('accent'),
                                    ),
                                  ),
                              ],
                            ),
                            if (voice.playingId == memos[index].id)
                              VoiceSeekTrack(
                                key: ValueKey('voice-seek-${memos[index].id}'),
                                voice: voice,
                                hitboxKey: widget.seekTrackKey,
                                disabled: widget.saving,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!widget.compact && !widget._readOnly) ...[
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
                            Text(voiceTime(elapsed)),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(0, 48),
                              ),
                              onPressed: voice.busy
                                  ? null
                                  : () => unawaited(widget.stop!()),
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
                              unawaited(widget.start!());
                            },
                      icon: const Icon(Icons.mic_none),
                      label: const Text('Új felvétel'),
                    ),
                ],
                if (voice.error != null &&
                    (!widget._readOnly ||
                        voice.failure == VoiceFailure.playback)) ...[
                  Text(voice.error!, style: style.text(TextRole.helper)),
                  if (!voice.recording &&
                      voice.failure != VoiceFailure.interrupted)
                    TextButton(
                      onPressed: voice.busy
                          ? null
                          : () {
                              if (widget._readOnly) {
                                if (voice.failure == VoiceFailure.playback &&
                                    voice.retryId != null) {
                                  unawaited(widget.play(voice.retryId!));
                                }
                                return;
                              }
                              switch (voice.failure) {
                                case VoiceFailure.start:
                                  if (!widget.compact) {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                  }
                                  unawaited(widget.start!());
                                case VoiceFailure.playback:
                                  if (voice.retryId != null) {
                                    unawaited(widget.play(voice.retryId!));
                                  }
                                case VoiceFailure.deletion:
                                  if (voice.retryId != null) {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    unawaited(widget.remove!(voice.retryId!));
                                  }
                                case VoiceFailure.saving:
                                case null:
                                  unawaited(widget.recover!());
                                case VoiceFailure.interrupted:
                                  break;
                              }
                            },
                      child: const Text('Újrapróbálás'),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class VoiceMemoRecordButton extends StatelessWidget {
  const VoiceMemoRecordButton({
    super.key,
    required this.voice,
    required this.saving,
    required this.start,
    required this.stop,
    this.floating = false,
  });
  final VoiceCoordinator voice;
  final bool saving;
  final bool floating;
  final Future<void> Function() start, stop;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: voice,
    builder: (context, _) => ValueListenableBuilder<Duration>(
      valueListenable: voice.elapsed,
      builder: (context, elapsed, _) {
        final recording = voice.recording;
        final busy = saving || voice.busy;
        final time = voiceTime(elapsed);
        final onPressed = busy
            ? null
            : () => unawaited(recording ? stop() : start());
        return Semantics(
          liveRegion: recording,
          label: recording ? 'Hangmemó felvétel folyamatban, $time' : null,
          child: floating
              ? FloatingActionButton(
                  heroTag: null,
                  tooltip: recording
                      ? 'Hangmemó rögzítésének leállítása'
                      : 'Hangmemó rögzítése',
                  backgroundColor: HajnalStyle.of(context).color('accent'),
                  foregroundColor: HajnalStyle.of(context).color('onAccent'),
                  shape: const CircleBorder(),
                  onPressed: onPressed,
                  child: Icon(recording ? Icons.stop : Icons.mic_none),
                )
              : TextButton.icon(
                  onPressed: onPressed,
                  icon: Icon(recording ? Icons.stop : Icons.mic_none),
                  label: Text(
                    recording
                        ? 'Leállítás · $time'
                        : busy
                        ? (saving || voice.saving ? 'Mentés…' : 'Indítás…')
                        : 'Hangmemó',
                  ),
                ),
        );
      },
    ),
  );
}
