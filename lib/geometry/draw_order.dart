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

List<StructureDrawPrimitive> orderStructurePrimitives({
  required Iterable<StructureBlock> blocks,
  required ViewCamera camera,
  required Offset? Function(Vec3 point) project,
}) {
  final items = <StructureDrawPrimitive>[];
  final footprints = Map<StructureBlock, OrbitBounds>.identity();
  OrbitBounds footprint(StructureBlock block) {
    final cached = footprints[block];
    if (cached != null) return cached;
    final bounds = boundsForBlocks([block]);
    footprints[block] = bounds;
    return bounds;
  }
  bool restsOn(StructureBlock top, StructureBlock bottom) {
    final bottomTop = bottom.posY + bottom.sizeH;
    if ((top.posY - bottomTop).abs() > _touchEpsilon) return false;
    final topBounds = footprint(top);
    final bottomBounds = footprint(bottom);
    final overlapX =
        math.min(topBounds.max.x, bottomBounds.max.x) -
        math.max(topBounds.min.x, bottomBounds.min.x);
    final overlapZ =
        math.min(topBounds.max.z, bottomBounds.max.z) -
        math.max(topBounds.min.z, bottomBounds.min.z);
    return overlapX > _touchEpsilon && overlapZ > _touchEpsilon;
  }
  var order = 0;
  for (final block in blocks) {
    if (block.shape == 'box') {
      for (final face in boxOuterFaces(block)) {
        if (face.partType == 'piece_floor') continue;
        final center = face.center;
        if (!isFaceFrontFacing(face.normal, center, camera.position)) {
          continue;
        }
        if (project(center) == null) continue;
        items.add(
          StructureDrawPrimitive(
            block: block,
            depth: camera.viewPoint(center).z,
            order: order++,
            face: face,
          ),
        );
      }
      continue;
    }
    final mesh = shapeMeshFor(block);
    for (final triangle in mesh.triangles) {
      final center = triangle.center;
      if (!isFaceFrontFacing(
        triangle.normal,
        center,
        camera.position,
      )) {
        continue;
      }
      if (project(center) == null) continue;
      items.add(
        StructureDrawPrimitive(
          block: block,
          depth: camera.viewPoint(center).z,
          order: order++,
          triangle: triangle,
        ),
      );
    }
  }
  items.sort((a, b) {
    final delta = b.depth - a.depth;
    if (delta.abs() > _depthTieEpsilon) return delta > 0 ? 1 : -1;
    if (restsOn(a.block, b.block)) return 1;
    if (restsOn(b.block, a.block)) return -1;
    return a.order.compareTo(b.order);
  });
  return items;
}
