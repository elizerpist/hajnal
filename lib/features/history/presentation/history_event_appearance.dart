import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/editor/application/writing_title.dart';
import '../../../core/theme/history_visual.dart';
import '../application/history_store.dart';

class HistoryEventAppearance {
  const HistoryEventAppearance(this.label, this.icon, this.fill, this.ink);

  final String label;
  final IconData icon;
  final Color fill, ink;

  factory HistoryEventAppearance.of(
    HistoryEventType type,
    HajnalStyle style, {
    bool active = true,
  }) => switch (type) {
    HistoryEventType.start => HistoryEventAppearance(
      'Kezdet',
      Icons.flag_outlined,
      active ? HistoryVisual.node : HistoryVisual.mutedNode,
      active ? style.color('accent') : HistoryVisual.mutedIcon,
    ),
    HistoryEventType.close => HistoryEventAppearance(
      'Lezárás',
      Icons.check,
      active ? HistoryVisual.node : HistoryVisual.mutedNode,
      active ? style.color('accent') : HistoryVisual.mutedIcon,
    ),
    HistoryEventType.note => const HistoryEventAppearance(
      'Pánikjegyzet',
      Icons.favorite_border,
      HistoryVisual.noteNode,
      HistoryVisual.noteIcon,
    ),
    HistoryEventType.meeting => const HistoryEventAppearance(
      'Gyűlés',
      Icons.groups_outlined,
      HistoryVisual.meetingNode,
      HistoryVisual.meetingIcon,
    ),
    HistoryEventType.reflection => const HistoryEventAppearance(
      'Napi reflexió',
      Icons.nightlight_outlined,
      HistoryVisual.reflectionNode,
      HistoryVisual.reflectionIcon,
    ),
    HistoryEventType.practice => HistoryEventAppearance(
      'Gyakorlat',
      Icons.eco_outlined,
      style.color('selected'),
      style.color('accent'),
    ),
    HistoryEventType.sponsor => const HistoryEventAppearance(
      'Szponzorral megbeszélve',
      Icons.forum_outlined,
      HistoryVisual.sponsorNode,
      HistoryVisual.sponsorIcon,
    ),
  };
}

String historyEventTitle(HistoryEvent event, HajnalStyle style) {
  return normalizedWritingTitle(event.title) ??
      HistoryEventAppearance.of(event.type, style).label;
}

class HistoryEventIcon extends StatelessWidget {
  const HistoryEventIcon({
    super.key,
    required this.appearance,
    required this.circular,
    required this.selected,
    required this.onTap,
  });

  final HistoryEventAppearance appearance;
  final bool circular, selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final fill = selected ? style.color('accent') : appearance.fill;
    final ink = selected ? style.color('onAccent') : appearance.ink;
    final shape = circular
        ? const CircleBorder()
        : HistoryVisual.metricIconShape;
    final icon = Center(
      child: Material(
        color: fill,
        shape: circular
            ? CircleBorder(
                side: BorderSide(color: style.color('surface'), width: 3),
              )
            : shape,
        child: SizedBox.square(
          dimension: circular
              ? HistoryVisual.nodeSize
              : HistoryVisual.metricIconSize,
          child: Icon(
            appearance.icon,
            color: ink,
            size: circular
                ? HistoryVisual.eventGlyphSize
                : HistoryVisual.metricGlyphSize,
          ),
        ),
      ),
    );
    if (onTap == null) {
      return SizedBox.square(dimension: HistoryVisual.eventTarget, child: icon);
    }
    final label = selected
        ? '${appearance.label} szűrésének feloldása'
        : '${appearance.label} szűrése';
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Tooltip(
          message: label,
          child: SizedBox.square(
            dimension: HistoryVisual.eventTarget,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(customBorder: shape, onTap: onTap, child: icon),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact display only; the reader always receives the original stored text.
String historyEventPreview(HistoryEvent event) {
  for (final text in [event.detail, event.note]) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.isNotEmpty) return compact;
  }
  if (event.type == HistoryEventType.practice && event.practiceAnswer != null) {
    return event.practiceAnswerLabel;
  }
  return 'Nincs szöveges jegyzet';
}
