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
    this.captureToken,
    this.source = 'paint',
    required super.child,
  });
  final BoardDiagnostics session;
  final String kind;
  final Map<String, Object?> Function() details;
  final int? Function()? operation;
  final int? captureToken;
  final String source;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _Probe(session, kind, details, operation, captureToken, source);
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
    probe.captureToken = captureToken;
    probe.source = source;
    // Tight constraints can otherwise let the subtree relayout below this probe.
    if (kind == 'world_boundary' &&
        session.manualRecording &&
        operation?.call() != null) {
      probe.markNeedsLayout();
    }
  }
}

class _Probe extends RenderProxyBox {
  _Probe(
    this.session,
    this.kind,
    this.details,
    this.operation,
    this.captureToken,
    this.source,
  );
  BoardDiagnostics session;
  String kind;
  Map<String, Object?> Function() details;
  int? Function()? operation;
  int? captureToken;
  String source;
  @override
  void performLayout() {
    final op = (operation == null ? session.activeMeasurement : operation!());
    final token = captureToken ?? session.captureId;
    final start = op == null ? null : session.now;
    super.performLayout();
    final ended = session.now;
    if (start != null) {
      session.event(
        source,
        '${kind}_child_layout',
        op: op,
        captureToken: token,
        data: {
          'duration_us': ended - start,
          'start_us': start,
          'end_us': ended,
          'scope':
              'observed boundary layout pass; descendants can run as separate layout roots; not exclusive layout',
          'boundary': kind == 'world_boundary'
              ? 'manual ancestor layout pass'
              : 'natural layout',
        },
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final token = captureToken ?? session.captureId;
    final op = (operation == null ? session.activeMeasurement : operation!());
    final start = op == null ? null : session.now;
    super.paint(context, offset);
    if (session.recording) {
      if (op == null &&
          !session.observesUnattributedPaint &&
          !(kind == 'world_boundary' && session.needsDrawReport)) {
        return;
      }
      session.event(
        source,
        kind,
        op: op,
        captureToken: token,
        data: {
          ...details(),
          if (start != null) 'child_paint_us': session.now - start,
          'frameAssociation': 'unknown',
          'physicalVisibility': 'unknown',
        },
      );
    }
  }
}
