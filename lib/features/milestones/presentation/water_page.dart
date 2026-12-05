import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'reward_page.dart';
import 'water_board_view.dart';
import 'water_tile_view.dart';

const _names = {
  TileType.straight: 'Egyenes',
  TileType.curve: 'Kanyar',
  TileType.tee: 'Elágazás',
};

class WaterPage extends StatefulWidget {
  const WaterPage({super.key, required this.controller});
  final WaterController controller;
  @override
  State<WaterPage> createState() => _WaterPageState();
}

class _WaterPageState extends State<WaterPage> {
  bool _dialogOpen = false;
  bool _rewardOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(
      const AssetImage(
        'assets/artwork/milestones/rewards/rambo_panda_preview.webp',
      ),
      context,
    );
  }

  Future<void> _openReward({bool fromCinema = false}) async {
    if (_rewardOpen ||
        widget.controller.state?.rewardEarned != true ||
        (fromCinema && !widget.controller.canOpenCinema)) {
      return;
    }
    _rewardOpen = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RewardPage(
            asset: widget.controller.rewardAsset,
            onPresented: widget.controller.markRewardShown,
          ),
        ),
      );
    } finally {
      _rewardOpen = false;
    }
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
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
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
          final targets = controller.targets;
          final target = controller.target;
          final selected = controller.selected;
          final count = state.counts[selected] ?? 0;
          final anyPossible = !controller.fullyClosed;
          final hint =
              controller.message ??
              (controller.previewReachesCinema
                  ? 'Még 1 lapka kell a kertmozihoz.'
                  : controller.closes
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final title = Text(
                        'Víztábla  14 × 14',
                        style: Theme.of(context).textTheme.titleMedium,
                      );
                      final camera = OutlinedButton.icon(
                        onPressed: controller.togglePerspective,
                        icon: const Icon(Icons.layers_outlined),
                        label: Text(
                          'Nézet · ${state.perspective ? '3D' : '2D'}',
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                      );
                      if (constraints.maxWidth < 300 ||
                          MediaQuery.textScalerOf(context).scale(16) > 20) {
                        return Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [title, camera],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: title),
                          camera,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 2),
                  WaterBoardView(
                    controller: controller,
                    onOpenCinema: () => _openReward(fromCinema: true),
                  ),
                  const SizedBox(height: 10),
                  _CameraRow(
                    controller: controller,
                    cinema: state.cinema,
                    cinemaSize: state.cinemaSize,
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
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: state.cinema != null || controller.saving
                            ? null
                            : controller.toggleCinemaSize,
                        icon: const Icon(Icons.grid_view),
                        label: Text(
                          'Méret · ${controller.cinemaSize}×${controller.cinemaSize}',
                        ),
                      ),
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
                          onPressed: () => _openReward(),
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
  const _CameraRow({
    required this.controller,
    required this.cinema,
    required this.cinemaSize,
  });
  final WaterController controller;
  final Cell? cinema;
  final int cinemaSize;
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
          cinemaSize,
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
  _MapPainter(
    this.origin,
    this.cinema,
    this.cinemaSize,
    this.accent,
    this.background,
  );
  final Cell origin;
  final Cell? cinema;
  final int cinemaSize;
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
    if (cinema != null) {
      canvas.drawRect(
        Rect.fromLTWH(
          cinema!.column * unit,
          cinema!.row * unit,
          cinemaSize * unit,
          cinemaSize * unit,
        ),
        Paint()..color = accent,
      );
    }
    for (final cell in [const Cell(4, 6)]) {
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
      old.cinemaSize != cinemaSize ||
      old.accent != accent ||
      old.background != background;
}
