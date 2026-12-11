import 'package:flutter/widgets.dart';

/// Selects publication readiness for rendering; the supplied owner remains the
/// only authority for matching world, camera, theme and edit state.
class WorldReadinessBuilder extends StatefulWidget {
  const WorldReadinessBuilder({
    super.key,
    required this.changes,
    required this.isReady,
    required this.builder,
  });
  final Listenable changes;
  final bool Function() isReady;
  final WidgetBuilder builder;
  @override
  State<WorldReadinessBuilder> createState() => _WorldReadinessBuilderState();
}

class _WorldReadinessBuilderState extends State<WorldReadinessBuilder> {
  bool? _renderedReady;
  void _changed() {
    if (widget.isReady() != _renderedReady) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.changes.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant WorldReadinessBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.changes, widget.changes)) {
      oldWidget.changes.removeListener(_changed);
      widget.changes.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.changes.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _renderedReady = widget.isReady();
    return widget.builder(context);
  }
}
