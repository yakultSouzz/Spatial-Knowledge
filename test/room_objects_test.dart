import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/room_object.dart';

RoomObject _object({
  int? id,
  double x = 0,
  double z = 0,
  double y = 0,
  double height = 1,
  double rotation = 0,
  int layer = 2,
  bool billboard = false,
}) {
  return RoomObject(
    id: id,
    environmentId: 1,
    cutoutId: 1,
    imagePath: '/tmp/a.png',
    x: x,
    z: z,
    y: y,
    heightM: height,
    rotationYDeg: rotation,
    layer: layer,
    billboard: billboard,
    createdAt: DateTime.utc(2026),
  );
}

void main() {
  test('snap ligado arredonda para 0,25 e desligado preserva', () {
    expect(snapToGrid(0.31, 0.25), closeTo(0.25, 1e-9));
    expect(snapToGrid(0.38, 0.25), closeTo(0.5, 1e-9));
    expect(snapToGrid(0.31, 0), 0.31);

    final on = snapRoomPosition(
      x: 0.31,
      z: -0.31,
      width: 1,
      rotationYDeg: 0,
      roomWidth: 4,
      roomDepth: 4,
      snap: true,
    );
    expect(on.x, closeTo(0.25, 1e-9));
    expect(on.z, closeTo(-0.25, 1e-9));

    final off = snapRoomPosition(
      x: 0.31,
      z: -0.31,
      width: 1,
      rotationYDeg: 0,
      roomWidth: 4,
      roomDepth: 4,
      snap: false,
    );
    expect(off.x, closeTo(0.31, 1e-9));
    expect(off.z, closeTo(-0.31, 1e-9));
  });

  test('limites descontam meia largura e rotação', () {
    final horizontal = clampRoomPosition(
      x: 3,
      z: 0,
      width: 1,
      rotationYDeg: 0,
      roomWidth: 4,
      roomDepth: 4,
    );
    expect(horizontal.x, closeTo(1.5, 1e-9));
    expect(horizontal.z, 0);

    final rotated = clampRoomPosition(
      x: 0,
      z: 3,
      width: 1,
      rotationYDeg: 90,
      roomWidth: 4,
      roomDepth: 4,
    );
    expect(rotated.x, closeTo(0, 1e-9));
    expect(rotated.z, closeTo(1.5, 1e-9));

    final snapThenClamp = snapRoomPosition(
      x: 1.9,
      z: 1.9,
      width: 1.2,
      rotationYDeg: 0,
      roomWidth: 4,
      roomDepth: 3,
      snap: true,
    );
    expect(snapThenClamp.x, closeTo(1.4, 1e-9));
    expect(snapThenClamp.z, closeTo(1.5, 1e-9));
  });

  test('quad vertical respeita base, altura e rotação', () {
    final quad = roomObjectQuad(
      _object(x: 1, y: 0.2, z: 2, height: 1.5, rotation: 90),
      aspect: 0.5,
    );
    expect(quad, hasLength(4));
    final width = 1.5 * 0.5;
    expect(quad[0].x, closeTo(1, 1e-9));
    expect(quad[0].z, closeTo(2 + width / 2, 1e-9));
    expect(quad[1].z, closeTo(2 - width / 2, 1e-9));
    expect(quad[0].y, closeTo(0.2, 1e-9));
    expect(quad[2].y, closeTo(1.7, 1e-9));
    expect(quad[3].x, closeTo(1, 1e-9));

    final zero = roomObjectQuadFrom(
      x: 0,
      y: 0,
      z: 0,
      width: 2,
      height: 1,
    );
    expect(zero[0].x, closeTo(-1, 1e-9));
    expect(zero[1].x, closeTo(1, 1e-9));
    expect(zero[2].y, closeTo(1, 1e-9));
    expect(zero[3].x, closeTo(-1, 1e-9));
  });

  test('billboard encara a câmera mantendo base e altura', () {
    final object = _object(x: 0, y: 0.2, z: 0, height: 1.5);
    final camera = const RoomViewCamera(x: 3, z: 0, yaw: 0);
    final quad = roomObjectQuadBillboard(object, aspect: 0.5, camera: camera);
    expect(quad, hasLength(4));
    for (final corner in quad) {
      expect(corner.x, closeTo(0, 1e-9));
    }
    expect(quad[0].z, closeTo(0.375, 1e-9));
    expect(quad[1].z, closeTo(-0.375, 1e-9));
    expect(quad[0].y, closeTo(0.2, 1e-9));
    expect(quad[2].y, closeTo(1.7, 1e-9));

    final sideHit = hitTestRoomObjects(
      [_object(id: 9, x: 0, z: 0, height: 2, billboard: true)],
      point: const Offset(200, 300),
      camera: RoomViewCamera(x: 3, z: 0, yaw: -math.pi / 2),
      size: const Size(400, 400),
      focal: 400,
      aspectOf: (_) => 1,
    );
    expect(sideHit?.id, 9);
  });

  test('ordem desenha mais longe primeiro e desempata por layer', () {
    final layerLow = _object(id: 3, z: 0, height: 1, layer: 0);
    final layerHigh = _object(id: 4, z: 0, height: 1, layer: 3);

    for (final yawDeg in [0.0, 30.0, 60.0, 90.0]) {
      final yaw = yawDeg * math.pi / 180;
      final fx = math.sin(yaw);
      final fz = -math.cos(yaw);
      final camera = RoomViewCamera(
        x: -fx * 4,
        z: -fz * 4,
        yaw: yaw,
      );
      final near = _object(id: 1, x: -fx, z: -fz, height: 1);
      final far = _object(id: 2, x: fx, z: fz, height: 1);
      final ordered = orderRoomObjects(
        [near, far],
        camera: camera,
        aspectOf: (_) => 1,
      );
      expect(ordered.map((o) => o.id).toList(), [2, 1]);
    }

    final near = _object(id: 1, z: 1, height: 1);

    final camera = const RoomViewCamera(x: 0, z: 3, yaw: 0);
    final ordered = orderRoomObjects(
      [layerHigh, layerLow, near],
      camera: camera,
      aspectOf: (_) => 1,
    );
    expect(
      ordered.indexWhere((o) => o.id == 3),
      lessThan(ordered.indexWhere((o) => o.id == 4)),
    );
  });

  test('hit-test devolve o objeto mais à frente com sobreposição', () {
    final camera = const RoomViewCamera(x: 0, z: 3, yaw: 0);
    const size = Size(400, 400);
    final focal = 400.0;
    final nearObject = _object(id: 1, z: 1, height: 2);
    final farObject = _object(id: 2, z: 0, height: 2);
    final leftObject = _object(id: 3, x: -2, z: 1, height: 2);

    final hit = hitTestRoomObjects(
      [farObject, nearObject, leftObject],
      point: const Offset(200, 200),
      camera: camera,
      size: size,
      focal: focal,
      aspectOf: (_) => 1,
    );
    expect(hit?.id, 1);

    final miss = hitTestRoomObjects(
      [farObject, nearObject],
      point: const Offset(20, 20),
      camera: camera,
      size: size,
      focal: focal,
      aspectOf: (_) => 1,
    );
    expect(miss, isNull);
  });

  test('hit-test respeita largura derivada do aspect', () {
    final camera = const RoomViewCamera(x: 0, z: 2, yaw: 0);
    const size = Size(400, 400);
    final narrow = _object(id: 1, z: 0, height: 1);
    final sidePoint = const Offset(250, 350);
    final narrowHit = hitTestRoomObjects(
      [narrow],
      point: sidePoint,
      camera: camera,
      size: size,
      focal: 400,
      aspectOf: (_) => 0.2,
    );
    final wideHit = hitTestRoomObjects(
      [narrow],
      point: sidePoint,
      camera: camera,
      size: size,
      focal: 400,
      aspectOf: (_) => 2.0,
    );
    expect(narrowHit, isNull);
    expect(wideHit?.id, 1);
  });
}
