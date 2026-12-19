import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/shape_meshes.dart';
import 'package:ske/models/structure_block.dart';

const double _depthTieEpsilon = 1e-5;
const double _touchEpsilon = 1e-4;

class StructureDrawPrimitive {
  const StructureDrawPrimitive({
    required this.block,
    required this.depth,
    required this.order,
    this.face,
    this.triangle,
  });

  final StructureBlock block;
  final double depth;
  final int order;
  final OuterFace? face;
  final ShapeMeshTriangle? triangle;
}

double _averageViewDepth(OrbitCamera camera, Iterable<Vec3> points) {
  var sum = 0.0;
  var count = 0;
  for (final point in points) {
    sum += camera.viewPoint(point).z;
    count++;
  }
  return count == 0 ? 0 : sum / count;
}

bool _restsOn(StructureBlock top, StructureBlock bottom) {
  final bottomTop = bottom.posY + bottom.sizeH;
  if ((top.posY - bottomTop).abs() > _touchEpsilon) return false;
  final topBounds = boundsForBlocks([top]);
  final bottomBounds = boundsForBlocks([bottom]);
  final overlapX =
      math.min(topBounds.max.x, bottomBounds.max.x) -
      math.max(topBounds.min.x, bottomBounds.min.x);
  final overlapZ =
      math.min(topBounds.max.z, bottomBounds.max.z) -
      math.max(topBounds.min.z, bottomBounds.min.z);
  return overlapX > _touchEpsilon && overlapZ > _touchEpsilon;
}

List<StructureDrawPrimitive> orderStructurePrimitives({
  required Iterable<StructureBlock> blocks,
  required OrbitCamera camera,
  required Offset? Function(Vec3 point) project,
}) {
  final items = <StructureDrawPrimitive>[];
  var order = 0;
  for (final block in blocks) {
    if (block.shape == 'box') {
      for (final face in boxOuterFaces(block)) {
        if (face.partType == 'piece_floor') continue;
        if (!isFaceFrontFacing(face.normal, face.center, camera.position)) {
          continue;
        }
        if (project(face.center) == null) continue;
        items.add(
          StructureDrawPrimitive(
            block: block,
            depth: _averageViewDepth(camera, face.corners),
            order: order++,
            face: face,
          ),
        );
      }
      continue;
    }
    final mesh = shapeMeshFor(block);
    for (final triangle in mesh.triangles) {
      if (!shapeTriangleFrontFacing(triangle, camera.position)) continue;
      if (project(triangle.center) == null) continue;
      items.add(
        StructureDrawPrimitive(
          block: block,
          depth: _averageViewDepth(camera, [
            triangle.a.position,
            triangle.b.position,
            triangle.c.position,
          ]),
          order: order++,
          triangle: triangle,
        ),
      );
    }
  }
  items.sort((a, b) {
    final delta = b.depth - a.depth;
    if (delta.abs() > _depthTieEpsilon) return delta > 0 ? 1 : -1;
    if (_restsOn(a.block, b.block)) return 1;
    if (_restsOn(b.block, a.block)) return -1;
    return a.order.compareTo(b.order);
  });
  return items;
}
