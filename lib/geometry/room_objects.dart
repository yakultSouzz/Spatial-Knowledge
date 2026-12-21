import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/room_object.dart';

const double roomSnapStep = 0.25;
const double roomDepthTieEpsilon = 1e-5;
const double roomNearPlane = 0.05;

class RoomViewCamera {
  const RoomViewCamera({
    required this.x,
    required this.z,
    required this.yaw,
    this.eyeHeight = 1.5,
  });

  final double x;
  final double z;
  final double yaw;
  final double eyeHeight;

  Vec3 viewPoint(Vec3 world) {
    final dx = world.x - x;
    final dz = world.z - z;
    final s = math.sin(yaw);
    final c = math.cos(yaw);
    return Vec3(dx * c + dz * s, world.y - eyeHeight, dx * s - dz * c);
  }

  Offset projectViewPoint(Vec3 view, Size size, double focal) => Offset(
    size.width / 2 + view.x / view.z * focal,
    size.height / 2 - view.y / view.z * focal,
  );
}

double snapToGrid(double value, double step) {
  if (step <= 0) return value;
  return (value / step).roundToDouble() * step;
}

({double x, double z}) clampRoomPosition({
  required double x,
  required double z,
  required double width,
  required double rotationYDeg,
  required double roomWidth,
  required double roomDepth,
}) {
  final rad = rotationYDeg * math.pi / 180;
  final halfW = width / 2;
  final halfX = (halfW * math.cos(rad)).abs();
  final halfZ = (halfW * math.sin(rad)).abs();
  final limX = math.max(0.0, roomWidth / 2 - halfX);
  final limZ = math.max(0.0, roomDepth / 2 - halfZ);
  return (
    x: x.clamp(-limX, limX).toDouble(),
    z: z.clamp(-limZ, limZ).toDouble(),
  );
}

({double x, double z}) snapRoomPosition({
  required double x,
  required double z,
  required double width,
  required double rotationYDeg,
  required double roomWidth,
  required double roomDepth,
  bool snap = true,
  double step = roomSnapStep,
}) {
  final sx = snap ? snapToGrid(x, step) : x;
  final sz = snap ? snapToGrid(z, step) : z;
  return clampRoomPosition(
    x: sx,
    z: sz,
    width: width,
    rotationYDeg: rotationYDeg,
    roomWidth: roomWidth,
    roomDepth: roomDepth,
  );
}

List<Vec3> roomObjectQuad(
  RoomObject object, {
  required double aspect,
}) {
  return roomObjectQuadFrom(
    x: object.x,
    y: object.y,
    z: object.z,
    width: object.heightM * aspect,
    height: object.heightM,
    rotationYDeg: object.rotationYDeg,
  );
}

List<Vec3> roomObjectQuadBillboard(
  RoomObject object, {
  required double aspect,
  required RoomViewCamera camera,
}) {
  final vx = camera.x - object.x;
  final vz = camera.z - object.z;
  final rotationDeg = vx == 0 && vz == 0
      ? 0.0
      : math.atan2(vx, vz) * 180 / math.pi;
  return roomObjectQuadFrom(
    x: object.x,
    y: object.y,
    z: object.z,
    width: object.heightM * aspect,
    height: object.heightM,
    rotationYDeg: rotationDeg,
  );
}

List<Vec3> _objectQuadFor(
  RoomObject object, {
  required double aspect,
  required RoomViewCamera camera,
}) {
  return object.billboard
      ? roomObjectQuadBillboard(object, aspect: aspect, camera: camera)
      : roomObjectQuad(object, aspect: aspect);
}

List<Vec3> roomObjectQuadFrom({
  required double x,
  required double y,
  required double z,
  required double width,
  required double height,
  double rotationYDeg = 0,
}) {
  final rad = rotationYDeg * math.pi / 180;
  final c = math.cos(rad);
  final s = math.sin(rad);
  final right = Vec3(c, 0, -s);
  final up = const Vec3(0, 1, 0);
  final center = Vec3(x, y, z);
  final half = right * (width / 2);
  final bottomLeft = center - half;
  final bottomRight = center + half;
  return [
    bottomLeft,
    bottomRight,
    bottomRight + up * height,
    bottomLeft + up * height,
  ];
}

double _averageViewDepth(RoomViewCamera camera, List<Vec3> corners) {
  var sum = 0.0;
  for (final corner in corners) {
    sum += camera.viewPoint(corner).z;
  }
  return sum / corners.length;
}

List<RoomObject> orderRoomObjects(
  Iterable<RoomObject> objects, {
  required RoomViewCamera camera,
  required double Function(RoomObject object) aspectOf,
}) {
  final items = objects.toList();
  final entries = <({RoomObject object, double depth, int index})>[];
  for (var i = 0; i < items.length; i++) {
    final object = items[i];
    entries.add((
      object: object,
      depth: _averageViewDepth(
        camera,
        _objectQuadFor(
          object,
          aspect: aspectOf(object),
          camera: camera,
        ),
      ),
      index: i,
    ));
  }
  entries.sort((a, b) {
    final delta = b.depth - a.depth;
    if (delta.abs() > roomDepthTieEpsilon) return delta > 0 ? 1 : -1;
    final layerDelta = a.object.layer.compareTo(b.object.layer);
    if (layerDelta != 0) return layerDelta;
    final idA = a.object.id ?? a.index;
    final idB = b.object.id ?? b.index;
    return idA.compareTo(idB);
  });
  return [for (final entry in entries) entry.object];
}

List<Vec3> _clipNear(List<Vec3> polygon, double near) {
  final result = <Vec3>[];
  for (var i = 0; i < polygon.length; i++) {
    final a = polygon[i];
    final b = polygon[(i + 1) % polygon.length];
    final aIn = a.z >= near;
    final bIn = b.z >= near;
    if (aIn) result.add(a);
    if (aIn != bIn) {
      final t = (near - a.z) / (b.z - a.z);
      result.add(
        Vec3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, near),
      );
    }
  }
  return result;
}

bool _pointInPolygon(Offset point, List<Offset> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    final crosses =
        ((a.dy > point.dy) != (b.dy > point.dy)) &&
        (point.dx <
            (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx);
    if (crosses) inside = !inside;
  }
  return inside;
}

RoomObject? hitTestRoomObjects(
  Iterable<RoomObject> objects, {
  required Offset point,
  required RoomViewCamera camera,
  required Size size,
  required double focal,
  required double Function(RoomObject object) aspectOf,
  double near = roomNearPlane,
}) {
  RoomObject? best;
  double? bestDepth;
  for (final object in objects) {
    final quad = _objectQuadFor(
      object,
      aspect: aspectOf(object),
      camera: camera,
    );
    final viewQuad = [for (final corner in quad) camera.viewPoint(corner)];
    final clipped = _clipNear(viewQuad, near);
    if (clipped.length < 3) continue;
    final polygon = [
      for (final vertex in clipped) camera.projectViewPoint(vertex, size, focal),
    ];
    if (!_pointInPolygon(point, polygon)) continue;
    final depth = _averageViewDepth(camera, quad);
    if (bestDepth == null ||
        depth < bestDepth - roomDepthTieEpsilon ||
        ((depth - bestDepth).abs() <= roomDepthTieEpsilon &&
            object.layer > (best?.layer ?? -1))) {
      best = object;
      bestDepth = depth;
    }
  }
  return best;
}
