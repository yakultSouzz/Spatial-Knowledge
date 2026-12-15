import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';

const int shapeSegments = 24;
const int sphereRings = 12;

class ShapeMeshVertex {
  const ShapeMeshVertex({
    required this.position,
    required this.normal,
    required this.uv,
  });

  final Vec3 position;
  final Vec3 normal;
  final Offset uv;
}

class ShapeMeshTriangle {
  const ShapeMeshTriangle(this.a, this.b, this.c, this.part);

  final ShapeMeshVertex a;
  final ShapeMeshVertex b;
  final ShapeMeshVertex c;
  final String part;

  List<ShapeMeshVertex> get vertices => [a, b, c];

  Vec3 get center => Vec3(
    (a.position.x + b.position.x + c.position.x) / 3,
    (a.position.y + b.position.y + c.position.y) / 3,
    (a.position.z + b.position.z + c.position.z) / 3,
  );

  Vec3 get normal => Vec3(
    (a.normal.x + b.normal.x + c.normal.x) / 3,
    (a.normal.y + b.normal.y + c.normal.y) / 3,
    (a.normal.z + b.normal.z + c.normal.z) / 3,
  ).normalized();
}

class ShapeMesh {
  const ShapeMesh(this.triangles);

  final List<ShapeMeshTriangle> triangles;

  int get vertexCount => triangles.length * 3;
}

Vec3 shapeBlockCenter(StructureBlock block) =>
    Vec3(block.posX, block.posY + block.sizeH / 2, block.posZ);

bool shapeTriangleFrontFacing(ShapeMeshTriangle triangle, Vec3 cameraPos) =>
    isFaceFrontFacing(triangle.normal, triangle.center, cameraPos);

bool shapeTriangleContainsScreenPoint(
  ShapeMeshTriangle triangle,
  Offset point,
  Offset? Function(Vec3) project,
) {
  final a = project(triangle.a.position);
  final b = project(triangle.b.position);
  final c = project(triangle.c.position);
  if (a == null || b == null || c == null) return false;
  final ab =
      (b.dx - a.dx) * (point.dy - a.dy) - (b.dy - a.dy) * (point.dx - a.dx);
  final bc =
      (c.dx - b.dx) * (point.dy - b.dy) - (c.dy - b.dy) * (point.dx - b.dx);
  final ca =
      (a.dx - c.dx) * (point.dy - c.dy) - (a.dy - c.dy) * (point.dx - c.dx);
  return (ab >= 0 && bc >= 0 && ca >= 0) || (ab <= 0 && bc <= 0 && ca <= 0);
}

bool shapeContainsScreenPoint(
  ShapeMesh mesh,
  Offset point,
  Offset? Function(Vec3) project,
) => mesh.triangles.any(
  (triangle) => shapeTriangleContainsScreenPoint(triangle, point, project),
);

List<StructureBlock> sortShapeBlocksByDepth(
  Iterable<StructureBlock> blocks,
  Vec3 cameraPos,
) {
  final ordered = blocks.toList();
  ordered.sort(
    (a, b) =>
        shapeBlockCenter(b)
            .distanceTo(cameraPos)
            .compareTo(shapeBlockCenter(a).distanceTo(cameraPos)),
  );
  return ordered;
}

ShapeMesh shapeMeshFor(StructureBlock block) => switch (block.shape) {
  'cylinder' => cylinderMesh(block),
  'cone' => coneMesh(block),
  'sphere' => sphereMesh(block),
  'plane' => planeMesh(block),
  _ => const ShapeMesh(<ShapeMeshTriangle>[]),
};

