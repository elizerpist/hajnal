import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/hajnal_theme.dart';
import '../theme/survival_visual.dart';
import 'artwork_catalog.dart';
import 'role_svg_loader.dart';

export 'artwork_catalog.dart' show survivalV2Artworks;

class SurvivalArtwork extends StatelessWidget {
  const SurvivalArtwork({super.key, required this.stage, this.palette})
    : assert(stage >= 0 && stage < 4);

  final int stage;
  final SurvivalArtworkPalette? palette;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SvgPicture(
        SvgRoleAssetLoader(
          survivalV2Artworks[stage],
          colorMapper: SurvivalArtworkColorMapper(
            palette ?? SurvivalVisual.paletteFor(HajnalStyle.of(context)),
          ),
        ),
        fit: BoxFit.fill,
      ),
    ),
  );
}

/// Retains the full-width lake motif when the shared editor crops its bottom.
class SurvivalWritingArtwork extends StatelessWidget {
  const SurvivalWritingArtwork({super.key, this.palette});
  final SurvivalArtworkPalette? palette;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.white, Colors.white],
        stops: [0, .22, 1],
      ).createShader(bounds),
      child: LayoutBuilder(
        builder: (context, constraints) => OverflowBox(
          alignment: Alignment.bottomCenter,
          minWidth: constraints.maxWidth,
          maxWidth: constraints.maxWidth,
          minHeight: constraints.maxWidth * 884 / 412,
          maxHeight: constraints.maxWidth * 884 / 412,
          child: SurvivalArtwork(stage: 2, palette: palette),
        ),
      ),
    ),
  );
}

@immutable
class SurvivalArtworkColorMapper extends ColorMapper {
  const SurvivalArtworkColorMapper(this.palette);
  final SurvivalArtworkPalette palette;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (id == null || !id.startsWith(SvgRoleAssetLoader.rolePrefix)) {
      return color;
    }
    final role = id.substring(
      SvgRoleAssetLoader.rolePrefix.length,
      id.lastIndexOf('-'),
    );
    final replacement = palette.role(role);
    return replacement.withValues(alpha: color.a * replacement.a);
  }

  @override
  bool operator ==(Object other) =>
      other is SurvivalArtworkColorMapper && palette == other.palette;
  @override
  int get hashCode => palette.hashCode;
}
