import 'package:flutter/material.dart';

import 'domain/style_roles.dart';
import 'hajnal_theme.dart';

/// Visual roles shared by the sponsor screens, resolved from the active style.
abstract final class SponsorVisual {
  static BorderRadius get avatar => BorderRadius.circular(100);
  static BorderRadius get portrait => BorderRadius.circular(60);
  static BorderRadius get quickAction => BorderRadius.circular(17);
  static BorderRadius get tab => BorderRadius.circular(13);
  static BorderRadius get day => BorderRadius.circular(12);
  static BorderRadius card(HajnalStyle s) =>
      BorderRadius.circular(s.definitions.cards[CardRole.large]!.radius);
  static OutlinedBorder get timeShape =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  static Color quickActionColor(HajnalStyle s) => Color.alphaBlend(
    s.color('selected').withValues(alpha: .25),
    s.color('surface'),
  );
  static TextStyle profile(HajnalStyle s, {required bool compact}) =>
      s.text(TextRole.cardTitle).copyWith(fontSize: compact ? 16 : 23);
  static TextStyle heading(HajnalStyle s) => s
      .text(TextRole.cardTitle)
      .copyWith(fontSize: 17, fontWeight: FontWeight.bold);
  static TextStyle helperBold(HajnalStyle s) =>
      s.text(TextRole.helper).copyWith(fontWeight: FontWeight.w700);
  static TextStyle subtitleBold(HajnalStyle s) =>
      s.text(TextRole.cardSubtitle).copyWith(fontWeight: FontWeight.w700);
  static TextStyle listHint(HajnalStyle s) =>
      s.text(TextRole.helper).copyWith(fontSize: 11);
  static TextStyle listTitle(HajnalStyle s) =>
      s.text(TextRole.cardTitle).copyWith(fontSize: 14);
  static TextStyle value(HajnalStyle s) => s
      .text(TextRole.cardTitle)
      .copyWith(fontSize: 18, fontWeight: FontWeight.w700);
  static TextStyle timePrefix(HajnalStyle s) =>
      helperBold(s).copyWith(fontSize: 10);
  static TextStyle timeValue(HajnalStyle s) => value(s).copyWith(fontSize: 15);
  static TextStyle dayLabel(
    HajnalStyle s,
    Color color, {
    required bool summary,
  }) => helperBold(s).copyWith(color: color, fontSize: summary ? 9 : 11);
  static TextStyle selectedDay(HajnalStyle s) =>
      value(s).copyWith(fontSize: 17);
}