ShapeMesh cylinderMesh(StructureBlock block) {
  final triangles = <ShapeMeshTriangle>[];
  final rx = math.max(block.sizeW / 2, 1e-6);
  final rz = math.max(block.sizeD / 2, 1e-6);
  final baseY = 0.0;
  final topY = block.sizeH;
  Vec3 sidePoint(double theta, double v) => Vec3(
    rx * math.sin(theta),
    baseY + (topY - baseY) * (1 - v),
    -rz * math.cos(theta),
  );
  Vec3 sideNormal(double theta) =>
      Vec3(math.sin(theta) / rx, 0, -math.cos(theta) / rz).normalized();

  for (var i = 0; i < shapeSegments; i++) {
    final u0 = i / shapeSegments;
    final u1 = (i + 1) / shapeSegments;
    final theta0 = u0 * math.pi * 2;
    final theta1 = u1 * math.pi * 2;
    final top0 = ShapeMeshVertex(
      position: sidePoint(theta0, 0),
      normal: sideNormal(theta0),
      uv: Offset(u0, 0),
    );
    final top1 = ShapeMeshVertex(
      position: sidePoint(theta1, 0),
      normal: sideNormal(theta1),
      uv: Offset(u1, 0),
    );
    final bottom0 = ShapeMeshVertex(
      position: sidePoint(theta0, 1),
      normal: sideNormal(theta0),
      uv: Offset(u0, 1),
    );
    final bottom1 = ShapeMeshVertex(
      position: sidePoint(theta1, 1),
      normal: sideNormal(theta1),
      uv: Offset(u1, 1),
    );
    triangles.add(
      ShapeMeshTriangle(top0, top1, bottom1, 'shape_cylinder_side'),
    );
    triangles.add(
      ShapeMeshTriangle(top0, bottom1, bottom0, 'shape_cylinder_side'),
    );
  }

  Vec3 local(double u, double y) =>
      Vec3(rx * math.sin(u * math.pi * 2), y, -rz * math.cos(u * math.pi * 2));
  Offset capUv(Vec3 point) =>
      Offset((point.x / rx + 1) / 2, (point.z / rz + 1) / 2);
  for (var i = 0; i < shapeSegments; i++) {
    final u0 = i / shapeSegments;
    final u1 = (i + 1) / shapeSegments;
    final p0 = local(u0, topY);
    final p1 = local(u1, topY);
    final center = ShapeMeshVertex(
      position: Vec3(0, topY, 0),
      normal: const Vec3(0, 1, 0),
      uv: const Offset(0.5, 0.5),
    );
    triangles.add(
      ShapeMeshTriangle(
        center,
        ShapeMeshVertex(
          position: p0,
          normal: const Vec3(0, 1, 0),
          uv: capUv(p0),
        ),
        ShapeMeshVertex(
          position: p1,
          normal: const Vec3(0, 1, 0),
          uv: capUv(p1),
        ),
        'shape_cylinder_top',
      ),
    );
    final b0 = local(u0, baseY);
    final b1 = local(u1, baseY);
    triangles.add(
      ShapeMeshTriangle(
        ShapeMeshVertex(
          position: Vec3(0, baseY, 0),
          normal: const Vec3(0, -1, 0),
          uv: const Offset(0.5, 0.5),
        ),
        ShapeMeshVertex(
          position: b1,
          normal: const Vec3(0, -1, 0),
          uv: capUv(b1),
        ),
        ShapeMeshVertex(
          position: b0,
          normal: const Vec3(0, -1, 0),
          uv: capUv(b0),
        ),
        'shape_cylinder_bottom',
      ),
    );
  }
  return _oriented(block, triangles);
}

ShapeMesh coneMesh(StructureBlock block) {
  final triangles = <ShapeMeshTriangle>[];
  final rx = math.max(block.sizeW / 2, 1e-6);
  final rz = math.max(block.sizeD / 2, 1e-6);
  final baseY = 0.0;
  final topY = block.sizeH;
  Vec3 basePoint(double theta) =>
      Vec3(rx * math.sin(theta), baseY, -rz * math.cos(theta));
  Vec3 sideNormal(double theta) => Vec3(
    block.sizeH * rz * math.sin(theta),
    rx * rz,
    -block.sizeH * rx * math.cos(theta),
  ).normalized();

  for (var i = 0; i < shapeSegments; i++) {
    final u0 = i / shapeSegments;
    final u1 = (i + 1) / shapeSegments;
    final theta0 = u0 * math.pi * 2;
    final theta1 = u1 * math.pi * 2;
    final mid = (theta0 + theta1) / 2;
    triangles.add(
      ShapeMeshTriangle(
        ShapeMeshVertex(
          position: Vec3(0, topY, 0),
          normal: sideNormal(mid),
          uv: Offset((u0 + u1) / 2, 0),
        ),
        ShapeMeshVertex(
          position: basePoint(theta1),
          normal: sideNormal(theta1),
          uv: Offset(u1, 1),
        ),
        ShapeMeshVertex(
          position: basePoint(theta0),
          normal: sideNormal(theta0),
          uv: Offset(u0, 1),
        ),
        'shape_cone_side',
      ),
    );
  }

  Offset capUv(Vec3 point) =>
      Offset((point.x / rx + 1) / 2, (point.z / rz + 1) / 2);
  for (var i = 0; i < shapeSegments; i++) {
    final u0 = i / shapeSegments;
    final u1 = (i + 1) / shapeSegments;
    final p0 = basePoint(u0 * math.pi * 2);
    final p1 = basePoint(u1 * math.pi * 2);
    triangles.add(
      ShapeMeshTriangle(
        ShapeMeshVertex(
          position: Vec3(0, baseY, 0),
          normal: const Vec3(0, -1, 0),
          uv: const Offset(0.5, 0.5),
        ),
        ShapeMeshVertex(
          position: p1,
          normal: const Vec3(0, -1, 0),
          uv: capUv(p1),
        ),
        ShapeMeshVertex(
          position: p0,
          normal: const Vec3(0, -1, 0),
          uv: capUv(p0),
        ),
        'shape_cone_base',
      ),
    );
  }
  return _oriented(block, triangles);
}

