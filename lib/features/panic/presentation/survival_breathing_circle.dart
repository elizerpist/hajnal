import 'package:flutter/material.dart';

import '../../../core/theme/domain/style_roles.dart';
import '../../../core/theme/hajnal_theme.dart';

/// The legacy five-second inhale/exhale cycle, shared by both survival routes.
class SurvivalBreathingCircle extends StatefulWidget {
  const SurvivalBreathingCircle({
    super.key,
    required this.paused,
    required this.onToggle,
  });
  final bool paused;
  final VoidCallback onToggle;

  @override
  State<SurvivalBreathingCircle> createState() =>
      _SurvivalBreathingCircleState();
}

class _SurvivalBreathingCircleState extends State<SurvivalBreathingCircle>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  bool _foreground = true;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  void _sync() {
    if (widget.paused || _reduced || !_foreground) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(covariant SurvivalBreathingCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _breath,
          builder: (context, child) => Transform.scale(
            key: const Key('survival-breathing-scale'),
            scale: widget.paused || _reduced
                ? 1
                : .82 + .26 * Curves.easeInOut.transform(_breath.value),
            child: SizedBox(
              width: 184,
              height: 184,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: style.color('surface'),
                  border: Border.all(color: style.color('accent'), width: 5),
                ),
                child: Center(
                  child: Text(
                    widget.paused
                        ? 'Szünet'
                        : _reduced
                        ? 'Lélegezz'
                        : _breath.status == AnimationStatus.reverse
                        ? 'Kilégzés'
                        : 'Belégzés',
                    style: style.text(TextRole.title1),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: widget.onToggle,
          child: Text(widget.paused ? 'Folytatás' : 'Szüneteltetés'),
        ),
      ],
    );
  }
}
