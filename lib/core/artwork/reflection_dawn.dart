import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/reflection_visual.dart';
import '../theme/hajnal_theme.dart';
import 'artwork_catalog.dart';

/// Decorative voice motif; playback progress remains owned by the voice panel.
class ReflectionVoiceWave extends StatelessWidget {
  const ReflectionVoiceWave({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox(
        height: 18,
        child: SvgPicture.asset(
          reflectionVoiceWaveArtwork,
          colorMapper: ReflectionDawnColorMapper(
            ReflectionVisual.dawnFor(HajnalStyle.of(context)),
          ),
          fit: BoxFit.fill,
        ),
      ),
    ),
  );
}

/// The loader cache keys include the immutable palette; no per-frame SVG work.
class ReflectionDawn extends StatelessWidget {
  const ReflectionDawn({
    super.key,
    required this.practice,
    this.palette = ReflectionVisual.dawnPalette,
  });
  final bool practice;
  final ReflectionDawnPalette palette;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SvgPicture.asset(
        reflectionSharedDawnArtwork,
        colorMapper: ReflectionDawnColorMapper(palette),
        fit: BoxFit.fill,
      ),
    ),
  );
}

@immutable
class ReflectionDawnColorMapper extends ColorMapper {
  const ReflectionDawnColorMapper(this.palette);
  final ReflectionDawnPalette palette;
  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    final replacement = palette.role(id);
    return replacement == null
        ? color
        : color.a == 1
        ? replacement
        : replacement.withValues(alpha: color.a * replacement.a);
  }

  @override
  bool operator ==(Object other) =>
      other is ReflectionDawnColorMapper && palette == other.palette;
  @override
  int get hashCode => palette.hashCode;
}
