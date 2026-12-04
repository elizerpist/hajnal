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
  const WaterTileView({
    super.key,
    required this.type,
    required this.turns,
    this.preview = false,
  });
  final TileType type;
  final int turns;
  final bool preview;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Opacity(
        opacity: WaterVisual.sandOpacity(preview),
        child: SvgPicture.asset('$_assets/sand_base.svg', fit: BoxFit.fill),
      ),
      Opacity(
        opacity: WaterVisual.roadOpacity(preview),
        child: RotatedBox(
          quarterTurns: turns,
          child: SvgPicture.asset('$_assets/${_roads[type]}', fit: BoxFit.fill),
        ),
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
  bool _dialogOpen = false;
  void _askAboutOldBoard() {
    if (_dialogOpen) return;
    _dialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !widget.controller.incompatible) {
        _dialogOpen = false;
        return;
      }
      final count = widget.controller.state!.tiles.length;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            'A korábbi próbatábládon $count útlapka van. Mind visszakerülhet a készletedbe, hogy a kilátóból építkezhess. Ekkor a régi elrendezés megszűnik.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Később'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Visszaveszem a lapkákat'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (accepted == true) {
        await widget.controller.reclaim();
        _dialogOpen = false;
        if (mounted && widget.controller.incompatible) setState(() {});
      } else {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final style = HajnalStyle.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Mérföldkövek'),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final state = controller.state;
          if (state == null) {
            if (controller.message == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(controller.message!),
                  TextButton(
                    onPressed: controller.refresh,
                    child: const Text('Újra'),
                  ),
                ],
              ),
            );
          }
          if (controller.incompatible) _askAboutOldBoard();
          final targets = controller.targets;
          final target = controller.target;
          final selected = controller.selected;
          final count = state.counts[selected] ?? 0;
          final anyPossible = !controller.fullyClosed;
          final hint =
              controller.message ??
              (controller.closes
                  ? 'Ezzel lezárod az utolsó útvéget.'
                  : !anyPossible && !controller.incompatible
                  ? 'A tábla összes útvége lezárult.'
                  : count == 0
                  ? (state.tiles.isEmpty
                        ? 'Kérj egy lapkát a kezdéshez.'
                        : 'Elfogyott ez a lapka. Kérj egy újat.')
                  : targets.isEmpty
                  ? 'Ehhez a lapkához nincs megfelelő útvég.'
                  : target != null
                  ? (controller.canRotate
                        ? 'Forgathatod, vagy lerakhatod a lapkát.'
                        : 'Lerakhatod a lapkát.')
                  : targets.length > 1
                  ? 'Válaszd ki, melyik ágon folytatod.'
                  : 'Válaszd ki az útvéget.');
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.maxWidth,
                          unit = side / controller.boardSize;
                      final radius = WaterVisual.border(side);
                      Widget at(Cell c, Widget child) => Positioned(
                        left: c.column * unit,
                        top: c.row * unit,
                        width: unit,
                        height: unit,
                        child: IgnorePointer(child: child),
                      );
                      VoidCallback selectCell(Cell cell) =>
                          () => controller.select(cell);
                      return ClipRRect(
                        borderRadius: radius,
                        child: GestureDetector(
                          key: const Key('water-board'),
                          excludeFromSemantics: true,
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) {
                            final p = details.localPosition;
                            if (radius
                                .toRRect(Offset.zero & Size.square(side))
                                .contains(p)) {
                              controller.selectAt(p.dx, p.dy, side);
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
                                at(
                                  controller.lookout,
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Positioned.fill(
                                        child: SvgPicture.asset(
                                          '$_assets/lookout_start.svg',
                                        ),
                                      ),
                                      Positioned(
                                        left: unit * 17 / 128,
                                        top: -unit * 4 / 128,
                                        width: unit * 72 / 128,
                                        height: unit * 72 / 128,
                                        child: SvgPicture.asset(
                                          '$_assets/panda.svg',
                                        ),
                                      ),
                                      Positioned(
                                        top: unit,
                                        left: unit * .12,
                                        child: DecoratedBox(
                                          decoration: WaterVisual.lookoutLabel(
                                            style,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                            ),
                                            child: Text(
                                              'Kilátó',
                                              style: WaterVisual.lookoutText(
                                                style,
                                                unit,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final tile in state.tiles)
                                  at(
                                    Cell(tile.column, tile.row),
                                    WaterTileView(
                                      type: tile.type,
                                      turns: tile.turns,
                                    ),
                                  ),
                                for (final cell in targets.keys)
                                  if (cell != target)
                                    at(
                                      cell,
                                      Center(
                                        child: DecoratedBox(
                                          decoration: WaterVisual.targetMarker(
                                            style,
                                          ),
                                          child: Icon(
                                            Icons.add,
                                            size: unit * .38,
                                            color: style.color('accent'),
                                          ),
                                        ),
                                      ),
                                    ),
                                if (target != null)
                                  at(
                                    target,
                                    Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        DecoratedBox(
                                          decoration: WaterVisual.previewFill(
                                            style,
                                          ),
                                        ),
                                        WaterTileView(
                                          type: selected,
                                          turns: controller.turns,
                                          preview: true,
                                        ),
                                        CustomPaint(
                                          painter: WaterPreviewBorder(
                                            style.color('accent'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                for (
                                  var row = 0;
                                  row < controller.boardSize;
                                  row++
                                )
                                  for (
                                    var col = 0;
                                    col < controller.boardSize;
                                    col++
                                  )
                                    Positioned(
                                      left: col * unit,
                                      top: row * unit,
                                      width: unit,
                                      height: unit,
                                      child: Semantics(
                                        container: true,
                                        button: true,
                                        label:
                                            '${row + 1}. sor, ${col + 1}. oszlop, ${Cell(col, row) == controller.lookout
                                                ? 'kilátó'
                                                : state.tiles.any((t) => t.row == row && t.column == col)
                                                ? 'foglalt'
                                                : Cell(col, row) == target
                                                ? 'előnézet'
                                                : targets.containsKey(Cell(col, row))
                                                ? (count > 0 ? 'választható útvég' : 'útvég, nincs lapka')
                                                : 'üres'}',
                                        onTap: selectCell(Cell(col, row)),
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
                  Text(hint, style: style.text(TextRole.helper)),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        flex: 7,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Text(
                                'Készlet',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${state.counts.values.fold(0, (a, b) => a + b)} lapka',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          onPressed:
                              controller.saving || controller.incompatible
                              ? null
                              : () => controller.add(),
                          child: const FittedBox(child: Text('+1 lapka')),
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
                              onPressed:
                                  controller.saving || controller.incompatible
                                  ? null
                                  : () => controller.selectType(type),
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
                                      turns: type == selected
                                          ? controller.turns
                                          : 0,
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
                        flex: 2,
                        child: OutlinedButton.icon(
                          onPressed: controller.canRotate
                              ? controller.rotate
                              : null,
                          icon: const Icon(Icons.rotate_left),
                          label: const FittedBox(child: Text('Forgatás')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: FilledButton(
                          onPressed: controller.canPlace
                              ? controller.confirm
                              : null,
                          child: const FittedBox(
                            child: Text('Lerakom a lapkát'),
                          ),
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
