import 'package:flutter/material.dart';

Future<bool> confirmHistoryDeletion(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required Future<void> Function() onConfirm,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _DeletionDialog(
        title: title,
        message: message,
        action: action,
        onConfirm: onConfirm,
      ),
    ) ??
    false;

class _DeletionDialog extends StatefulWidget {
  const _DeletionDialog({
    required this.title,
    required this.message,
    required this.action,
    required this.onConfirm,
  });
  final String title, message, action;
  final Future<void> Function() onConfirm;

  @override
  State<_DeletionDialog> createState() => _DeletionDialogState();
}

class _DeletionDialogState extends State<_DeletionDialog> {
  bool _busy = false, _failed = false;

  Future<void> _delete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.onConfirm();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Törlés folyamatban…'),
            ),
          if (_failed)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('A törlés nem sikerült. Próbáld újra.'),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Mégse'),
        ),
        TextButton(
          onPressed: _busy ? null : _delete,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: Text(widget.action),
        ),
      ],
    ),
  );
}
