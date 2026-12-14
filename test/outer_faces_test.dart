import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(800, 600);
const _focal = 600.0;

StructureBlock _block({int sortOrder = 0, double posY = 0}) => StructureBlock(
      structureId: 1,
      sceneId: 1,
      sortOrder: sortOrder,
      posY: posY,
      sizeW: 4,
      sizeD: 6,
      sizeH: 3,
    );

void main() {
  test('six faces have consistent outside corners', () {
    final faces = boxOuterFaces(_block());
    expect(faces.map((f) => f.partType), [
      'piece_wall_front',
      'piece_wall_right',
      'piece_wall_back',
      'piece_wall_left',
      'piece_floor',
      'piece_ceiling',
    ]);
    for (final face in faces) {
      expect(face.corners, hasLength(4));
      expect(face.width, greaterThan(0));
      expect(face.height, greaterThan(0));
      expect(face.normal.length, closeTo(1, 1e-9));
    }
  });

  test('culling keeps one wall at yaw 0, two at yaw 45 and ceiling above', () {
    final bounds = boundsForBlocks([_block()]);
    final faces = boxOuterFaces(_block());
    List<String> visible(OrbitCamera camera) => faces
        .where(
          (f) => isFaceFrontFacing(f.normal, f.center, camera.position),
        )
        .map((f) => f.partType)
        .toList();

    expect(
      visible(
        OrbitCamera(
          yaw: 0,
          pitch: 0,
          distance: 12,
          target: bounds.center,
          bounds: bounds,
        ),
      ),
      ['piece_wall_front'],
    );
    expect(
      visible(
        OrbitCamera(
          yaw: 45,
          pitch: 0,
          distance: 12,
          target: bounds.center,
          bounds: bounds,
        ),
      ),
      {'piece_wall_front', 'piece_wall_right'},
    );
    expect(
      visible(
        OrbitCamera(
          yaw: 0,
          pitch: 60,
          distance: 12,
          target: bounds.center,
          bounds: bounds,
        ),
      ),
      contains('piece_ceiling'),
    );
  });

  test('outside UV grows right and down for walls and ceiling', () {
    final faces = {for (final f in boxOuterFaces(_block())) f.partType: f};
    final views = <String, OrbitCamera>{
      'piece_wall_front': OrbitCamera(yaw: 0, pitch: 0, distance: 14),
      'piece_wall_right': OrbitCamera(yaw: 90, pitch: 0, distance: 14),
      'piece_wall_back': OrbitCamera(yaw: 180, pitch: 0, distance: 14),
      'piece_wall_left': OrbitCamera(yaw: 270, pitch: 0, distance: 14),
      'piece_ceiling': OrbitCamera(yaw: 0, pitch: 75, distance: 14),
    };
    for (final entry in views.entries) {
      final face = faces[entry.key]!;
      final camera = entry.value.copyWith(target: face.center);
      final corners = face.corners
          .map((p) => camera.project(p, _size, _focal))
          .toList();
      expect(corners.every((p) => p != null), isTrue, reason: entry.key);
      final tl = corners[0]!;
      final tr = corners[1]!;
      final br = corners[2]!;
      final bl = corners[3]!;
      expect(tl.dx, lessThan(tr.dx), reason: '${entry.key} u espelhado');
      expect(bl.dx, lessThan(br.dx), reason: '${entry.key} u espelhado');
      expect(tl.dy, lessThan(bl.dy), reason: '${entry.key} v invertido');
      expect(tr.dy, lessThan(br.dy), reason: '${entry.key} v invertido');
    }
  });

  test('three floors have correct bounds and far faces are painted first', () {
    final blocks = [
      _block(sortOrder: 0, posY: 0),
      _block(sortOrder: 1, posY: 3),
      _block(sortOrder: 2, posY: 6),
    ];
    final bounds = boundsForBlocks(blocks);
    expect(bounds.min.y, closeTo(0, 1e-9));
    expect(bounds.max.y, closeTo(9, 1e-9));

    final camera = OrbitCamera(yaw: 30, pitch: 20).fitTo(
      bounds,
      viewport: _size,
      focal: _focal,
    );
    final faces = blocks.expand(boxOuterFaces).where(
          (f) => isFaceFrontFacing(f.normal, f.center, camera.position),
        );
    final ordered = sortFacesByDepth(faces, camera.position);
    final frontOrders = ordered
        .where((f) => f.partType == 'piece_wall_front')
        .map((f) => f.block.sortOrder)
        .toList();
    expect(frontOrders, [0, 1, 2]);
  });
}
