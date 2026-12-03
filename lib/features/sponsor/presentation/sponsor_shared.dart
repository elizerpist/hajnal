import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/artwork/artwork_catalog.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/sponsor_visual.dart';
import '../../../core/theme/meeting_visual.dart';
import '../application/contact_actions.dart';
import '../application/sponsor_controller.dart';

class SponsorHeroScaffold extends StatelessWidget {
  const SponsorHeroScaffold({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.fill = false,
    this.backRight = false,
  });
  final String title;
  final Widget child;
  final Widget? trailing;
  final bool fill;
  final bool backRight;
  @override
  Widget build(BuildContext context) {
    final s = HajnalStyle.of(context);
    return Scaffold(
      backgroundColor: s.color('background'),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 287,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(sponsorArtwork, fit: BoxFit.cover),
                  DecoratedBox(decoration: MeetingVisual.heroFade(s)),
                ],
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) => ListView(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  SizedBox(
                    height: 154,
                    child: Stack(
                      children: [
                        Positioned(
                          left: backRight ? null : -14,
                          right: backRight ? 0 : null,
                          top: 0,
                          child: backRight
                              ? Material(
                                  color: s.color('surface'),
                                  shape: const CircleBorder(),
                                  child: BackButton(color: s.color('accent')),
                                )
                              : BackButton(color: s.color('primary')),
                        ),
                        Positioned(
                          left: 8,
                          top: 50,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: s.text(TextRole.title1)),
                              Text(
                                'Együtt könnyebb.',
                                style: s.text(TextRole.cardSubtitle),
                              ),
                            ],
                          ),
                        ),
                        if (trailing != null)
                          Positioned(right: 0, top: 4, child: trailing!),
                      ],
                    ),
                  ),
                  if (fill)
                    SizedBox(
                      height: math.max(480, constraints.maxHeight - 178),
                      child: child,
                    )
                  else
                    child,
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SponsorProfileRow extends StatelessWidget {
  const SponsorProfileRow({
    super.key,
    required this.controller,
    required this.onTap,
    this.compact = false,
  });
  final SponsorController controller;
  final VoidCallback onTap;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final p = controller.profile;
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: SponsorVisual.avatar,
            child: Image.asset(
              sponsorAvatar,
              width: compact ? 62 : 73,
              height: compact ? 62 : 73,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p?.name.isNotEmpty == true ? p!.name : 'Szponzor hozzáadása',
                  style: SponsorVisual.profile(
                    HajnalStyle.of(context),
                    compact: compact,
                  ),
                ),
                if (!compact && p?.name.isNotEmpty == true)
                  Text(
                    'Szponzorom',
                    style: HajnalStyle.of(context).text(TextRole.cardSubtitle),
                  ),
                Text(
                  p?.sinceLocalDate == null
                      ? 'Szponzorom'
                      : '${DateFormat.yMMMMd('hu').format(p!.sinceLocalDate!)} óta',
                  style: HajnalStyle.of(context).text(TextRole.cardSubtitle),
                ),
              ],
            ),
          ),
          if (!compact) const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class SponsorQuickAction extends StatelessWidget {
  const SponsorQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = HajnalStyle.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: SponsorVisual.quickActionColor(s),
        borderRadius: SponsorVisual.quickAction,
        child: InkWell(
          borderRadius: SponsorVisual.quickAction,
          onTap: onTap,
          child: SizedBox(
            height: 82,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: s.color('accent'), size: 23),
                const SizedBox(height: 5),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: SponsorVisual.helperBold(s),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> sponsorContactAction(
  BuildContext context,
  Future<ContactActionResult> action,
) async {
  ContactActionResult result;
  try {
    result = await action;
  } catch (_) {
    result = ContactActionResult.unavailable;
  }
  if (!context.mounted || result == ContactActionResult.opened) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        result == ContactActionResult.missingNumber
            ? 'Nincs megadva telefonszám.'
            : 'Nem található megfelelő alkalmazás.',
      ),
    ),
  );
}
