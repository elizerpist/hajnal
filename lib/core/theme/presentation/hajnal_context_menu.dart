import 'package:flutter/material.dart';
import '../hajnal_theme.dart';

/// The existing memo popup surface, shared by content and period actions.
class HajnalContextMenu<T> extends StatelessWidget {
  const HajnalContextMenu({
    super.key,
    required this.tooltip,
    required this.onSelected,
    required this.itemBuilder,
    this.enabled = true,
    this.icon,
  });
  final String tooltip;
  final ValueChanged<T> onSelected;
  final PopupMenuItemBuilder<T> itemBuilder;
  final bool enabled;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return PopupMenuButton<T>(
      tooltip: tooltip,
      enabled: enabled,
      color: style.color('surface'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: style.color('border')),
      ),
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width - 32).clamp(
          0,
          double.infinity,
        ),
      ),
      offset: const Offset(0, 8),
      icon: icon ?? Icon(Icons.more_vert, color: style.color('accent')),
      onSelected: onSelected,
      itemBuilder: itemBuilder,
    );
  }
}

PopupMenuItem<T> hajnalContextMenuItem<T>(
  BuildContext context, {
  required T value,
  required String label,
  required IconData icon,
  bool enabled = true,
  bool destructive = false,
}) {
  final style = HajnalStyle.of(context);
  final color = destructive
      ? Theme.of(context).colorScheme.error
      : style.color('accent');
  return PopupMenuItem<T>(
    value: value,
    enabled: enabled,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            style: destructive ? TextStyle(color: color) : null,
          ),
        ),
      ],
    ),
  );
}
