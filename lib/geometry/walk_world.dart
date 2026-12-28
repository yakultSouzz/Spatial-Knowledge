import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';

const double walkEyeHeight = 1.6;
const double walkObserverRadius = 0.3;
const double walkBlockBaseHeight = 2.0;
const double walkDefaultStep = 1.0;
const double walkDefaultTurn = 15.0;
const double walkLookYawSpeed = 0.35;
const double walkLookPitchSpeed = 0.25;
const double walkHighSensitivityFactor = 1.75;
const double walkMinPitch = -20.0;
const double walkMaxPitch = 35.0;
const double walkDefaultFov = 70.0;
const double walkDefaultNear = 0.05;
const double walkDefaultDrawDistance = 300.0;
const double walkDefaultGridRadius = 60.0;
const double walkDefaultGridSpacing = 1.0;
const int walkDefaultGridMajorEvery = 10;
const int walkDefaultGridMaxLines = 600;

/// Pose imutável do observador. A altura dos olhos fica fora da pose porque é
/// fixa em [walkEyeHeight] e não deve ser persistida como estado de navegação.
class ObserverPose {
  const ObserverPose({
    this.x = 0,
    this.z = 0,
    this.yaw = 0,
    this.pitch = 0,
  });

  final double x;
  final double z;
  final double yaw;
  final double pitch;

  ObserverPose copyWith({double? x, double? z, double? yaw, double? pitch}) {
    return ObserverPose(
      x: x ?? this.x,
      z: z ?? this.z,
      yaw: yaw ?? this.yaw,
      pitch: pitch ?? this.pitch,
    );
  }

  String get debugLabel =>
      'x=${x.toStringAsFixed(2)};z=${z.toStringAsFixed(2)};'
      'yaw=${yaw.toStringAsFixed(1)};pitch=${pitch.toStringAsFixed(1)}';

  @override
  String toString() => 'ObserverPose($debugLabel)';
}

/// Câmera em primeira pessoa com a mesma superfície de projeção da órbita.
class WalkCamera implements ViewCamera {
  WalkCamera({
    required ObserverPose pose,
    this.fov = walkDefaultFov,
    this.near = walkDefaultNear,
  }) : pose = pose.copyWith(
         pitch: pose.pitch.clamp(walkMinPitch, walkMaxPitch).toDouble(),
       );

  final ObserverPose pose;
  final double fov;
  @override
  final double near;

  double get yawRad => pose.yaw * math.pi / 180;
  double get pitchRad => pose.pitch * math.pi / 180;

  @override
  Vec3 get position => Vec3(pose.x, walkEyeHeight, pose.z);

  Vec3 get forward => Vec3(
    math.sin(yawRad) * math.cos(pitchRad),
    math.sin(pitchRad),
    math.cos(yawRad) * math.cos(pitchRad),
  ).normalized();

  Vec3 get right => Vec3(math.cos(yawRad), 0, -math.sin(yawRad)).normalized();

  Vec3 get up => forward.cross(right).normalized();

  WalkCamera copyWith({
    ObserverPose? pose,
    double? fov,
    double? near,
  }) {
    return WalkCamera(
      pose: pose ?? this.pose,
      fov: fov ?? this.fov,
      near: near ?? this.near,
    );
  }

  @override
  Vec3 viewPoint(Vec3 point) => viewDirection(point - position);

  @override
  Vec3 viewDirection(Vec3 value) =>
      Vec3(value.dot(right), value.dot(up), value.dot(forward));

  @override
  Offset? project(Vec3 point, Size viewport, double focal) {
    final view = viewPoint(point);
    if (view.z < near) return null;
    return Offset(
      viewport.width / 2 + view.x / view.z * focal,
      viewport.height / 2 - view.y / view.z * focal,
    );
  }
}

class _Push {
  const _Push(this.dx, this.dz);
  final double dx;
  final double dz;
}

/// Mundo físico mínimo do modo Andar: colisão circular contra a pegada dos
/// blocos e movimento com deslizamento.
class WalkWorld {
  WalkWorld(
    Iterable<StructureBlock> blocks, {
    this.observerRadius = walkObserverRadius,
    this.obstacleBaseHeight = walkBlockBaseHeight,
  }) : blocks = List<StructureBlock>.unmodifiable(blocks);

  final List<StructureBlock> blocks;
  final double observerRadius;
  final double obstacleBaseHeight;

  bool blocksAt(double x, double z) {
    for (final block in blocks) {
      if (block.posY >= obstacleBaseHeight - 1e-9) continue;
      if (_pushOut(x, z, block) != null) return true;
    }
    return false;
  }

