import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_controller.dart';
import 'walk_diagnostics_dialog.dart';

class WalkHud extends StatelessWidget {
  const WalkHud({
    super.key,
    required this.controller,
    required this.menu,
    required this.onMenuVisibility,
    required this.onChoose,
    required this.onZoom,
  });
  final WalkController controller;
  final MenuController menu;
  final ValueChanged<bool> onMenuVisibility;
  final ValueChanged<String> onChoose;
  final ValueChanged<double> onZoom;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final maps = controller.catalog?.maps ?? const [];
    return Material(
      color: style.color('surface'),
      shape: WaterVisual.panelShape(style),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const BackButton(),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Ösvény · ${controller.balance} lépés',
                      key: const Key('walk-balance'),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ösvény diagnosztika',
                  onPressed: () =>
                      showWalkDiagnostics(context, controller.diagnostics),
                  icon: const Icon(Icons.speed),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                MenuAnchor(
                  controller: menu,
                  consumeOutsideTap: true,
                  alignmentOffset: const Offset(0, 4),
                  onOpen: () => onMenuVisibility(true),
                  onClose: () => onMenuVisibility(false),
                  style: MenuStyle(
                    backgroundColor: WidgetStatePropertyAll(
                      style.color('surface'),
                    ),
                    shape: WidgetStatePropertyAll(
                      WaterVisual.panelShape(style),
                    ),
                    padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
                  ),
                  menuChildren: [
                    for (final map in maps)
                      Semantics(
                        selected: controller.mapKey == map.id,
                        child: MenuItemButton(
                          key: Key('walk-map-choice-${map.id}'),
                          style: ButtonStyle(
                            minimumSize: const WidgetStatePropertyAll(
                              Size(220, 56),
                            ),
                            backgroundColor: WidgetStatePropertyAll(
                              style.color(
                                controller.mapKey == map.id
                                    ? 'selected'
                                    : 'surface',
                              ),
                            ),
                          ),
                          leadingIcon: SizedBox(
                            width: 40,
                            height: 40,
                            child: ClipRRect(
                              borderRadius: WaterVisual.panelShape(
                                style,
                              ).borderRadius,
                              child: RawImage(
                                image: controller.preview(map.id)?.image,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          trailingIcon: controller.mapKey == map.id
                              ? const Icon(Icons.check)
                              : null,
                          onPressed: () {
                            menu.close();
                            onChoose(map.id);
                          },
                          child: Text(map.name),
                        ),
                      ),
                  ],
                  builder: (context, menuController, child) => Semantics(
                    button: true,
                    label: 'Térkép kiválasztása, ${controller.mapName}',
                    value: controller.switching ? 'Betöltés' : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 150,
                        minHeight: 48,
                      ),
                      child: OutlinedButton(
                        key: const Key('walk-map-selector'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: controller.usable
                            ? () {
                                if (menuController.isOpen) {
                                  menuController.close();
                                } else {
                                  menuController.open();
                                }
                              }
                            : null,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.map_outlined, size: 20),
                            const SizedBox(width: 6),
                            Text(controller.mapName),
                            const SizedBox(width: 4),
                            if (controller.switching)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Icon(
                                menuController.isOpen
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 102,
                    minHeight: 48,
                  ),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: controller.usable && !controller.switching
                        ? controller.addStep
                        : null,
                    child: const Text('+1 lépés'),
                  ),
                ),
                IconButton(
                  tooltip: 'Kicsinyítés',
                  style: WaterVisual.cameraButton(style),
                  onPressed: controller.usable && !controller.switching
                      ? () => onZoom(1 / 1.3)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                IconButton(
                  tooltip: 'Nagyítás',
                  style: WaterVisual.cameraButton(style),
                  onPressed: controller.usable && !controller.switching
                      ? () => onZoom(1.3)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (controller.lastPrice > 0)
              Text(
                '${controller.moving ? 'Séta' : 'Utolsó út'}: ${controller.lastPrice} lépés',
              ),
            if (controller.switchError != null)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('A pálya nem tölthető be.'),
                  TextButton(
                    onPressed: controller.retryMap,
                    child: const Text('Újrapróbálás'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
