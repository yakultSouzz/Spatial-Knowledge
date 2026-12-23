import 'dart:math' as math;

import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/geometry/walk_world.dart';
import 'package:ske/models/structure_block.dart';

const double doorDefaultClearance = 1.4;
const double doorDefaultNearDistance = 2.0;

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
