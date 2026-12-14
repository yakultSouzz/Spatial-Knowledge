import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const size = Size(800, 600);
  const focal = 600.0;

  test('o alvo cai no centro do viewport', () {
    const target = Vec3(1, 2, 3);
    final camera = OrbitCamera(
      yaw: 30,
      pitch: 20,
      distance: 10,
      target: target,
    );
    final projected = camera.project(target, size, focal)!;
    expect(projected.dx, closeTo(size.width / 2, 1e-9));
    expect(projected.dy, closeTo(size.height / 2, 1e-9));
  });

  test('yaw de 90 graus gira os lados', () {
    final front = OrbitCamera(yaw: 0, pitch: 0, distance: 10);
    final side = OrbitCamera(yaw: 90, pitch: 0, distance: 10);
    expect(front.position.z, closeTo(-10, 1e-9));
    expect(side.position.x, closeTo(10, 1e-9));
    expect(front.project(const Vec3(0, 0, -11), size, focal), isNull);
    expect(side.project(const Vec3(0, 0, -11), size, focal), isNotNull);
  });

  test('pitch e distância respeitam os limites', () {
    final high = OrbitCamera(pitch: 200, distance: 100000);
    final low = OrbitCamera(pitch: -200, distance: -100);
    expect(high.pitch, 80);
    expect(low.pitch, -10);
    expect(high.distance, lessThanOrEqualTo(high.maxDistance));
    expect(low.distance, greaterThanOrEqualTo(low.minDistance));
  });

  test('ponto atrás da câmera não projeta', () {
    final camera = OrbitCamera(yaw: 0, pitch: 0, distance: 8);
    expect(camera.project(const Vec3(0, 0, -20), size, focal), isNull);
    expect(camera.project(const Vec3(0, 0, 0), size, focal), isNotNull);
  });

  test('fitTo enquadra os oito cantos da caixa', () {
    const bounds = OrbitBounds(Vec3(-2, 0, -3), Vec3(2, 6, 3));
    final camera = OrbitCamera(yaw: 30, pitch: 20).fitTo(
      bounds,
      viewport: size,
      focal: focal,
    );
    expect(camera.target.x, closeTo(0, 1e-9));
    expect(camera.target.y, closeTo(3, 1e-9));
    expect(camera.target.z, closeTo(0, 1e-9));
    expect(camera.distance, greaterThanOrEqualTo(camera.minDistance));
    expect(camera.distance, lessThanOrEqualTo(camera.maxDistance));
    for (final x in [-2.0, 2.0]) {
      for (final y in [0.0, 6.0]) {
        for (final z in [-3.0, 3.0]) {
          final p = camera.project(Vec3(x, y, z), size, focal);
          expect(p, isNotNull, reason: 'canto $x/$y/$z ficou atrás');
          expect(p!.dx, greaterThanOrEqualTo(0));
          expect(p.dx, lessThanOrEqualTo(size.width));
          expect(p.dy, greaterThanOrEqualTo(0));
          expect(p.dy, lessThanOrEqualTo(size.height));
        }
      }
    }
  });
}
