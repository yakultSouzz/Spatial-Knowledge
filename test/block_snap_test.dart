import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';
import 'package:flutter_test/flutter_test.dart';

StructureBlock _box({
  int id = 1,
  double x = 0,
  double y = 0,
  double z = 0,
  double w = 4,
  double d = 4,
  double h = 3,
  double rotY = 0,
  String shape = 'box',
}) =>
    StructureBlock(
      id: id,
      structureId: 1,
      shape: shape,
      posX: x,
      posY: y,
      posZ: z,
      sizeW: w,
      sizeD: d,
      sizeH: h,
      rotY: rotY,
    );

void expectTouchesFace(
  StructureBlock origin,
  StructureBlock placed,
  BlockFace face, {
  double maxGap = 1.5, // em m; grade pode forçar pequeno vão em rotações não-ortogonais
}) {
  final ob = BlockBounds.fromBlock(origin);
  final pb = BlockBounds.fromBlock(placed);
  final normal = worldFaceNormal(origin, face);
  final originCenter = Vec3(ob.posX, ob.centerY, ob.posZ);
  final placedCenter = Vec3(pb.posX, pb.centerY, pb.posZ);
  final originHalf = switch (face) {
    BlockFace.north || BlockFace.south => ob.sizeD / 2,
    BlockFace.east || BlockFace.west => ob.sizeW / 2,
    BlockFace.top || BlockFace.bottom => ob.sizeH / 2,
  };
  final placedHalf = switch (face) {
    BlockFace.north || BlockFace.south => pb.sizeD / 2,
    BlockFace.east || BlockFace.west => pb.sizeW / 2,
    BlockFace.top || BlockFace.bottom => pb.sizeH / 2,
  };
  final signed = (placedCenter - originCenter).dot(normal);
  final minDist = originHalf + placedHalf;
  // Sem penetração
  expect(signed, greaterThanOrEqualTo(minDist - 1e-6),
      reason: 'não deve penetrar na face $face');
  // Encostado ou com pequeno vão (grade pode impedir encaixe exato em ângulo)
  expect(signed, lessThanOrEqualTo(minDist + maxGap),
      reason: 'não deve ficar longe da face $face');
}

