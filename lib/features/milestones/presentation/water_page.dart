import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import '../domain/water_view_data.dart' show StationState;
import 'forest_catalog.dart';
import 'reward_page.dart';
import 'water_board_view.dart';
import 'water_tile_view.dart';

const _names = {
  TileType.straight: 'Egyenes',
  TileType.curve: 'Kanyar',
  TileType.tee: 'Elágazás',
};

const _forestExamples = {
  TileType.straight: 'straight_meadow',
  TileType.curve: 'curve_meadow',
  TileType.tee: 'tee_glade',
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
  late final Future<ForestCatalog> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = ForestCatalog.load();
  }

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

  Future<void> _openStation(String key, {bool fromBoard = true}) async {
    final controller = widget.controller;
    if (_rewardOpen || (fromBoard && !controller.canOpenStation(key))) return;
    _rewardOpen = true;
    try {
      final catalog = await _catalog;
      final card = catalog.stationCards[key] as Map<String, dynamic>?;
      if (!mounted || card == null) return;
      if (fromBoard && !controller.canOpenStation(key)) return;
      final rewardKey = card['rewardKey'] as String?;
      if (!fromBoard &&
          (rewardKey == null ||
              controller.state?.earnedRewards.contains(rewardKey) != true)) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RewardPage(
            asset: card['fullArt'] as String,
            title: key == 'holdsteg' ? 'A nagy fogás' : card['label'] as String,
            isSvg: card['mediaType'] == 'svg',
            onPresented: rewardKey == null
                ? null
                : () => unawaited(controller.markNamedRewardShown(rewardKey)),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A képet most nem sikerült megnyitni.')),
        );
      }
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
                'A ${state.tiles.length} lerakott lapka visszakerül a készletedbe, az állomások helye felszabadul. A már megszerzett képek megmaradnak.',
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
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Lapkák'),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Basic')),
                          ButtonSegment(value: true, label: Text('Extended')),
                        ],
                        selected: {state.extended},
                        showSelectedIcon: false,
                        onSelectionChanged: controller.saving
                            ? null
                            : (selected) {
                                if (selected.single != state.extended) {
                                  controller.toggleTileEngine();
                                }
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  WaterBoardView(
                    controller: controller,
                    onOpenCinema: () => _openStation('garden_cinema'),
                    onOpenStation: _openStation,
                  ),
                  const SizedBox(height: 10),
                  _CameraRow(
                    controller: controller,
                    stations: state.stations.values.toList(),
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
                                    child: state.extended
                                        ? FutureBuilder<ForestCatalog>(
                                            future: _catalog,
                                            builder: (context, snapshot) {
                                              final id = type == selected
                                                  ? controller
                                                            .previewChoice
                                                            ?.variantId ??
                                                        _forestExamples[type]!
                                                  : _forestExamples[type]!;
                                              final art =
                                                  snapshot.data?.artworks[id];
                                              return art == null
                                                  ? const SizedBox.shrink()
                                                  : RotatedBox(
                                                      quarterTurns:
                                                          type == selected
                                                          ? controller.turns
                                                          : 0,
                                                      child: Image.asset(
                                                        art.preview,
                                                      ),
                                                    );
                                            },
                                          )
                                        : WaterTileView(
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
                  for (final (key, name) in [
                    ('garden_cinema', 'Kertmozi'),
                    ('holdsteg', 'Holdstég'),
                  ]) ...[
                    _StationRow(
                      name: name,
                      size: controller.stationSize(key),
                      deployed: state.stations.containsKey(key),
                      enabled: !controller.saving && !controller.incompatible,
                      onToggle: () => controller.toggleStationSize(key),
                      onDeploy: () => controller.deployStation(key),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (state.earnedRewards.contains('rambo_panda'))
                        OutlinedButton(
                          onPressed: () =>
                              _openStation('garden_cinema', fromBoard: false),
                          child: const Text('Rambópanda'),
                        ),
                      if (state.earnedRewards.contains('holdsteg_nagy_fogas'))
                        OutlinedButton(
                          onPressed: () =>
                              _openStation('holdsteg', fromBoard: false),
                          child: const Text('A nagy fogás'),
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

class _StationRow extends StatelessWidget {
  const _StationRow({
    required this.name,
    required this.size,
    required this.deployed,
    required this.enabled,
    required this.onToggle,
    required this.onDeploy,
  });
  final String name;
  final int size;
  final bool deployed, enabled;
  final VoidCallback onToggle, onDeploy;

  @override
  Widget build(BuildContext context) {
    final sizeEnabled = enabled && !deployed;
    final sizeButton = Semantics(
      label: '$name méret · $size×$size',
      button: true,
      enabled: sizeEnabled,
      onTap: sizeEnabled ? onToggle : null,
      excludeSemantics: true,
      child: OutlinedButton(
        onPressed: sizeEnabled ? onToggle : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: FittedBox(child: Text('Méret · $size×$size')),
      ),
    );
    final action = OutlinedButton(
      onPressed: enabled ? onDeploy : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      child: FittedBox(
        child: Text('$name ${deployed ? 'mutatása' : 'lerakása'}'),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(16) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              Row(
                children: [
                  Expanded(child: sizeButton),
                  const SizedBox(width: 8),
                  Expanded(child: action),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            SizedBox(
              width: 84,
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: sizeButton),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: action),
          ],
        );
      },
    );
  }
}

class _CameraRow extends StatelessWidget {
  const _CameraRow({required this.controller, required this.stations});
  final WaterController controller;
  final List<StationState> stations;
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
          stations,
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
  _MapPainter(this.origin, this.stations, this.accent, this.background);
  final Cell origin;
  final List<StationState> stations;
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
    for (final station in stations) {
      canvas.drawRect(
        Rect.fromLTWH(
          station.anchor.column * unit,
          station.anchor.row * unit,
          station.size * unit,
          station.size * unit,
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
      old.stations != stations ||
      old.accent != accent ||
      old.background != background;
}
