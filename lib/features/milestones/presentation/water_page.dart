import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';

const _assets = 'assets/artwork/milestones/sea';
const _names = {
  TileType.straight: 'Egyenes',
  TileType.curve: 'Kanyar',
  TileType.tee: 'Elágazás',
};
const _roads = {
  TileType.straight: 'road_straight.svg',
  TileType.curve: 'road_curve.svg',
  TileType.tee: 'road_tee.svg',
};

class WaterTileView extends StatelessWidget {
  const WaterTileView({super.key, required this.type, required this.turns});
  final TileType type;
  final int turns;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      SvgPicture.asset('$_assets/sand_base.svg', fit: BoxFit.fill),
      RotatedBox(
        quarterTurns: turns,
        child: SvgPicture.asset('$_assets/${_roads[type]}', fit: BoxFit.fill),
      ),
    ],
  );
}

class WaterPage extends StatefulWidget {
  const WaterPage({super.key, required this.controller});
  final WaterController controller;
  @override
  State<WaterPage> createState() => _WaterPageState();
}

class _WaterPageState extends State<WaterPage> {
  TileType selected = TileType.straight;
  int turns = 0;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Mérföldkövek'),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final state = widget.controller.state;
          if (state == null) {
            if (widget.controller.message == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.controller.message!),
                  TextButton(
                    onPressed: widget.controller.refresh,
                    child: const Text('Újra'),
                  ),
                ],
              ),
            );
          }
          final count = state.counts[selected] ?? 0;
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.maxWidth;
                      final n = widget.controller.boardSize;
                      final radius = WaterVisual.border(side);
                      return ClipRRect(
                        borderRadius: radius,
                        child: GestureDetector(
                          key: const Key('water-board'),
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) {
                            final p = details.localPosition;
                            if (radius
                                .toRRect(Offset.zero & Size.square(side))
                                .contains(p)) {
                              widget.controller.tap(
                                p.dx,
                                p.dy,
                                side,
                                selected,
                                turns,
                              );
                            }
                          },
                          child: SizedBox.square(
                            dimension: side,
                            child: Stack(
                              children: [
                                const Positioned.fill(
                                  child: DecoratedBox(
                                    decoration: WaterVisual.background,
                                  ),
                                ),
                                const Positioned.fill(
                                  child: CustomPaint(painter: WaterWaves()),
                                ),
                                for (final tile in state.tiles)
                                  Positioned(
                                    left: tile.column * side / n,
                                    top: tile.row * side / n,
                                    width:
                                        (tile.column + 1) * side / n -
                                        tile.column * side / n,
                                    height:
                                        (tile.row + 1) * side / n -
                                        tile.row * side / n,
                                    child: IgnorePointer(
                                      child: WaterTileView(
                                        type: tile.type,
                                        turns: tile.turns,
                                      ),
                                    ),
                                  ),
                                for (var row = 0; row < n; row++)
                                  for (var col = 0; col < n; col++)
                                    Positioned(
                                      left: col * side / n,
                                      top: row * side / n,
                                      width:
                                          (col + 1) * side / n - col * side / n,
                                      height:
                                          (row + 1) * side / n - row * side / n,
                                      child: Semantics(
                                        label:
                                            '${row + 1}. sor, ${col + 1}. oszlop, ${state.tiles.any((t) => t.row == row && t.column == col) ? 'foglalt' : 'üres'}',
                                        button: true,
                                        onTap: () => widget.controller.place(
                                          col,
                                          row,
                                          selected,
                                          turns,
                                        ),
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Text(
                    widget.controller.message ??
                        (count == 0
                            ? 'Kérj egy lapkát a kezdéshez.'
                            : 'Koppints egy üres mezőre.'),
                    style: style.text(TextRole.helper),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Készlet',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerRight,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${state.counts.values.fold(0, (a, b) => a + b)} lapka',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final type in TileType.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: OutlinedButton(
                              onPressed: () => setState(() {
                                if (selected != type) turns = 0;
                                selected = type;
                              }),
                              style: WaterVisual.tileButton(
                                style,
                                type == selected,
                              ),
                              child: Column(
                                children: [
                                  SizedBox.square(
                                    dimension: 42,
                                    child: WaterTileView(
                                      type: type,
                                      turns: type == selected ? turns : 0,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  FittedBox(
                                    child: Text(
                                      '${_names[type]} ×${state.counts[type] ?? 0}',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: count == 0
                              ? null
                              : () => setState(() => turns = (turns + 1) % 4),
                          icon: const Icon(Icons.rotate_right),
                          label: const Text('Forgatás'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => widget.controller.add(selected),
                          child: const Text('+1 lapka'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
