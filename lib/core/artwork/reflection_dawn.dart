import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/reflection_visual.dart';
import 'artwork_catalog.dart';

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
        practice ? reflectionPracticeDawnArtwork : reflectionMoodDawnArtwork,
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
  ) => palette.role(id) ?? color;
  @override
  bool operator ==(Object other) =>
      other is ReflectionDawnColorMapper && palette == other.palette;
  @override
  int get hashCode => palette.hashCode;
}
