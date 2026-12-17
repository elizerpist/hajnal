import 'package:flutter/material.dart';
import '../../theme/hajnal_theme.dart';

/// A presentation-only hint: the caller owns question selection and hiding.
class StarterQuestionRow extends StatelessWidget {
  const StarterQuestionRow({
    super.key,
    required this.text,
    required this.onNext,
    required this.onHide,
    this.icon,
  });

  final String text;
  final Widget? icon;
  final VoidCallback onNext;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      if (icon != null) ...[
        ExcludeSemantics(child: icon!),
        SizedBox(width: HajnalStyle.of(context).spacing('titleGap')),
      ],
      Expanded(
        child: Text(
          text,
          textAlign: TextAlign.left,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      IconButton(
        tooltip: 'Másik kérdés',
        onPressed: onNext,
        icon: const Icon(Icons.refresh),
      ),
      IconButton(
        tooltip: 'Kérdés elrejtése',
        onPressed: onHide,
        icon: const Icon(Icons.close),
      ),
    ],
  );
}
