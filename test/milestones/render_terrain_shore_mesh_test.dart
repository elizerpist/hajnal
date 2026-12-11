import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/dusk_shore_painter.dart';
import 'package:hajnal/features/milestones/presentation/dusk_surface.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';

class _OnceEdges extends Iterable<DuskShoreEdge> {
  _OnceEdges(this.edges);
  final List<DuskShoreEdge> edges;
  var iterations = 0;
  @override
  Iterator<DuskShoreEdge> get iterator {
    if (++iterations != 1) throw StateError('Edge work repeated during paint');
    return edges.iterator;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('prepared shore paint only submits an already owned mesh', () {
    final source = File(
      'lib/features/milestones/presentation/dusk_shore_painter.dart',
    ).readAsStringSync();
    expect(source, contains('class PreparedDuskShoreMesh'));
    final owner = source.substring(
      source.indexOf('class PreparedDuskShoreMesh'),
    );
    final paint = owner.substring(
      owner.indexOf('void paint('),
      owner.indexOf('void dispose('),
    );
    for (final forbidden in ['for (', '.project(', 'Vertices(', '.shader(']) {
      expect(paint, isNot(contains(forbidden)), reason: forbidden);
    }
  });
  test('prepared mesh can repaint without reading its source again', () async {
    final catalog = ForestPictureCatalog();
    addTearDown(catalog.dispose);
    await catalog.prepareDuskMaterials();
    final materials = catalog.duskMaterials!;
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(0, 0, 200, 200),
      calibrationSide: 200,
      worldFocus: const Offset(2, 2),
      viewportFocus: const Offset(100, 100),
      projection: BoardProjection.flat(),
    );
    const edge = (
      a: Offset(128, 128),
      b: Offset(384, 128),
      outward: Offset(0, 1),
      start: 17.0,
      end: 273.0,
    );
    final source = _OnceEdges([edge]);
    final mesh = prepareDuskShoreMesh(
      source,
      materials,
      camera,
      perspective: false,
    );
    addTearDown(mesh.dispose);
    expect(mesh.vertexCount, 6);
    expect(mesh.visitedEdges, 1);
    Future<Uint8List> raster(void Function(Canvas) paint) async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(const Color(0xff27366e), BlendMode.src);
      paint(canvas);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(200, 200);
        try {
          return (await image.toByteData())!.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    }

    final first = await raster(mesh.paint);
    final second = await raster(mesh.paint);
    final eager = await raster(
      (canvas) =>
          paintDuskShore(canvas, [edge], materials, camera, perspective: false),
    );
    expect(first, orderedEquals(second));
    expect(first, orderedEquals(eager));
    expect(source.iterations, 1);
    expect(
      first.toSet().length,
      greaterThan(4),
      reason: 'shore material was drawn',
    );
    mesh.dispose();
    mesh.dispose();
    final recorder = PictureRecorder();
    expect(() => mesh.paint(Canvas(recorder)), throwsStateError);
    recorder.endRecording().dispose();
    final back = prepareDuskShoreMesh(
      [
        (
          a: edge.a,
          b: edge.b,
          outward: const Offset(0, -1),
          start: edge.start,
          end: edge.end,
        ),
      ],
      materials,
      camera,
      perspective: true,
    );
    expect(back.vertexCount, 0);
    back.dispose();
  });
}
