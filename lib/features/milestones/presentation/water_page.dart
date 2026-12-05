import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../../../core/theme/domain/style_roles.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_camera.dart';
import 'board_frame.dart';
import 'board_projection.dart';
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
  bool _fullscreen = false;
  String? _panel;
  late final Future<ForestCatalog> _catalog;
  ForestCatalog? _preparedCatalog;

  @override
  void initState() {
    super.initState();
    _catalog = ForestCatalog.load();
    widget.controller.addListener(_syncPanel);
  }

  void _syncPanel() {
    final controller = widget.controller;
    final next =
        controller.placedSelection != null ||
            (_panel == 'road' && controller.target == null)
        ? null
        : _panel;
    if (mounted && next != _panel) setState(() => _panel = next);
  }

  @override
  void didUpdateWidget(covariant WaterPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncPanel);
      widget.controller.addListener(_syncPanel);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncPanel);
    super.dispose();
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
            title: card['label'] as String,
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
            'A korábbi próbatábládon $count útlapka van. A lapkák visszakerülnek a készletedbe, a helyszínek lekerülnek a pályáról. A megszerzett képek megmaradnak.',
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

  void _back() {
    if (widget.controller.placedSelection != null) {
      widget.controller.closeSelection();
    } else if (_panel != null) {
      setState(() => _panel = null);
    } else if (_fullscreen) {
      setState(() => _fullscreen = false);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _toggleFullscreen() => setState(() => _fullscreen = !_fullscreen);

  Future<void> _chooseStation(String key) async {
    final controller = widget.controller;
    if (controller.state?.stations.containsKey(key) == true) {
      setState(() => _panel = null);
      await controller.deployStation(key);
      return;
    }
    controller.closeSelection();
    setState(() => _panel = _panel == key ? null : key);
  }

  Widget _sizeButtons(String key) => Row(
    children: [
      for (final size in [1, 2])
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () async {
                await widget.controller.deployStation(key, requestedSize: size);
                if (mounted &&
                    widget.controller.state?.stations.containsKey(key) ==
                        true) {
                  setState(() => _panel = null);
                }
              },
              child: FittedBox(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      size == 1 ? Icons.crop_square : Icons.grid_view,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    Text('$size×$size'),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _fullscreenBoard(BuildContext context, WaterState state) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final compactSide = (width - 32).clamp(1.0, height - 32);
        final railHeight =
            (height -
                    MediaQuery.paddingOf(context).top -
                    MediaQuery.paddingOf(context).bottom -
                    128)
                .clamp(0.0, 240.0);
        final origin = controller.origin;
        final projection = state.perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final inset = MediaQuery.paddingOf(context);
        final panelIndex = controller.stationNames.keys.toList().indexOf(
          _panel ?? '',
        );
        final panelHeight = (MediaQuery.textScalerOf(context).scale(24) + 72)
            .clamp(100.0, height - inset.top - inset.bottom);
        final panelWidth = (MediaQuery.textScalerOf(context).scale(108) + 16)
            .clamp(
              204.0,
              (width - inset.left - inset.right - 74).clamp(204.0, width),
            );
        final panelTop =
            (inset.top + 66 + (panelIndex < 0 ? 0 : panelIndex * 54)).clamp(
              inset.top + 66,
              (height - inset.bottom - panelHeight).clamp(
                inset.top + 66,
                height,
              ),
            );
        final frame = BoardFrame.capture(
          controller,
          compactSide,
          camera: BoardCamera(
            viewport: Offset.zero & Size(width, height),
            calibrationSide: compactSide,
            worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
            viewportFocus: Offset(width / 2, height * .425),
            projection: projection,
            occlusions: [
              Rect.fromLTWH(
                inset.left + 8,
                inset.top + 4,
                (width - inset.left - inset.right - 16).clamp(0, width),
                48,
              ),
              Rect.fromLTWH(
                width - inset.right - 62,
                inset.top + 64,
                54,
                railHeight,
              ),
              Rect.fromLTWH(
                inset.left + 8,
                height - inset.bottom - (width < 360 ? 208 : 152),
                144,
                144,
              ),
              Rect.fromLTWH(
                width - inset.right - 200,
                height - inset.bottom - 56,
                192,
                48,
              ),
              if (_panel == 'road' || controller.placedSelection != null)
                Rect.fromLTWH(
                  width - inset.right - 250,
                  height - inset.bottom - 104,
                  242,
                  48,
                ),
              if (_panel != null && _panel != 'road')
                Rect.fromLTWH(
                  width - inset.right - 66 - panelWidth,
                  panelTop,
                  panelWidth,
                  panelHeight,
                ),
            ],
          ),
        );
        Widget icon(IconData value, String label, VoidCallback? action) =>
            IconButton(
              tooltip: label,
              style: WaterVisual.cameraButton(HajnalStyle.of(context)),
              onPressed: action,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(value),
            );
        final stationNames = controller.stationNames;
        final stationIcons = <String, String>{
          'lookout': 'lookout_1x1',
          'garden_cinema': '',
          'holdsteg': 'holdsteg_1x1',
          'fenyszovo': 'fenyszovo_1x1',
        };
        return Stack(
          children: [
            Positioned.fill(
              child: WaterBoardView(
                controller: controller,
                onOpenCinema: () => _openStation('garden_cinema'),
                onOpenStation: _openStation,
                onTargetSelected: () => setState(() => _panel = 'road'),
                preparedCatalog: _preparedCatalog,
                onCatalogReady: (catalog) => _preparedCatalog = catalog,
                fullscreen: true,
                calibrationSide: compactSide,
                frame: frame,
              ),
            ),
            Positioned(
              top: inset.top + 4,
              left: inset.left + 8,
              right: inset.right + 8,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: (width - inset.left - inset.right - 16).clamp(
                      0,
                      width,
                    ),
                  ),
                  child: IntrinsicWidth(
                    child: Row(
                      children: [
                        icon(Icons.arrow_back, 'Vissza', _back),
                        icon(
                          state.showStationCards
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          state.showStationCards
                              ? 'Képkártyák elrejtése'
                              : 'Képkártyák mutatása',
                          controller.toggleStationCards,
                        ),
                        const Spacer(),
                        icon(
                          Icons.restart_alt,
                          'Pálya visszaállítása',
                          _askReset,
                        ),
                        icon(
                          state.extended
                              ? Icons.terrain
                              : Icons.landscape_outlined,
                          state.extended
                              ? 'Extended, váltás Basic módra'
                              : 'Basic, váltás Extended módra',
                          controller.toggleTileEngine,
                        ),
                        icon(
                          state.perspective
                              ? Icons.view_in_ar
                              : Icons.grid_view,
                          state.perspective
                              ? '3D, váltás 2D-re'
                              : '2D, váltás 3D-re',
                          controller.togglePerspective,
                        ),
                        icon(
                          Icons.fullscreen_exit,
                          'Kompakt térkép',
                          _toggleFullscreen,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: inset.right + 8,
              top: inset.top + 64,
              width: 54,
              height: railHeight,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final entry in stationNames.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: IconButton(
                          tooltip: entry.value,
                          style: WaterVisual.cameraButton(
                            HajnalStyle.of(context),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed:
                              controller.saving ||
                                  controller.incompatible ||
                                  (entry.key != 'lookout' &&
                                      state.lookout == null)
                              ? null
                              : () {
                                  controller.closeSelection();
                                  if (state.stations.containsKey(entry.key)) {
                                    controller.deployStation(entry.key);
                                    setState(() => _panel = null);
                                  } else {
                                    setState(
                                      () => _panel = _panel == entry.key
                                          ? null
                                          : entry.key,
                                    );
                                  }
                                },
                          icon: FutureBuilder<ForestCatalog>(
                            future: _catalog,
                            builder: (context, snapshot) {
                              final art = snapshot
                                  .data
                                  ?.artworks[stationIcons[entry.key]];
                              return art != null
                                  ? Image.asset(art.preview)
                                  : entry.key == 'garden_cinema'
                                  ? SvgPicture.asset(
                                      'assets/artwork/milestones/sea/garden_cinema.svg',
                                    )
                                  : const Icon(Icons.place_outlined);
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_panel != null && stationNames.containsKey(_panel))
              Positioned(
                right: inset.right + 66,
                top: panelTop,
                child: SizedBox(
                  width: panelWidth,
                  height: panelHeight,
                  child: Material(
                    shape: WaterVisual.panelShape(HajnalStyle.of(context)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            child: Text(
                              stationNames[_panel]!,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          _sizeButtons(_panel!),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (state.lookout == null)
              const Positioned.fill(
                child: IgnorePointer(
                  child: Center(child: Text('Elsőként a Kilátót rakd le.')),
                ),
              ),
            if (controller.message != null)
              Positioned(
                left: inset.left + 72,
                right: inset.right + 72,
                top: height * .57,
                child: Semantics(
                  liveRegion: true,
                  child: Material(
                    elevation: 2,
                    shape: WaterVisual.miniMapShape,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        controller.message!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: inset.left + 8,
              bottom: inset.bottom + (width < 360 ? 64 : 8),
              child: _FullCamera(
                controller: controller,
                stations: state.stations.values.toList(),
                frame: frame,
              ),
            ),
            Positioned(
              right: inset.right + 8,
              bottom: inset.bottom + 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (controller.placedSelection != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: controller.closeSelection,
                          child: const Text('Bezárás'),
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          onPressed: controller.deleteSelection,
                          child: const Text('Törlés'),
                        ),
                      ],
                    )
                  else if (_panel == 'road')
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: controller.canRotate
                              ? controller.rotate
                              : null,
                          child: const Text('Forgatás'),
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          onPressed: controller.canPlace
                              ? controller.confirm
                              : null,
                          child: const Text('Lerakás'),
                        ),
                      ],
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final type in TileType.values)
                        IconButton(
                          style: WaterVisual.cameraButton(
                            HajnalStyle.of(context),
                          ),
                          tooltip:
                              '${_names[type]} ×${state.counts[type] ?? 0}',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: state.lookout == null
                              ? null
                              : () {
                                  controller.selectType(type);
                                  setState(() => _panel = null);
                                },
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              SizedBox.square(
                                dimension: 28,
                                child: state.extended
                                    ? FutureBuilder<ForestCatalog>(
                                        future: _catalog,
                                        builder: (context, snapshot) {
                                          final art = snapshot
                                              .data
                                              ?.artworks[_forestExamples[type]];
                                          return art == null
                                              ? const SizedBox.shrink()
                                              : Image.asset(art.preview);
                                        },
                                      )
                                    : WaterTileView(type: type, turns: 0),
                              ),
                              Positioned(
                                right: -5,
                                bottom: -5,
                                child: Text('${state.counts[type] ?? 0}'),
                              ),
                            ],
                          ),
                        ),
                      icon(Icons.add, '+1 lapka', () => controller.add()),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final style = HajnalStyle.of(context);
    return PopScope<Object?>(
      canPop:
          !_fullscreen && _panel == null && controller.placedSelection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: _fullscreen
            ? null
            : AppBar(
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
            if (_fullscreen) return _fullscreenBoard(context, state);
            final targets = controller.targets;
            final target = controller.target;
            final selected = controller.selected;
            final count = state.counts[selected] ?? 0;
            final anyPossible = !controller.fullyClosed;
            final hint =
                controller.message ??
                (state.lookout == null
                    ? 'Elsőként a Kilátót rakd le.'
                    : controller.previewReachesCinema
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
                        final viewActions = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.outlined(
                              tooltip: state.showStationCards
                                  ? 'Képkártyák elrejtése'
                                  : 'Képkártyák mutatása',
                              onPressed: controller.toggleStationCards,
                              icon: Icon(
                                state.showStationCards
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                            IconButton.outlined(
                              tooltip: 'Teljes képernyős térkép',
                              onPressed: () {
                                setState(() => _fullscreen = true);
                              },
                              icon: const Icon(Icons.fullscreen),
                            ),
                          ],
                        );
                        if (constraints.maxWidth < 300 ||
                            MediaQuery.textScalerOf(context).scale(16) > 20) {
                          return Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [title, camera, viewActions],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: title),
                            camera,
                            viewActions,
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
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compactSide = constraints.maxWidth.clamp(
                          1.0,
                          MediaQuery.sizeOf(context).height - 32,
                        );
                        final frame = BoardFrame.capture(
                          controller,
                          compactSide,
                        );
                        return Column(
                          children: [
                            Center(
                              child: SizedBox(
                                width: compactSide,
                                child: WaterBoardView(
                                  controller: controller,
                                  onOpenCinema: () =>
                                      _openStation('garden_cinema'),
                                  onOpenStation: _openStation,
                                  onTargetSelected: () =>
                                      setState(() => _panel = 'road'),
                                  preparedCatalog: _preparedCatalog,
                                  onCatalogReady: (catalog) =>
                                      _preparedCatalog = catalog,
                                  frame: frame,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _CameraRow(
                              controller: controller,
                              stations: state.stations.values.toList(),
                              frame: frame,
                            ),
                          ],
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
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
                    if (controller.placedSelection != null)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: controller.closeSelection,
                              child: const Text('Bezárás'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: controller.deleteSelection,
                              child: const Text('Törlés'),
                            ),
                          ),
                        ],
                      ),
                    for (final MapEntry(key: key, value: name)
                        in controller.stationNames.entries) ...[
                      OutlinedButton(
                        onPressed:
                            !controller.saving &&
                                !controller.incompatible &&
                                (key == 'lookout' || state.lookout != null)
                            ? () => _chooseStation(key)
                            : null,
                        child: Text(
                          '$name ${state.stations.containsKey(key) ? 'mutatása' : 'lerakása'}',
                        ),
                      ),
                      if (_panel == key) _sizeButtons(key),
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
                        if (state.earnedRewards.contains('fenyszovo_aurora'))
                          OutlinedButton(
                            onPressed: () =>
                                _openStation('fenyszovo', fromBoard: false),
                            child: const Text('Fényszövő'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FullCamera extends StatelessWidget {
  const _FullCamera({
    required this.controller,
    required this.stations,
    required this.frame,
  });
  final WaterController controller;
  final List<StationState> stations;
  final BoardFrame frame;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    Widget arrow(IconData value, String label, int dx, int dy) => IconButton(
      tooltip: label,
      onPressed: controller.canMove(dx, dy)
          ? () => controller.move(dx, dy)
          : null,
      icon: Icon(value),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
    return Material(
      shape: WaterVisual.panelShape(style),
      child: SizedBox.square(
        dimension: 144,
        child: Stack(
          children: [
            Positioned(
              left: 48,
              top: 0,
              child: arrow(Icons.keyboard_arrow_up, 'Nézet felfelé', 0, -1),
            ),
            Positioned(
              left: 0,
              top: 48,
              child: arrow(Icons.keyboard_arrow_left, 'Nézet balra', -1, 0),
            ),
            Positioned(
              left: 96,
              top: 48,
              child: arrow(Icons.keyboard_arrow_right, 'Nézet jobbra', 1, 0),
            ),
            Positioned(
              left: 48,
              top: 96,
              child: arrow(Icons.keyboard_arrow_down, 'Nézet lefelé', 0, 1),
            ),
            Positioned(
              left: 50,
              top: 50,
              width: 44,
              height: 44,
              child: CustomPaint(
                painter: _MapPainter(
                  controller.origin,
                  stations,
                  style.color('accent'),
                  style.color('surface'),
                  frame: frame,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraRow extends StatelessWidget {
  const _CameraRow({
    required this.controller,
    required this.stations,
    required this.frame,
  });
  final WaterController controller;
  final List<StationState> stations;
  final BoardFrame frame;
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
          frame: frame,
        ),
      ),
    );
    final visible = frame.visibleWorldPath.getBounds();
    final label = Text(
      visible.isEmpty
          ? 'Nincs látható mező'
          : '${visible.left.floor().clamp(0, 13) + 1}–${visible.right.ceil().clamp(1, 14)}. oszlop\n'
                '${visible.top.floor().clamp(0, 13) + 1}–${visible.bottom.ceil().clamp(1, 14)}. sor',
    );
    final arrows = [
      arrow(Icons.arrow_back, 'Nézet balra', -1, 0, controller.canMove(-1, 0)),
      arrow(
        Icons.arrow_upward,
        'Nézet felfelé',
        0,
        -1,
        controller.canMove(0, -1),
      ),
      arrow(
        Icons.arrow_downward,
        'Nézet lefelé',
        0,
        1,
        controller.canMove(0, 1),
      ),
      arrow(
        Icons.arrow_forward,
        'Nézet jobbra',
        1,
        0,
        controller.canMove(1, 0),
      ),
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
    this.stations,
    this.accent,
    this.background, {
    required this.frame,
  });
  final Cell origin;
  final List<StationState> stations;
  final Color accent, background;
  final BoardFrame frame;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 14;
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas.drawPath(
      frame.visibleWorldPath.transform(
        (Matrix4.identity()..scaleByDouble(unit, unit, 1, 1)).storage,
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
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.origin != origin ||
      old.frame != frame ||
      old.stations != stations ||
      old.accent != accent ||
      old.background != background;
}
