import 'package:flutter/material.dart';
import '../../../core/theme/presentation/hajnal_rename_dialog.dart';

/// History permits an empty name to restore the original state label.
class HistoryRenameDialog extends StatelessWidget {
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
  Widget build(BuildContext context) => HajnalRenameDialog(
    title: title,
    initialTitle: initialTitle,
    hint: hint,
    inputKey: const Key('history-rename-input'),
    onRename: onRename,
  );
}
