import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'domain/style_roles.dart';
import 'hajnal_theme.dart';

/// History's illustration-specific treatments, shared by its renderers.
abstract final class HistoryVisual {
  static const heroHeight = 320.0;
  static const infoTop = 151.0;
  static const cardRadius = 25.0;
  static const readerShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(cardRadius)),
  );
  static const nodeSize = 40.0;
  static const eventTarget = 48.0;
  static const eventMinimumHeight = 64.0;
  static const eventGlyphSize = 23.0;
  static const metricIconSize = 32.0;
  static const metricGlyphSize = 21.0;
  static const eventLineLeft = (eventTarget - 2) / 2;
  static final metricIconShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
  );
  static const eventRadius = 17.0;
  static final infoCorner = BorderRadius.circular(cardRadius);
  static final eventCorner = BorderRadius.circular(eventRadius);
  static final switchCorner = BorderRadius.circular(22);
  static final calendarCorner = BorderRadius.circular(10);
  static const white = Colors.white;
  static TextStyle caption(HajnalStyle style) =>
      style.text(TextRole.helper).copyWith(fontSize: 10);
  static TextStyle heading(HajnalStyle style) =>
      caption(style).copyWith(fontWeight: FontWeight.w800);
  static TextStyle eventTitle(HajnalStyle style) =>
      style.text(TextRole.cardTitle).copyWith(fontSize: 14);
  static TextStyle eventDetail(HajnalStyle style) =>
      style.text(TextRole.helper).copyWith(fontSize: 11);
  static TextStyle heroTitle(HajnalStyle style) =>
      style.text(TextRole.title1).copyWith(fontSize: 32, letterSpacing: -1.6);
  static TextStyle periodDays(HajnalStyle style) => style
      .text(TextRole.cardTitle)
      .copyWith(fontSize: 21, fontWeight: FontWeight.w800);
  static TextStyle monthTitle(HajnalStyle style) =>
      style.text(TextRole.cardTitle);
  static TextStyle dayTitle(HajnalStyle style) => eventTitle(style);
  static TextStyle dayNumber(HajnalStyle style) => periodDays(style);
  static TextStyle indexLabel(
    HajnalStyle style,
    bool selected, {
    bool enabled = true,
  }) => caption(style).copyWith(
    color: style
        .color(selected ? 'accent' : 'secondary')
        .withValues(alpha: enabled ? 1 : .35),
    fontWeight: selected ? FontWeight.w800 : FontWeight.normal,
  );
  static BoxDecoration indexDot(
    HajnalStyle style, {
    required bool selected,
    required bool enabled,
  }) => BoxDecoration(
    shape: BoxShape.circle,
    color: style
        .color('accent')
        .withValues(
          alpha: selected
              ? 1
              : enabled
              ? .5
              : .18,
        ),
  );
  static BoxDecoration monthBand(HajnalStyle style) => BoxDecoration(
    color: style.color('accent').withValues(alpha: .12),
    borderRadius: eventCorner,
    border: Border.all(color: style.color('border')),
  );
  static double spineWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360 ? 42 : 54;
  static double monthIndexWidth(BuildContext context) => 36;

  static double _textHeight(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(1.0, width));
    final result = painter.height;
    painter.dispose();
    return result;
  }

  static double infoTopFor(BuildContext context) {
    final media = MediaQuery.of(context);
    final style = HajnalStyle.of(context);
    final available = math.max(
      1.0,
      media.size.width - 122 - style.spacing('touch'),
    );
    final copyHeight =
        _textHeight(context, 'Történetem', heroTitle(style), available) +
        _textHeight(
          context,
          'Fejezeteim és emlékeim',
          style.text(TextRole.helper),
          available,
        );
    return math.max(infoTop, media.padding.top + 20 + math.max(50, copyHeight));
  }

  static double cardMaxHeight(
    BuildContext context,
    double top,
    int eventCount,
  ) {
    final size = MediaQuery.sizeOf(context);
    final available = size.height - top - MediaQuery.paddingOf(context).bottom;
    return math.max(0, math.min(available * .4, available - 88));
  }

  static const mutedNode = Color(0xffe6e6e6);
  static const mutedIcon = Color(0xff5f5f5f);
  static const node = Color(0xffece5fc);
  static const noteNode = Color(0xffffe6ec);
  static const noteIcon = Color(0xffb52b52);
  static const deletionIcon = Color(0xff914357);
  static const meetingNode = Color(0xfffff0d9);
  static const meetingIcon = Color(0xffd7971b);
  static const sponsorNode = Color(0xffdff2e8);
  static const sponsorIcon = Color(0xff287b5a);
  static const reflectionNode = Color(0xffe9e9ff);
  static const reflectionIcon = Color(0xff5250a4);
  static const heroFade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.black, Colors.black, Colors.transparent],
    stops: [0, .48, 1],
  );
  static const grayscale = ColorFilter.matrix([
    .2126,
    .7152,
    .0722,
    0,
    0,
    .2126,
    .7152,
    .0722,
    0,
    0,
    .2126,
    .7152,
    .0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
}
