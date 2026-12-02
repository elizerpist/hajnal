import 'package:flutter/material.dart';

import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';

Future<bool> confirmApplicationReset(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final style = HajnalStyle.of(context);
      final colors = Theme.of(context).colorScheme;
      return AlertDialog(
        backgroundColor: style.color('surface'),
        title: Text(
          'Alaphelyzetbe állítod a Hajnalt?',
          style: style.text(TextRole.cardTitle),
        ),
        content: Text(
          'Törlődnek a tiszta napok, az előzmények, a feljegyzések, '
          'a hangmemók, a gyakorlókártyák és a beállítások. Ezután újra be kell '
          'állítanod a Hajnalt.',
          style: style.text(TextRole.body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Mégse'),
          ),
          FilledButton(
            style: style
                .button(ButtonRole.primary)
                .copyWith(
                  backgroundColor: WidgetStatePropertyAll(colors.error),
                  foregroundColor: WidgetStatePropertyAll(colors.onError),
                  side: const WidgetStatePropertyAll(BorderSide.none),
                ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Minden törlése'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
