import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/shape_meshes.dart';
import 'package:ske/models/structure_block.dart';

ShapeMeshVertex _vertex(ShapeMesh mesh, String part, double u, double v) {
  return mesh.triangles
      .where((triangle) => triangle.part == part)
      .expand((triangle) => triangle.vertices)
      .where(
        (vertex) =>
            (vertex.uv.dx - u).abs() < 1e-6 && (vertex.uv.dy - v).abs() < 1e-6,
      )
      .reduce((a, b) => a.position.z < b.position.z ? a : b);
}

void main() {
  StructureBlock block(String shape) => StructureBlock(
    structureId: 1,
    shape: shape,
    posY: 2,
    sizeW: 4,
    sizeD: 4,
    sizeH: 4,
  );

  test('malhas têm contagem esperada de triângulos e vértices', () {
    final cases = <String, int>{
      'cylinder': 96,
      'cone': 48,
      'sphere': 528,
      'plane': 2,
    };
    for (final entry in cases.entries) {
      final mesh = shapeMeshFor(block(entry.key));
      expect(mesh.triangles.length, entry.value, reason: entry.key);
      expect(mesh.vertexCount, entry.value * 3, reason: entry.key);
    }
  });

  test('partes das malhas cobrem lateral, tampas e base', () {
    final cylinder = shapeMeshFor(block('cylinder'));
    final parts = cylinder.triangles.map((triangle) => triangle.part).toSet();
    expect(
      parts,
      containsAll(<String>[
        'shape_cylinder_side',
        'shape_cylinder_top',
        'shape_cylinder_bottom',
      ]),
    );
    final cone = shapeMeshFor(block('cone'));
    expect(
      cone.triangles.map((triangle) => triangle.part).toSet(),
      containsAll(<String>['shape_cone_side', 'shape_cone_base']),
    );
  });

  test('normais apontam para fora', () {
    final cylinder = shapeMeshFor(block('cylinder'));
    for (final vertex
        in cylinder.triangles
            .where((triangle) => triangle.part == 'shape_cylinder_side')
            .expand((triangle) => triangle.vertices)) {
      final radial = Vec3(vertex.position.x, 0, vertex.position.z).normalized();
      expect(vertex.normal.dot(radial), greaterThan(0));
    }
    final sphere = shapeMeshFor(block('sphere'));
    final center = Vec3(0, 4, 0);
    for (final vertex in sphere.triangles.expand(
      (triangle) => triangle.vertices,
    )) {
      expect(vertex.normal.dot(vertex.position - center), greaterThan(0));
    }
    final plane = shapeMeshFor(block('plane'));
    for (final vertex in plane.triangles.expand(
      (triangle) => triangle.vertices,
    )) {
      expect(vertex.normal.z, closeTo(-1, 1e-9));
    }
  });

  test('UV fica dentro de 0..1', () {
    for (final shape in ['cylinder', 'cone', 'sphere', 'plane']) {
      for (final vertex in shapeMeshFor(
        block(shape),
      ).triangles.expand((triangle) => triangle.vertices)) {
        expect(vertex.uv.dx, greaterThanOrEqualTo(0));
        expect(vertex.uv.dx, lessThanOrEqualTo(1));
        expect(vertex.uv.dy, greaterThanOrEqualTo(0));
        expect(vertex.uv.dy, lessThanOrEqualTo(1));
      }
    }
  });

  test('UV de fora cresce para a direita e para baixo', () {
    final camera = OrbitCamera(
      yaw: 0,
      pitch: 0,
      distance: 20,
      target: const Vec3(0, 4, 0),
    );
    const size = Size(800, 600);
    const focal = 600.0;
    Offset? project(Vec3 point) => camera.project(point, size, focal);

    final cylinder = shapeMeshFor(block('cylinder'));
    final cU0Top = _vertex(cylinder, 'shape_cylinder_side', 0, 0);
    final cU1Top = _vertex(cylinder, 'shape_cylinder_side', 1 / 24, 0);
    final cU0Bottom = _vertex(cylinder, 'shape_cylinder_side', 0, 1);
    final cTop = project(cU0Top.position)!;
    final cRight = project(cU1Top.position)!;
    final cBottom = project(cU0Bottom.position)!;
    expect(cRight.dx, greaterThan(cTop.dx), reason: 'u cilindro espelhado');
    expect(cBottom.dy, greaterThan(cTop.dy), reason: 'v cilindro invertido');

    final sphere = shapeMeshFor(block('sphere'));
    final sU0 = _vertex(sphere, 'shape_sphere', 0, 1 / 12);
    final sU1 = _vertex(sphere, 'shape_sphere', 1 / 24, 1 / 12);
    final sDown = _vertex(sphere, 'shape_sphere', 0, 2 / 12);
    final sTop = project(sU0.position)!;
    final sRight = project(sU1.position)!;
    final sBottom = project(sDown.position)!;
    expect(sRight.dx, greaterThan(sTop.dx), reason: 'u esfera espelhado');
    expect(sBottom.dy, greaterThan(sTop.dy), reason: 'v esfera invertido');

    final plane = shapeMeshFor(block('plane'));
    final pTopLeft = _vertex(plane, 'shape_plane', 0, 0);
    final pTopRight = _vertex(plane, 'shape_plane', 1, 0);
    final pBottomLeft = _vertex(plane, 'shape_plane', 0, 1);
    final pTop = project(pTopLeft.position)!;
    final pRight = project(pTopRight.position)!;
    final pBottom = project(pBottomLeft.position)!;
    expect(pRight.dx, greaterThan(pTop.dx), reason: 'u plano espelhado');
    expect(pBottom.dy, greaterThan(pTop.dy), reason: 'v plano invertido');
  });

  test('hit-test encontra só triângulos da forma projetada', () {
    final mesh = shapeMeshFor(block('cylinder'));
    final camera = OrbitCamera(
      yaw: 0,
      pitch: 0,
      distance: 20,
      target: const Vec3(0, 4, 0),
    );
    const size = Size(800, 600);
    const focal = 600.0;
    Offset? project(Vec3 point) => camera.project(point, size, focal);
    final front = mesh.triangles.firstWhere(
      (triangle) =>
          triangle.part == 'shape_cylinder_side' &&
          shapeTriangleFrontFacing(triangle, camera.position),
    );
    final center = front.center;
    final hit = project(center)!;
    expect(shapeContainsScreenPoint(mesh, hit, project), isTrue);
    expect(
      shapeContainsScreenPoint(mesh, const Offset(5, 5), project),
      isFalse,
    );
  });

  test('culling mantém só triângulos voltados para a câmera', () {
    final mesh = shapeMeshFor(block('cylinder'));
    final camera = OrbitCamera(
      yaw: 0,
      pitch: 0,
      distance: 20,
      target: const Vec3(0, 4, 0),
    );
    final visible = mesh.triangles
        .where(
          (triangle) => shapeTriangleFrontFacing(triangle, camera.position),
        )
        .toList();
    expect(visible, isNotEmpty);
    expect(visible.length, lessThan(mesh.triangles.length));
    expect(
      visible.every((triangle) => triangle.part == 'shape_cylinder_side'),
      isTrue,
    );
  });

  test('blocos são ordenados do mais distante para o mais perto', () {
    final camera = OrbitCamera(
      yaw: 0,
      pitch: 0,
      distance: 20,
      target: Vec3.zero,
    );
    final near = StructureBlock(
      structureId: 1,
      shape: 'sphere',
      posZ: -2,
      sizeW: 2,
      sizeD: 2,
      sizeH: 2,
    );
    final far = StructureBlock(
      structureId: 1,
      shape: 'cone',
      posZ: 2,
      sizeW: 2,
      sizeD: 2,
      sizeH: 2,
    );
    expect(sortShapeBlocksByDepth([near, far], camera.position), [far, near]);
  });
}
