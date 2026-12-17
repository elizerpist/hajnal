import 'package:flutter/material.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../application/lock_controller.dart';
import 'lock_auth_page.dart';

class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.controller, required this.child});
  final LockController controller;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPrivacyColors();
  }

  @override
  void didUpdateWidget(LockGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _syncPrivacyColors();
  }

  void _syncPrivacyColors() {
    final style = HajnalStyle.of(context);
    widget.controller
        .setPrivacyColors(
          style.color('background').toARGB32(),
          style.color('accent').toARGB32(),
        )
        .ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final hidden = controller.locked || controller.backgrounded;
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            offstage: hidden,
            child: ExcludeSemantics(excluding: hidden, child: widget.child),
          ),
          if (hidden)
            ColoredBox(
              color: HajnalStyle.of(context).color('background'),
              child: controller.backgrounded
                  ? Center(
                      child: Icon(
                        Icons.visibility_off_outlined,
                        size: 48,
                        color: HajnalStyle.of(context).color('accent'),
                      ),
                    )
                  : controller.loading
                  ? const Center(child: CircularProgressIndicator())
                  : controller.error
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('A zárolási adatok nem olvashatók.'),
                          TextButton(
                            onPressed: controller.initialize,
                            child: const Text('Újrapróbálás'),
                          ),
                        ],
                      ),
                    )
                  : LockAuthPage(controller: controller),
            ),
        ],
      );
    },
  );
}
