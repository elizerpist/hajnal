import 'dart:async';
import 'package:flutter/material.dart';

class HajnalRenameDialog extends StatefulWidget {
  const HajnalRenameDialog({
    super.key,
    required this.title,
    required this.initialTitle,
    required this.hint,
    required this.onRename,
    this.requireTitle = false,
    this.inputKey,
  });
  final String title, initialTitle, hint;
  final bool requireTitle;
  final Key? inputKey;
  final Future<void> Function(String) onRename;
  @override
  State<HajnalRenameDialog> createState() => _HajnalRenameDialogState();
}

class _HajnalRenameDialogState extends State<HajnalRenameDialog> {
  late final _title = TextEditingController(text: widget.initialTitle);
  bool _busy = false, _failed = false;
  @override
  void initState() {
    super.initState();
    _title.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  bool get _valid => !widget.requireTitle || _title.text.trim().isNotEmpty;

  @override
  void dispose() {
    _title.removeListener(_refresh);
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_valid) return;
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
            key: widget.inputKey,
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
          onPressed: _busy || !_valid ? null : _save,
          child: Text(_busy ? 'Mentés…' : 'Mentés'),
        ),
      ],
    ),
  );
}
