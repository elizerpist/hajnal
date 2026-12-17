import 'dart:async';
import 'package:flutter/material.dart';

class HistoryRenameDialog extends StatefulWidget {
  const HistoryRenameDialog({
    super.key,
    required this.title,
    required this.initialTitle,
    required this.hint,
    required this.onRename,
  });
  final String title, initialTitle, hint;
  final Future<void> Function(String) onRename;
  @override
  State<HistoryRenameDialog> createState() => _HistoryRenameDialogState();
}

class _HistoryRenameDialogState extends State<HistoryRenameDialog> {
  late final _title = TextEditingController(text: widget.initialTitle);
  bool _busy = false, _failed = false;
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.onRename(_title.text);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('history-rename-input'),
            controller: _title,
            autofocus: true,
            readOnly: _busy,
            decoration: InputDecoration(
              labelText: 'Cím',
              hintText: widget.hint,
            ),
            onSubmitted: (_) => unawaited(_save()),
          ),
          if (_failed)
            const Text(
              'Az átnevezés nem sikerült. A cím megmaradt, próbáld újra.',
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Mégse'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Mentés…' : 'Mentés'),
        ),
      ],
    ),
  );
}
