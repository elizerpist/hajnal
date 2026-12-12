import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart'
    show WaterBoard;
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

void main() {
  for (final perspective in [false, true]) {
    BoardCamera camera(Rect viewport, Offset focus) => BoardCamera(
      viewport: viewport,
      calibrationSide: 380,
      worldFocus: const Offset(7, 7),
      viewportFocus: focus,
      projection: perspective
          ? BoardProjection.perspective()
          : BoardProjection.flat(),
    );
    test('mode changes only translate geometry ($perspective)', () {
      final compact = camera(
        const Rect.fromLTWH(0, 0, 380, 380),
        const Offset(190, 190),
      );
      final full = camera(
        const Rect.fromLTWH(0, 0, 412, 892),
        const Offset(206, 379.1),
      );
      for (var y = 0; y <= WaterBoard.size; y++) {
        for (var x = 0; x <= WaterBoard.size; x++) {
          final p = Offset(x.toDouble(), y.toDouble());
          expect(
            (full.project(p) - compact.project(p) - const Offset(16, 189.1))
                .distance,
            lessThan(1e-9),
          );
          expect(full.uprightScale(p), closeTo(compact.uprightScale(p), 1e-12));
          final screen = full.project(p);
          if (full.viewport.contains(screen) && full.worldBounds.contains(p)) {
            expect((full.tryUnproject(screen)! - p).distance, lessThan(1e-9));
          }
        }
      }
    });
    test(
      'six window sizes keep every corner at the same scale ($perspective)',
      () {
        for (final size in [
          const Size(412, 892),
          const Size(320, 568),
          const Size(360, 800),
          const Size(430, 932),
          const Size(800, 360),
          const Size(768, 1024),
        ]) {
          final side = (size.width - 32).clamp(1.0, size.height - 32);
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final compactFocus = projection.project(const Offset(.5, .5)) * side;
          final fullFocus = Offset(size.width / 2, size.height * .425);
          BoardCamera camera(Rect viewport, Offset focus) => BoardCamera(
            viewport: viewport,
            calibrationSide: side,
            worldFocus: const Offset(7, 7),
            viewportFocus: focus,
            projection: projection,
          );
          final compact = camera(Offset.zero & Size.square(side), compactFocus);
          final full = camera(Offset.zero & size, fullFocus);
          for (final point in [
            const Offset(6, 3),
            const Offset(7, 3),
            const Offset(7, 4),
            const Offset(6, 4),
            const Offset(6, 10),
            const Offset(7, 10),
            const Offset(7, 11),
            const Offset(6, 11),
          ]) {
            final delta = full.project(point) - compact.project(point);
            expect((delta - (fullFocus - compactFocus)).distance, lessThan(1));
          }
        }
      },
    );
  }
  test('inverse excludes background, viewport, HUD and infinity', () {
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(0, 0, 412, 892),
      calibrationSide: 380,
      worldFocus: const Offset(7, 7),
      viewportFocus: const Offset(206, 379.1),
      projection: BoardProjection.flat(),
      occlusions: const [Rect.fromLTWH(200, 370, 30, 30)],
    );
    expect(camera.cellAt(const Offset(206, 379.1)), isNull);
    expect(camera.tryUnproject(const Offset(-1, 200)), isNull);
    expect(camera.tryUnproject(const Offset(double.infinity, 200)), isNull);
    expect(camera.tryUnproject(const Offset(20, 891)), isNull);
    expect(
      camera.cellAt(camera.project(const Offset(6.2, 6.7))),
      const Cell(6, 6),
    );
  });
  test('perspective rejects the inverse horizon and keeps upright pins', () {
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(-100000, -100000, 200000, 200000),
      calibrationSide: 380,
      worldFocus: const Offset(7, 7),
      viewportFocus: const Offset(206, 379.1),
      projection: BoardProjection.perspective(),
    );
    final inverse = Matrix4.inverted(camera.matrix).storage;
    final horizonY = -(inverse[3] * 206 + inverse[15]) / inverse[7];
    expect(camera.tryUnproject(Offset(206, horizonY)), isNull);
    expect(camera.tryUnproject(Offset(206, horizonY - 100)), isNull);
    const anchor = Offset(6, 6), pin = Offset(64, 107);
    final base = camera.uprightPoint(anchor, pin, pin);
    final top = camera.uprightPoint(anchor, pin, pin + const Offset(0, -40));
    final right = camera.uprightPoint(anchor, pin, pin + const Offset(40, 0));
    expect(base, camera.project(anchor + pin / 128));
    expect(top.dx, base.dx);
    expect(right.dy, base.dy);
    expect(base.dy - top.dy, closeTo(right.dx - base.dx, 1e-10));
    expect(
      camera.uprightScale(const Offset(7, 2)),
      lessThan(camera.uprightScale(const Offset(7, 12))),
    );
  });
  test('world clipping rejects cells beyond a perspective horizon', () {
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(-100000, -100000, 200000, 200000),
      calibrationSide: 380,
      worldFocus: const Offset(7, -20),
      viewportFocus: Offset.zero,
      projection: BoardProjection.perspective(),
    );
    var count = 0;
    for (var y = 0; y < WaterBoard.size; y++) {
      for (var x = 0; x < WaterBoard.size; x++) {
        for (final p in camera.clippedWorldPolygon(
          Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
        )) {
          count++;
          final screen = camera.project(p);
          expect(screen.dx.isFinite && screen.dy.isFinite, isTrue);
          expect(screen.dx, inInclusiveRange(-100000 - 1e-6, 100000 + 1e-6));
          expect(screen.dy, inInclusiveRange(-100000 - 1e-6, 100000 + 1e-6));
          final m = camera.matrix.storage;
          expect(m[3] * p.dx + m[7] * p.dy + m[15], greaterThan(0));
        }
      }
    }
    expect(count, greaterThan(0));
    expect(
      camera.clippedWorldPolygon(const Rect.fromLTWH(7, 13, 1, 1)),
      isEmpty,
    );
  });

  test('partial cells are clipped and matrix cannot be mutated', () {
    final camera = BoardCamera(
      viewport: const Rect.fromLTWH(0, 0, 100, 100),
      calibrationSide: 350,
      worldFocus: const Offset(7, 7),
      viewportFocus: const Offset(25, 25),
      projection: BoardProjection.flat(),
    );
    expect(
      camera.clippedCellPath(const Cell(6, 6)).getBounds(),
      const Rect.fromLTWH(0, 0, 25, 25),
    );
    final before = camera.project(const Offset(7, 7));
    camera.matrix.setEntry(0, 3, 999);
    expect(camera.project(const Offset(7, 7)), before);
    expect(camera.uprightScale(const Offset(7, 7)), closeTo(50 / 128, 1e-12));
  });
}
