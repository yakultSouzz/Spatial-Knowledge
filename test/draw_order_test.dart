import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/draw_order.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';

const _size = Size(800, 600);
const _focal = 600.0;

bool _contains(List<Offset> polygon, Offset point) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    final crosses =
        (a.dy > point.dy) != (b.dy > point.dy) &&
        point.dx <
            (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx;
    if (crosses) inside = !inside;
  }
  return inside;
}

StructureBlock _box() => StructureBlock(
  structureId: 1,
  shape: 'box',
  posX: 0,
  posY: 0,
  posZ: 0,
  sizeW: 8,
  sizeD: 8,
  sizeH: 3,
);

StructureBlock _cylinder() => StructureBlock(
  structureId: 1,
  shape: 'cylinder',
  posX: 0,
  posY: 3,
  posZ: 0,
  sizeW: 2,
  sizeD: 2,
  sizeH: 3,
);

void main() {
  test('cilindro apoiado sobre caixa larga nunca fica atrás da tampa', () {
    final blocks = [_box(), _cylinder()];
    final bounds = boundsForBlocks(blocks);
    for (final pitch in [2.0, 60.0]) {
      for (var yaw = 0.0; yaw < 360; yaw += 30) {
        final camera = OrbitCamera(
          yaw: yaw,
          pitch: pitch,
          distance: 1,
          target: bounds.center,
          bounds: bounds,
        ).fitTo(bounds, viewport: _size, focal: _focal);
        Offset? project(Vec3 point) => camera.project(point, _size, _focal);
        final items = orderStructurePrimitives(
          blocks: blocks,
          camera: camera,
          project: project,
        );
        final lidIndex = items.indexWhere(
          (item) => item.face?.partType == 'piece_ceiling',
        );
        expect(lidIndex, isNot(-1), reason: 'yaw=$yaw pitch=$pitch sem tampa');
        final lid = items[lidIndex].face!;
        final lidPolygon = lid.corners.map(project).cast<Offset>().toList();
        for (var i = 0; i < items.length; i++) {
          final triangle = items[i].triangle;
          if (triangle == null || i == lidIndex) continue;
          final corners = [
            triangle.a.position,
            triangle.b.position,
            triangle.c.position,
          ].map(project).cast<Offset>().toList();
          final overlaps = corners.any((p) => _contains(lidPolygon, p));
          if (!overlaps) continue;
          expect(
            i,
            greaterThan(lidIndex),
            reason:
                'yaw=$yaw pitch=$pitch: triângulo do cilindro desenhado '
                'antes da tampa (índice $i < $lidIndex)',
          );
        }
      }
    }
  });
  test('ordena faces de longe para perto e descarta piso', () {
    final near = StructureBlock(
      structureId: 1,
      shape: 'box',
      posX: 0,
      posY: 0,
      posZ: 10,
      sizeW: 2,
      sizeD: 2,
      sizeH: 3,
    );
    final far = near.copyWith(posZ: 0);
    final camera = WalkCamera(pose: const ObserverPose(z: 20, yaw: 180));
    Offset? project(Vec3 point) => camera.project(point, _size, _focal);
    final items = orderStructurePrimitives(
      blocks: [near, far],
      camera: camera,
      project: project,
    );
    expect(items, isNotEmpty);
    expect(items.any((item) => item.face?.partType == 'piece_floor'), isFalse);
    for (var i = 1; i < items.length; i++) {
      expect(
        items[i - 1].depth,
        greaterThanOrEqualTo(items[i].depth - 1e-5),
      );
    }
    expect(items.first.block, same(far));
    expect(items.last.block, same(near));
  });
}
