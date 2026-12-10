import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import 'map_artwork_theme.dart';

const _assets = 'assets/artwork/milestones/sea';
const _roads = {
  TileType.straight: 'road_straight.svg',
  TileType.curve: 'road_curve.svg',
  TileType.tee: 'road_tee.svg',
};

class WaterTileView extends StatelessWidget {
  const WaterTileView({
    super.key,
    required this.type,
    required this.turns,
    this.preview = false,
    this.theme = MapArtworkTheme.classic,
  });
  final TileType type;
  final int turns;
  final bool preview;
  final MapArtworkTheme theme;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Opacity(
        opacity: WaterVisual.sandOpacity(preview),
        child: SvgPicture.asset(
          theme.asset('$_assets/sand_base.svg'),
          fit: BoxFit.fill,
        ),
      ),
      Opacity(
        opacity: WaterVisual.roadOpacity(preview),
        child: RotatedBox(
          quarterTurns: turns,
          child: SvgPicture.asset(
            theme.asset('$_assets/${_roads[type]}'),
            fit: BoxFit.fill,
          ),
        ),
      ),
    ],
  );
}