ShapeMesh sphereMesh(StructureBlock block) {
  final triangles = <ShapeMeshTriangle>[];
  final rx = math.max(block.sizeW / 2, 1e-6);
  final ry = math.max(block.sizeH / 2, 1e-6);
  final rz = math.max(block.sizeD / 2, 1e-6);
  final centerY = block.sizeH / 2;

  ShapeMeshVertex vertex(int segment, int ring) {
    final u = segment / shapeSegments;
    final v = ring / sphereRings;
    final theta = u * math.pi * 2;
    final phi = v * math.pi;
    final sinPhi = math.sin(phi);
    return ShapeMeshVertex(
      position: Vec3(
        rx * sinPhi * math.sin(theta),
        centerY + ry * math.cos(phi),
        -rz * sinPhi * math.cos(theta),
      ),
      normal: Vec3(
        sinPhi * math.sin(theta) / rx,
        math.cos(phi) / ry,
        -sinPhi * math.cos(theta) / rz,
      ).normalized(),
      uv: Offset(u, v),
    );
  }

  for (var band = 0; band < sphereRings; band++) {
    for (var segment = 0; segment < shapeSegments; segment++) {
      final a = vertex(segment, band);
      final b = vertex(segment + 1, band);
      final c = vertex(segment + 1, band + 1);
      final d = vertex(segment, band + 1);
      if (band == 0) {
        triangles.add(ShapeMeshTriangle(a, c, d, 'shape_sphere'));
      } else if (band == sphereRings - 1) {
        triangles.add(ShapeMeshTriangle(a, b, d, 'shape_sphere'));
      } else {
        triangles.add(ShapeMeshTriangle(a, b, c, 'shape_sphere'));
        triangles.add(ShapeMeshTriangle(a, c, d, 'shape_sphere'));
      }
    }
  }
  return _oriented(block, triangles);
}

ShapeMesh planeMesh(StructureBlock block) {
  final half = block.sizeW / 2;
  final baseY = 0.0;
  final topY = block.sizeH;
  final normal = rotateY(const Vec3(0, 0, -1), block.rotY).normalized();
  ShapeMeshVertex corner(Vec3 local, Offset uv) => ShapeMeshVertex(
    position:
        rotateY(local, block.rotY) + Vec3(block.posX, block.posY, block.posZ),
    normal: normal,
    uv: uv,
  );
  final topLeft = corner(Vec3(-half, topY, 0), const Offset(0, 0));
  final topRight = corner(Vec3(half, topY, 0), const Offset(1, 0));
  final bottomRight = corner(Vec3(half, baseY, 0), const Offset(1, 1));
  final bottomLeft = corner(Vec3(-half, baseY, 0), const Offset(0, 1));
  return ShapeMesh(<ShapeMeshTriangle>[
    ShapeMeshTriangle(topLeft, topRight, bottomRight, 'shape_plane'),
    ShapeMeshTriangle(topLeft, bottomRight, bottomLeft, 'shape_plane'),
  ]);
}

ShapeMesh _oriented(StructureBlock block, List<ShapeMeshTriangle> triangles) {
  final offset = Vec3(block.posX, block.posY, block.posZ);
  final oriented = <ShapeMeshTriangle>[];
  for (final triangle in triangles) {
    ShapeMeshVertex place(ShapeMeshVertex vertex) => ShapeMeshVertex(
      position: rotateY(vertex.position, block.rotY) + offset,
      normal: rotateY(vertex.normal, block.rotY).normalized(),
      uv: vertex.uv,
    );
    oriented.add(
      ShapeMeshTriangle(
        place(triangle.a),
        place(triangle.b),
        place(triangle.c),
        triangle.part,
      ),
    );
  }
  return ShapeMesh(oriented);
}