  bool blocksPose(ObserverPose pose) => blocksAt(pose.x, pose.z);

  ObserverPose stepForward(
    ObserverPose pose, [
    double distance = walkDefaultStep,
  ]) => _move(pose, distance);

  ObserverPose stepBack(
    ObserverPose pose, [
    double distance = walkDefaultStep,
  ]) => _move(pose, -distance);

  ObserverPose stepStrafe(
    ObserverPose pose, [
    double distance = walkDefaultStep,
  ]) {
    final yawRad = pose.yaw * math.pi / 180;
    return _moveVector(
      pose,
      math.cos(yawRad) * distance,
      -math.sin(yawRad) * distance,
      distance.abs(),
    );
  }

  ObserverPose turn(
    ObserverPose pose, [
    double yawDelta = walkDefaultTurn,
  ]) => pose.copyWith(yaw: pose.yaw + yawDelta);

  ObserverPose _move(ObserverPose pose, double forward) {
    final yawRad = pose.yaw * math.pi / 180;
    return _moveVector(
      pose,
      math.sin(yawRad) * forward,
      math.cos(yawRad) * forward,
      forward.abs(),
    );
  }

  ObserverPose _moveVector(
    ObserverPose pose,
    double totalX,
    double totalZ,
    double distance,
  ) {
    if (distance < 1e-9) return pose;
    final steps = math.max(1, (distance / 0.05).ceil());
    final stepX = totalX / steps;
    final stepZ = totalZ / steps;
    var x = pose.x;
    var z = pose.z;
    for (var i = 0; i < steps; i++) {
      x += stepX;
      z += stepZ;
      for (var pass = 0; pass < 4; pass++) {
        var pushed = false;
        for (final block in blocks) {
          if (block.posY >= obstacleBaseHeight - 1e-9) continue;
          final push = _pushOut(x, z, block);
          if (push == null) continue;
          x += push.dx;
          z += push.dz;
          pushed = true;
        }
        if (!pushed) break;
      }
    }
    return pose.copyWith(x: x, z: z);
  }

  _Push? _pushOut(double x, double z, StructureBlock block) {
    final bounds = BlockBounds.fromBlock(block);
    final halfW = bounds.sizeW / 2;
    final halfD = bounds.sizeD / 2;
    final local = rotateY(
      Vec3(x - bounds.posX, 0, z - bounds.posZ),
      -bounds.rotY,
    );
    final closestX = local.x.clamp(-halfW, halfW).toDouble();
    final closestZ = local.z.clamp(-halfD, halfD).toDouble();
    var dx = local.x - closestX;
    var dz = local.z - closestZ;
    final distanceSquared = dx * dx + dz * dz;
    final radiusSquared = observerRadius * observerRadius;
    if (distanceSquared >= radiusSquared) return null;
    if (distanceSquared > 1e-12) {
      final distance = math.sqrt(distanceSquared);
      final push = observerRadius - distance + 1e-6;
      dx = dx / distance * push;
      dz = dz / distance * push;
    } else {
      final toLeft = local.x + halfW;
      final toRight = halfW - local.x;
      final toFront = local.z + halfD;
      final toBack = halfD - local.z;
      final smallest = math.min(
        math.min(toLeft, toRight),
        math.min(toFront, toBack),
      );
      if (smallest == toLeft) {
        dx = -(toLeft + observerRadius + 1e-6);
        dz = 0;
      } else if (smallest == toRight) {
        dx = toRight + observerRadius + 1e-6;
        dz = 0;
      } else if (smallest == toFront) {
        dx = 0;
        dz = -(toFront + observerRadius + 1e-6);
      } else {
        dx = 0;
        dz = toBack + observerRadius + 1e-6;
      }
    }
    final world = rotateY(Vec3(dx, 0, dz), bounds.rotY);
    return _Push(world.x, world.z);
  }
}

/// Pose de Andar guardada apenas em memória durante a sessão do app.
///
/// A chave inclui a criação da estrutura para não reaproveitar posição de uma
/// estrutura recriada com o mesmo id; não há persistência em SQLite/backup.
class WalkPoseSession {
  WalkPoseSession._();

  static final Map<String, ObserverPose> _poses = {};

  static String _key(int structureId, DateTime createdAt) =>
      '$structureId:${createdAt.microsecondsSinceEpoch}';

  static ObserverPose? read(int structureId, DateTime createdAt) =>
      _poses[_key(structureId, createdAt)];

  static void save(int structureId, DateTime createdAt, ObserverPose pose) {
    _poses[_key(structureId, createdAt)] = pose;
  }

  static void clear() => _poses.clear();
}