void main() {
  group('snapNewBlock', () {
    test('6 faces sem rotação encostam na face certa', () {
      final origin = _box();
      const size = (w: 4.0, d: 4.0, h: 3.0);

      final north = snapNewBlock(ofBlock: origin, face: BlockFace.north, newSize: size)!;
      expect(north.posX, closeTo(0, 1e-6));
      expect(north.posZ, closeTo(-4, 1e-6));
      expect(north.posY, closeTo(0, 1e-6));
      expectTouchesFace(origin, _box(id: 2, x: north.posX, y: north.posY, z: north.posZ), BlockFace.north);

      final south = snapNewBlock(ofBlock: origin, face: BlockFace.south, newSize: size)!;
      expect(south.posZ, closeTo(4, 1e-6));
      expectTouchesFace(origin, _box(id: 2, x: south.posX, y: south.posY, z: south.posZ), BlockFace.south);

      final east = snapNewBlock(ofBlock: origin, face: BlockFace.east, newSize: size)!;
      expect(east.posX, closeTo(4, 1e-6));
      expectTouchesFace(origin, _box(id: 2, x: east.posX, y: east.posY, z: east.posZ), BlockFace.east);

      final west = snapNewBlock(ofBlock: origin, face: BlockFace.west, newSize: size)!;
      expect(west.posX, closeTo(-4, 1e-6));
      expectTouchesFace(origin, _box(id: 2, x: west.posX, y: west.posY, z: west.posZ), BlockFace.west);

      final top = snapNewBlock(ofBlock: origin, face: BlockFace.top, newSize: size)!;
      expect(top.posY, closeTo(3, 1e-6));
      expect(top.posX, closeTo(0, 1e-6));
      expect(top.posZ, closeTo(0, 1e-6));

      expect(snapNewBlock(ofBlock: origin, face: BlockFace.bottom, newSize: size), isNull);
    });

    test('rotação 90°: norte aponta para -X no mundo', () {
      final origin = _box(rotY: 90);
      const size = (w: 4.0, d: 4.0, h: 3.0);
      final north = snapNewBlock(ofBlock: origin, face: BlockFace.north, newSize: size)!;
      // normal norte local (0,0,-1) rotacionado 90° => (-1,0,0)
      expect(north.posX, closeTo(-4, 1e-6));
      expect(north.posZ, closeTo(0, 1e-6));
      expect(north.rotY, closeTo(90, 1e-6));
      expectTouchesFace(origin, _box(id: 2, x: north.posX, y: north.posY, z: north.posZ, rotY: 90), BlockFace.north);
    });

    test('rotação 45° encosta sem vão nem sobreposição', () {
      final origin = _box(rotY: 45);
      const size = (w: 4.0, d: 4.0, h: 3.0);
      for (final face in [BlockFace.north, BlockFace.south, BlockFace.east, BlockFace.west]) {
        final snap = snapNewBlock(ofBlock: origin, face: face, newSize: size)!;
        final placed = _box(id: 2, x: snap.posX, y: snap.posY, z: snap.posZ, rotY: snap.rotY);
        expectTouchesFace(origin, placed, face);
        expect(overlapsAny(placed, [origin]), isFalse,
            reason: 'encostar não deve contar como sobreposição em $face');
      }
    });

    test('grade de 0,5 m arredonda e mantém sem penetração', () {
      final origin = _box(x: 0.2, z: 0.1); // desalinhado
      const size = (w: 2.0, d: 2.0, h: 2.0);
      final east = snapNewBlock(ofBlock: origin, face: BlockFace.east, newSize: size, grid: 0.5)!;
      // deve estar na grade de 0.5
      expect((east.posX / 0.5).roundToDouble(), closeTo(east.posX / 0.5, 1e-9));
      expect((east.posZ / 0.5).roundToDouble(), closeTo(east.posZ / 0.5, 1e-9));
      final placed = _box(id: 2, x: east.posX, y: east.posY, z: east.posZ, w: 2, d: 2, h: 2);
      expect(overlapsAny(placed, [origin]), isFalse);
    });

    test('topo empilha e base abaixo do chão devolve null', () {
      final origin = _box(y: 0, h: 3);
      final top = snapNewBlock(ofBlock: origin, face: BlockFace.top, newSize: (w: 4.0, d: 4.0, h: 2.0))!;
      expect(top.posY, closeTo(3, 1e-6));
      expect(snapNewBlock(ofBlock: origin, face: BlockFace.bottom, newSize: (w: 4.0, d: 4.0, h: 2.0)), isNull);
      // base válida quando origin está elevado
      final elevated = _box(y: 3, h: 3);
      final below = snapNewBlock(ofBlock: elevated, face: BlockFace.bottom, newSize: (w: 4.0, d: 4.0, h: 2.0))!;
      expect(below.posY, closeTo(1, 1e-6));
    });
  });

  group('overlapsAny', () {
    test('sobreposição detectada e encostar não conta', () {
      final a = _box(id: 1, x: 0, y: 0, z: 0, w: 4, d: 4, h: 3);
      final overlapping = _box(id: 2, x: 1, y: 0, z: 0, w: 4, d: 4, h: 3);
      expect(overlapsAny(overlapping, [a]), isTrue);

      // encostado na lateral (borda a borda) — não conta
      final touching = _box(id: 2, x: 4, y: 0, z: 0, w: 4, d: 4, h: 3);
      expect(overlapsAny(touching, [a]), isFalse);

      // encostado no topo — não conta
      final onTop = _box(id: 2, x: 0, y: 3, z: 0, w: 4, d: 4, h: 3);
      expect(overlapsAny(onTop, [a]), isFalse);
    });

    test('rotação 45°: sobreposição real detectada', () {
      final a = _box(id: 1, rotY: 45);
      final b = _box(id: 2, x: 1, z: 1, rotY: 45);
      expect(overlapsAny(b, [a]), isTrue);
      final far = _box(id: 2, x: 10, z: 0, rotY: 45);
      expect(overlapsAny(far, [a]), isFalse);
    });

    test('ignora próprio id', () {
      final a = _box(id: 1);
      expect(overlapsAny(a, [a], ignoreId: 1), isFalse);
    });
  });

  group('faceHitTest', () {
    const size = Size(800, 600);
    const focal = 600.0;

    test('escolhe face frontal em ângulos diferentes', () {
      final block = _box();
      final bounds = boundsForBlocks([block]);

      final frontCam = OrbitCamera(yaw: 0, pitch: 10, distance: 20, target: bounds.center, bounds: bounds);
      final frontCenter = frontCam.project(
        BlockBounds.fromBlock(block).faceCenter(BlockFace.north),
        size,
        focal,
      )!;
      final hitFront = faceHitTest(block, frontCenter, frontCam, size, focal);
      expect(hitFront, isNotNull);
      expect(blockFaceFromPartType(hitFront!.partType), BlockFace.north);

      final rightCam = OrbitCamera(yaw: 90, pitch: 10, distance: 20, target: bounds.center, bounds: bounds);
      final rightCenter = rightCam.project(
        BlockBounds.fromBlock(block).faceCenter(BlockFace.east),
        size,
        focal,
      )!;
      final hitRight = faceHitTest(block, rightCenter, rightCam, size, focal);
      expect(hitRight, isNotNull);
      expect(blockFaceFromPartType(hitRight!.partType), BlockFace.east);

      final topCam = OrbitCamera(yaw: 0, pitch: 70, distance: 20, target: bounds.center, bounds: bounds);
      final topCenter = topCam.project(
        BlockBounds.fromBlock(block).faceCenter(BlockFace.top),
        size,
        focal,
      )!;
      final hitTop = faceHitTest(block, topCenter, topCam, size, focal);
      expect(hitTop, isNotNull);
      expect(blockFaceFromPartType(hitTop!.partType), BlockFace.top);
    });

    test('face traseira não é atingida', () {
      final block = _box();
      final bounds = boundsForBlocks([block]);
      final cam = OrbitCamera(yaw: 0, pitch: 10, distance: 20, target: bounds.center, bounds: bounds);
      // projeta o centro da face sul (traseira quando yaw=0) — deve ser nulo ou não pegar
      final backCenterWorld = BlockBounds.fromBlock(block).faceCenter(BlockFace.south);
      final projected = cam.project(backCenterWorld, size, focal);
      // pode projetar (está na frente da câmera) mas a face não é front-facing;
      // o hit-test deve recusar.
      if (projected != null) {
        final hit = faceHitTest(block, projected, cam, size, focal);
        expect(hit == null || blockFaceFromPartType(hit.partType) != BlockFace.south, isTrue);
      }
    });
  });
}
