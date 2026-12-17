import 'package:flutter/material.dart';
import '../../../core/artwork/practice_artwork.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';

class PracticeSnapshotSurface extends StatelessWidget {
  const PracticeSnapshotSurface({
    super.key,
    required this.cardId,
    required this.text,
    this.title,
    this.onTap,
    this.scrollText = false,
  });
  final int? cardId;
  final String text;
  final String? title;
  final VoidCallback? onTap;
  final bool scrollText;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Material(
      color: style.color('surface'),
      borderRadius: style.card(CardRole.small).borderRadius as BorderRadius?,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (cardId != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: .27,
                    child: Image.asset(
                      PracticeArtwork.forId(cardId!).decoration,
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title?.trim().isNotEmpty == true)
                    Text(
                      title!,
                      style: style.text(TextRole.cardTitle),
                      maxLines: scrollText ? 2 : null,
                      overflow: scrollText ? TextOverflow.ellipsis : null,
                    ),
                  if (scrollText)
                    Flexible(
                      child: SingleChildScrollView(
                        primary: false,
                        child: Text(text, style: style.text(TextRole.body)),
                      ),
                    )
                  else
                    Text(text, style: style.text(TextRole.body)),
                  if (onTap != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Icon(
                        Icons.unfold_more,
                        color: style.color('accent'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