/// Ponto inicial: fora da borda do conjunto, olhando para o centro.
ObserverPose initialObserverPose(Iterable<StructureBlock> blocks) {
  final bounds = boundsForBlocks(blocks);
  if (bounds.isEmpty) {
    return const ObserverPose(x: 0, z: 10, yaw: 180, pitch: 0);
  }
  final gap = math.max(10.0, bounds.radius * 1.5);
  final x = bounds.center.x;
  final z = bounds.max.z + gap;
  final yaw = math.atan2(bounds.center.x - x, bounds.center.z - z) *
      180 /
      math.pi;
  return ObserverPose(x: x, z: z, yaw: yaw, pitch: 0);
}

/// Culling horizontal por distância até a pegada do bloco.
List<StructureBlock> cullBlocksByDistance(
  Iterable<StructureBlock> blocks,
  ObserverPose pose, {
  double maxDistance = walkDefaultDrawDistance,
}) {
  final result = <StructureBlock>[];
  if (maxDistance.isNaN || maxDistance < 0) return result;
  final maxDistanceSquared = maxDistance * maxDistance;
  for (final block in blocks) {
    final halfW = block.sizeW / 2;
    final halfD = block.sizeD / 2;
    final rad = block.rotY * math.pi / 180;
    final c = math.cos(rad);
    final s = math.sin(rad);
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minZ = double.infinity;
    var maxZ = double.negativeInfinity;
    for (var i = 0; i < 4; i++) {
      final lx = (i ~/ 2) == 0 ? -halfW : halfW;
      final lz = (i % 2) == 0 ? -halfD : halfD;
      final x = lx * c + lz * s + block.posX;
      final z = -lx * s + lz * c + block.posZ;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (z < minZ) minZ = z;
      if (z > maxZ) maxZ = z;
    }
    final dx = pose.x < minX
        ? minX - pose.x
        : pose.x > maxX
        ? pose.x - maxX
        : 0.0;
    final dz = pose.z < minZ
        ? minZ - pose.z
        : pose.z > maxZ
        ? pose.z - maxZ
        : 0.0;
    if (dx * dx + dz * dz <= maxDistanceSquared) result.add(block);
  }
  return result;
}

class GroundGridLine {
  const GroundGridLine(this.a, this.b, {required this.major});

  final Vec3 a;
  final Vec3 b;
  final bool major;
}

/// Linhas de uma grade global alinhada aos múltiplos de [spacing]. Como as
/// coordenadas são mundiais, a grade não nada quando o observador anda.
List<GroundGridLine> buildGroundGrid(
  ObserverPose pose, {
  double radius = walkDefaultGridRadius,
  double spacing = walkDefaultGridSpacing,
  int majorEvery = walkDefaultGridMajorEvery,
  int maxLines = walkDefaultGridMaxLines,
}) {
  if (spacing <= 0 || radius <= 0 || maxLines <= 0) {
    return const <GroundGridLine>[];
  }
  final minX = ((pose.x - radius) / spacing).floor() * spacing;
  final maxX = ((pose.x + radius) / spacing).ceil() * spacing;
  final minZ = ((pose.z - radius) / spacing).floor() * spacing;
  final maxZ = ((pose.z + radius) / spacing).ceil() * spacing;
  final countX = ((maxX - minX) / spacing).round() + 1;
  final countZ = ((maxZ - minZ) / spacing).round() + 1;
  final total = countX + countZ;
  final stride = total <= maxLines ? 1 : (total / maxLines).ceil();
  final verticalCandidates = countX <= 0 ? 0 : (countX - 1) ~/ stride + 1;
  final verticalCount = math.min(verticalCandidates, maxLines);
  final remaining = maxLines - verticalCount;
  final horizontalCandidates = countZ <= 0 ? 0 : (countZ - 1) ~/ stride + 1;
  final horizontalCount = math.min(horizontalCandidates, remaining);
  final baseX = (minX / spacing).round();
  final baseZ = (minZ / spacing).round();
  final lines = <GroundGridLine>[];
  for (var n = 0, i = 0; n < verticalCount; n++, i += stride) {
    final x = minX + i * spacing;
    lines.add(
      GroundGridLine(
        Vec3(x, 0, minZ),
        Vec3(x, 0, maxZ),
        major: (baseX + i) % majorEvery == 0,
      ),
    );
  }
  for (var n = 0, i = 0; n < horizontalCount; n++, i += stride) {
    final z = minZ + i * spacing;
    lines.add(
      GroundGridLine(
        Vec3(minX, 0, z),
        Vec3(maxX, 0, z),
        major: (baseZ + i) % majorEvery == 0,
      ),
    );
  }
  return lines;
}
