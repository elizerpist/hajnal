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
  bool _rewardOpen = false;

  void _showPendingReward() {
    if (_rewardOpen) return;
    _rewardOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.controller.state?.rewardEarned != true ||
          widget.controller.state?.rewardShown == true) {
        _rewardOpen = false;
        return;
      }
      await _openReward(markShown: true);
      _rewardOpen = false;
    });
  }

  Future<void> _openReward({bool markShown = false}) async {
    if (widget.controller.state?.rewardEarned != true) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _RewardPage(
          asset: widget.controller.rewardAsset,
          onPresented: markShown
              ? () {
                  widget.controller.markRewardShown();
                }
              : null,
        ),
      ),
    );
  }

  Future<void> _askReset() async {
    final state = widget.controller.state;
    if (state == null || widget.controller.saving) return;
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Visszaállítod a pályát?',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Text(
                'A ${state.tiles.length} lerakott lapka visszakerül a készletedbe, ${state.cinema == null ? 'kertmozi nincs a pályán' : 'a kertmozi helye felszabadul'}. A már megszerzett képed megmarad.',
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Mégse'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Pálya visszaállítása'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (accepted == true && mounted) {
      await widget.controller.reset(state.revision);
    }
  }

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
        actions: [
          Tooltip(
            message: 'Pálya visszaállítása',
            child: TextButton.icon(
              onPressed: _askReset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ),
        ],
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
          if (state.rewardEarned && !state.rewardShown) _showPendingReward();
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
                        left: (c.column - controller.origin.column) * unit,
                        top: (c.row - controller.origin.row) * unit,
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
                                if (controller.visible(controller.lookout))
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
                                            decoration:
                                                WaterVisual.lookoutLabel(style),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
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
                                  if (controller.visible(
                                    Cell(tile.column, tile.row),
                                  ))
                                    at(
                                      Cell(tile.column, tile.row),
                                      WaterTileView(
                                        type: tile.type,
                                        turns: tile.turns,
                                      ),
                                    ),
                                if (state.cinema != null &&
                                    controller.visible(state.cinema!))
                                  at(
                                    state.cinema!,
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Positioned.fill(
                                          child: SvgPicture.asset(
                                            controller.cinemaAsset,
                                            fit: BoxFit.fill,
                                          ),
                                        ),
                                        Positioned(
                                          top: unit,
                                          left: unit * .04,
                                          child: DecoratedBox(
                                            decoration:
                                                WaterVisual.lookoutLabel(style),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                              child: Text(
                                                'Kertmozi',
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
                                for (final cell in targets.keys)
                                  if (cell != target &&
                                      controller.visible(cell))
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
                                if (target != null &&
                                    controller.visible(target))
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
                                            '${row + controller.origin.row + 1}. sor, ${col + controller.origin.column + 1}. oszlop, ${Cell(col + controller.origin.column, row + controller.origin.row) == controller.lookout
                                                ? 'kilátó'
                                                : state.tiles.any((t) => t.row == row + controller.origin.row && t.column == col + controller.origin.column)
                                                ? 'foglalt'
                                                : Cell(col + controller.origin.column, row + controller.origin.row) == state.cinema
                                                ? 'kertmozi'
                                                : Cell(col + controller.origin.column, row + controller.origin.row) == target
                                                ? 'előnézet'
                                                : targets.containsKey(Cell(col + controller.origin.column, row + controller.origin.row))
                                                ? (count > 0 ? 'választható útvég' : 'útvég, nincs lapka')
                                                : 'üres'}',
                                        onTap: selectCell(
                                          Cell(
                                            col + controller.origin.column,
                                            row + controller.origin.row,
                                          ),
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
                  const SizedBox(height: 10),
                  _CameraRow(controller: controller, cinema: state.cinema),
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
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: controller.saving || controller.incompatible
                            ? null
                            : controller.deploy,
                        icon: const Icon(Icons.movie_outlined),
                        label: Text(
                          state.cinema == null
                              ? 'Kertmozi lerakása'
                              : 'Kertmozi mutatása',
                        ),
                      ),
                      if (state.rewardEarned)
                        OutlinedButton(
                          onPressed: _openReward,
                          child: const Text('Rambópanda'),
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

class _CameraRow extends StatelessWidget {
  const _CameraRow({required this.controller, required this.cinema});
  final WaterController controller;
  final Cell? cinema;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final origin = controller.origin;
    Widget arrow(IconData icon, String label, int dx, int dy, bool enabled) =>
        IconButton.outlined(
          style: WaterVisual.cameraButton(style),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          tooltip: label,
          onPressed: enabled ? () => controller.move(dx, dy) : null,
          icon: Icon(icon),
        );
    final map = SizedBox(
      width: 44,
      height: 44,
      child: CustomPaint(
        painter: _MapPainter(
          origin,
          cinema,
          style.color('accent'),
          style.color('surface'),
        ),
      ),
    );
    final label = Text(
      '${origin.column + 1}–${origin.column + 7}. oszlop\n${origin.row + 1}–${origin.row + 7}. sor',
    );
    final arrows = [
      arrow(Icons.arrow_back, 'Nézet balra', -1, 0, origin.column > 0),
      arrow(Icons.arrow_upward, 'Nézet felfelé', 0, -1, origin.row > 0),
      arrow(Icons.arrow_downward, 'Nézet lefelé', 0, 1, origin.row < 7),
      arrow(Icons.arrow_forward, 'Nézet jobbra', 1, 0, origin.column < 7),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 270) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  map,
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: label,
                    ),
                  ),
                ],
              ),
              Wrap(children: arrows),
            ],
          );
        }
        return Row(
          children: [
            map,
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: label,
              ),
            ),
            ...arrows,
          ],
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.origin, this.cinema, this.accent, this.background);
  final Cell origin;
  final Cell? cinema;
  final Color accent, background;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 14;
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas.drawRect(
      Rect.fromLTWH(
        origin.column * unit,
        origin.row * unit,
        7 * unit,
        7 * unit,
      ),
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final cell in [const Cell(4, 6), ?cinema]) {
      canvas.drawCircle(
        Offset((cell.column + .5) * unit, (cell.row + .5) * unit),
        2,
        Paint()..color = accent,
      );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.origin != origin ||
      old.cinema != cinema ||
      old.accent != accent ||
      old.background != background;
}

class _RewardPage extends StatefulWidget {
  const _RewardPage({required this.asset, this.onPresented});
  final String asset;
  final VoidCallback? onPresented;
  @override
  State<_RewardPage> createState() => _RewardPageState();
}

class _RewardPageState extends State<_RewardPage> {
  bool presented = false;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            widget.asset,
            fit: BoxFit.cover,
            cacheWidth: (size.width * ratio).ceil(),
            cacheHeight: (size.height * ratio).ceil(),
            frameBuilder: (context, child, frame, _) {
              if (frame != null && !presented && widget.onPresented != null) {
                presented = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) widget.onPresented?.call();
                });
              }
              return child;
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Material(
                  color: WaterVisual.rewardBackdrop,
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Vissza',
                    color: WaterVisual.rewardIcon,
                    icon: const Icon(Icons.arrow_back),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
