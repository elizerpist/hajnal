import 'package:flutter/material.dart';

import 'domain/style_roles.dart';
import 'hajnal_theme.dart';

/// The three meeting markers and matching card stripes in the approved design.
abstract final class MeetingVisual {
  static const open = Color(0xff31b78c);
  static const closed = Color(0xff9370df);
  static const online = Color(0xffefb13e);

  static BoxDecoration heroFade(HajnalStyle style) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        style.color('background').withValues(alpha: 0),
        style.color('background'),
      ],
      stops: const [.30, .96],
    ),
  );

  static BoxDecoration detailBackground(HajnalStyle style) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [style.color('selected'), style.color('background')],
      stops: const [0, .28],
    ),
  );

  static TextStyle calendarDay(HajnalStyle style) =>
      style.text(TextRole.helper).copyWith(fontWeight: FontWeight.w700);

  static TextStyle small(HajnalStyle style) {
    final base = style.text(TextRole.helper);
    return base.copyWith(
      fontSize: base.fontSize! * .78,
      fontWeight: FontWeight.w700,
      height: 1.15,
    );
  }

  static TextStyle itemTitle(HajnalStyle style) {
    final base = style.text(TextRole.cardTitle);
    return base.copyWith(
      fontSize: base.fontSize! * .82,
      fontWeight: FontWeight.w800,
      height: 1.15,
    );
  }

  static TextStyle itemBody(HajnalStyle style) {
    final base = style.text(TextRole.helper);
    return base.copyWith(
      fontSize: base.fontSize! * .85,
      fontWeight: FontWeight.w600,
      height: 1.25,
    );
  }

  static TextStyle detailValue(HajnalStyle style) => itemBody(
    style,
  ).copyWith(color: style.color('primary'), fontWeight: FontWeight.w700);

  static Color tone({required bool isOnline, required bool isClosed}) =>
      isOnline
      ? online
      : isClosed
      ? closed
      : open;
}
