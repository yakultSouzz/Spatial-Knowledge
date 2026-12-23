import 'dart:math' as math;

import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/structure_block.dart';

const double doorDefaultClearance = 1.4;
const double doorDefaultNearDistance = 2.0;
const double roomDoorWidth = 1.0;
const double roomDoorHeight = 2.1;
const double roomDoorNearDistance = 1.5;

class DoorPortal {
  const DoorPortal({
    required this.face,
    required this.center,
    required this.normal,
    required this.outsidePose,
  });

  final BlockFace face;
  final Vec3 center;
  final Vec3 normal;
  final ObserverPose outsidePose;
}

BlockFace? _doorFaceFromBlock(StructureBlock block) {
  final value = block.doorFace;
  if (value == null || !structureDoorFaces.contains(value)) return null;
  return BlockFace.values.byName(value);
}

double _yawForDirection(Vec3 direction) =>
    math.atan2(direction.x, direction.z) * 180 / math.pi;

DoorPortal? doorPortalFor(
  StructureBlock block, {
  double clearance = doorDefaultClearance,
}) {
  final face = _doorFaceFromBlock(block);
  if (face == null) return null;
  final bounds = BlockBounds.fromBlock(block);
  final center = bounds.faceCenter(face);
  final normal = worldFaceNormal(block, face);
  final outside = center + normal * clearance;
  return DoorPortal(
    face: face,
    center: center,
    normal: normal,
    outsidePose: ObserverPose(
      x: outside.x,
      z: outside.z,
      yaw: _yawForDirection(normal),
      pitch: 0,
    ),
  );
}

bool isNearDoor(
  ObserverPose pose,
  StructureBlock block, {
  double maxDistance = doorDefaultNearDistance,
}) {
  final face = _doorFaceFromBlock(block);
  if (face == null) return false;
  final bounds = BlockBounds.fromBlock(block);
  final local = rotateY(
    Vec3(pose.x - block.posX, 0, pose.z - block.posZ),
    -block.rotY,
  );
  final localNormal = localFaceNormal(face);
  final localCenter = switch (face) {
    BlockFace.north => Vec3(0, 0, -bounds.sizeD / 2),
    BlockFace.south => Vec3(0, 0, bounds.sizeD / 2),
    BlockFace.east => Vec3(bounds.sizeW / 2, 0, 0),
    BlockFace.west => Vec3(-bounds.sizeW / 2, 0, 0),
    _ => null,
  };
  if (localCenter == null) return false;
  final offset = local - localCenter;
  final outward = offset.dot(localNormal);
  if (outward < -0.25) return false;
  final dx = offset.x;
  final dz = offset.z;
  return math.sqrt(dx * dx + dz * dz) <= maxDistance;
}

/// Centro da porta na parede interna da sala para a face de entrada.
Vec3? interiorDoorCenter(
  String? face,
  double width,
  double depth, {
  double height = 0,
}) {
  return switch (face) {
    'north' => Vec3(0, height, -depth / 2),
    'south' => Vec3(0, height, depth / 2),
    'east' => Vec3(width / 2, height, 0),
    'west' => Vec3(-width / 2, height, 0),
    _ => null,
  };
}

/// Proximidade do observador à porta interna, exigindo o lado de dentro da
/// sala (dentro dos limites de [width] × [depth]).
bool isNearInteriorDoor(
  double x,
  double z, {
  required String? face,
  required double width,
  required double depth,
  double maxDistance = roomDoorNearDistance,
}) {
  final center = interiorDoorCenter(face, width, depth);
  if (center == null) return false;
  if (x < -width / 2 ||
      x > width / 2 ||
      z < -depth / 2 ||
      z > depth / 2) {
    return false;
  }
  final dx = x - center.x;
  final dz = z - center.z;
  return math.sqrt(dx * dx + dz * dz) <= maxDistance;
}
