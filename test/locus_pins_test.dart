import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/locus_pins.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/room_object.dart';

RoomObject _object({double x = 0, double z = 0, bool billboard = false}) {
  return RoomObject(
    id: 1,
    environmentId: 1,
    cutoutId: 1,
    imagePath: '/tmp/a.png',
    x: x,
    z: z,
    heightM: 2,
    billboard: billboard,
    createdAt: DateTime.utc(2026),
  );
}

void main() {
  test('pino fica acima do topo do quad e é projetado na tela', () {
    final camera = const RoomViewCamera(x: 0, z: 3, yaw: 0);
    const size = Size(400, 400);
    final pin = projectLocusPin(
      object: _object(),
      aspect: 1,
      camera: camera,
      size: size,
      focal: 400,
    );
    expect(pin, isNotNull);
    expect(pin!.dx, closeTo(200, 1e-6));
    final topWorld = camera.viewPoint(const Vec3(0, 2.08, 0));
    final expected = camera.projectViewPoint(topWorld, size, 400);
    expect(pin.dx, closeTo(expected.dx, 1e-6));
    expect(pin.dy, closeTo(expected.dy, 1e-6));
  });

  test('pino atrás ou no plano próximo é descartado', () {
    final behind = projectLocusPin(
      object: _object(z: 4),
      aspect: 1,
      camera: const RoomViewCamera(x: 0, z: 3, yaw: 0),
      size: const Size(400, 400),
      focal: 400,
    );
    expect(behind, isNull);

    final onPlane = projectLocusPin(
      object: _object(z: 2.95),
      aspect: 1,
      camera: const RoomViewCamera(x: 0, z: 3, yaw: 0),
      size: const Size(400, 400),
      focal: 400,
    );
    expect(onPlane, isNull);
  });

  test('pino funciona com objeto billboard', () {
    final camera = RoomViewCamera(x: 3, z: 0, yaw: -math.pi / 2);
    final regular = projectLocusPin(
      object: _object(),
      aspect: 1,
      camera: camera,
      size: const Size(400, 400),
      focal: 400,
    );
    final billboard = projectLocusPin(
      object: _object(billboard: true),
      aspect: 1,
      camera: camera,
      size: const Size(400, 400),
      focal: 400,
    );
    expect(regular, isNotNull);
    expect(billboard, isNotNull);
    expect(billboard!.dx, closeTo(regular!.dx, 1e-6));
    expect(billboard.dy, closeTo(regular.dy, 1e-6));
  });
}
