import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import '../application/board_diagnostics.dart';

/// Records that this render boundary painted; it does not assert display time.
class BoardDiagnosticProbe extends SingleChildRenderObjectWidget {
  const BoardDiagnosticProbe({
    super.key,
    required this.session,
    required this.kind,
    required this.details,
    this.operation,
    required super.child,
  });
  final BoardDiagnostics session;
  final String kind;
  final Map<String, Object?> Function() details;
  final int? Function()? operation;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _Probe(session, kind, details, operation);
  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderProxyBox renderObject,
  ) {
    final probe = renderObject as _Probe;
    probe.session = session;
    probe.kind = kind;
    probe.details = details;
    probe.operation = operation;
  }
}

class _Probe extends RenderProxyBox {
  _Probe(this.session, this.kind, this.details, this.operation);
  BoardDiagnostics session;
  String kind;
  Map<String, Object?> Function() details;
  int? Function()? operation;
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (session.recording) {
      final op = operation?.call();
      if (op == null &&
          !session.observesUnattributedPaint &&
          !(kind == 'world_boundary' && session.needsDrawReport)) {
        return;
      }
      session.event(
        'paint',
        kind,
        op: op,
        data: {
          ...details(),
          'frameAssociation': 'unknown',
          'physicalVisibility': 'unknown',
        },
      );
    }
  }
}
