import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/block_placement.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/models/structure_block.dart';

StructureBlock _box({
  int id = 1,
  int structureId = 1,
  double x = 0,
  double y = 0,
  double z = 0,
  double w = 4,
  double d = 4,
  double h = 3,
  double rotY = 0,
  String shape = 'box',
  int? sceneId,
}) =>
    StructureBlock(
      id: id,
      structureId: structureId,
      sceneId: sceneId,
      shape: shape,
      posX: x,
      posY: y,
      posZ: z,
      rotY: rotY,
      sizeW: w,
      sizeD: d,
      sizeH: h,
    );

void main() {
  group('planBlockPlacement', () {
    test('face livre retorna placed com snap encostado', () {
      final origin = _box();
      final result = planBlockPlacement(
        origin: origin,
        face: BlockFace.east,
        sizeW: 3,
        sizeD: 3,
        sizeH: 3,
        existing: [origin],
      );
      expect(result.status, BuildPlacementStatus.placed);
      expect(result.snap, isNotNull);
      expect(result.snap!.posX, closeTo(3.5, 0.001));
      expect(result.snap!.posY, closeTo(0.0, 0.001));
      expect(result.snap!.posZ, closeTo(0.0, 0.001));
    });

    test('espaço ocupado retorna overlap', () {
      final a = _box(id: 1);
      final b = _box(id: 2, x: 0, y: 3, z: 0);
      final result = planBlockPlacement(
        origin: a,
        face: BlockFace.top,
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
        existing: [a, b],
      );
      expect(result.status, BuildPlacementStatus.overlap);
      expect(result.snap, isNull);
    });

    test('base abaixo do chão retorna belowGround', () {
      final origin = _box();
      final result = planBlockPlacement(
        origin: origin,
        face: BlockFace.bottom,
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
        existing: [origin],
      );
      expect(result.status, BuildPlacementStatus.belowGround);
      expect(result.snap, isNull);
    });

    test('topo empilha com placed', () {
      final origin = _box();
      final result = planBlockPlacement(
        origin: origin,
        face: BlockFace.top,
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
        existing: [origin],
      );
      expect(result.status, BuildPlacementStatus.placed);
      expect(result.snap!.posY, closeTo(3.0, 0.001));
      expect(result.snap!.posX, closeTo(0.0, 0.001));
    });
  });
}
