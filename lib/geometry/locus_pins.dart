import 'dart:ui';

import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/room_objects.dart';
import 'package:ske/models/room_object.dart';

Offset? projectLocusPin({
  required RoomObject object,
  required double aspect,
  required RoomViewCamera camera,
  required Size size,
  required double focal,
  double liftM = 0.08,
}) {
  final quad = object.billboard
      ? roomObjectQuadBillboard(object, aspect: aspect, camera: camera)
      : roomObjectQuad(object, aspect: aspect);
  final topLeft = quad[3];
  final topRight = quad[2];
  final topCenter = Vec3(
    (topLeft.x + topRight.x) / 2,
    (topLeft.y + topRight.y) / 2 + liftM,
    (topLeft.z + topRight.z) / 2,
  );
  final view = camera.viewPoint(topCenter);
  if (view.z < roomNearPlane) return null;
  return camera.projectViewPoint(view, size, focal);
}
