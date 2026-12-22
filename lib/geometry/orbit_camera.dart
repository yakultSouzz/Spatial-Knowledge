import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Ponto 3D simples usado pela câmera orbital e pela geometria externa.
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  static const zero = Vec3(0, 0, 0);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);

  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);

  Vec3 operator *(double scale) => Vec3(x * scale, y * scale, z * scale);

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  Vec3 cross(Vec3 other) => Vec3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  double get length => math.sqrt(dot(this));

  Vec3 normalized() => length < 1e-9 ? Vec3.zero : this * (1 / length);

  double distanceTo(Vec3 other) => (this - other).length;

  @override
  String toString() => 'Vec3($x, $y, $z)';
}

/// Caixa envolvente do conjunto de blocos, em metros.
class OrbitBounds {
  const OrbitBounds(this.min, this.max);

  static const unit = OrbitBounds(Vec3(-1, -1, -1), Vec3(1, 1, 1));

  final Vec3 min;
  final Vec3 max;

  bool get isEmpty => min.x > max.x || min.y > max.y || min.z > max.z;

  Vec3 get center =>
      Vec3((min.x + max.x) / 2, (min.y + max.y) / 2, (min.z + max.z) / 2);

  double get radius => center.distanceTo(max);
}

/// Superfície mínima usada pelo pintor e pelo hit-test da estrutura.
abstract interface class ViewCamera {
  Vec3 get position;
  double get near;
  Vec3 viewPoint(Vec3 point);
  Vec3 viewDirection(Vec3 value);
  Offset? project(Vec3 point, Size viewport, double focal);
}

/// Câmera orbital: yaw livre em graus, pitch limitado e distância limitada
/// pelo tamanho da caixa envolvente. O alvo projeta-se no centro do viewport.
class OrbitCamera implements ViewCamera {
  OrbitCamera({
    this.yaw = 30,
    double pitch = 20,
    double distance = 10,
    Vec3? target,
    OrbitBounds? bounds,
    this.near = 0.05,
  }) : pitch = pitch.clamp(-10.0, 80.0).toDouble(),
       distance = distance
           .clamp(
             _minDistance(bounds ?? OrbitBounds.unit),
             _maxDistance(bounds ?? OrbitBounds.unit),
           )
           .toDouble(),
       target = target ?? Vec3.zero,
       bounds = bounds ?? OrbitBounds.unit;

  static double _minDistance(OrbitBounds bounds) =>
      math.max(1.5, bounds.radius * 1.2);

  static double _maxDistance(OrbitBounds bounds) =>
      math.max(40.0, bounds.radius * 12);

  final double yaw;
  final double pitch;
  final double distance;
  final Vec3 target;
  final OrbitBounds bounds;
  @override
  final double near;

  double get minDistance => _minDistance(bounds);

  double get maxDistance => _maxDistance(bounds);

  @override
  Vec3 get position {
    final yawRad = yaw * math.pi / 180;
    final pitchRad = pitch * math.pi / 180;
    final cp = math.cos(pitchRad);
    return target +
        Vec3(
          math.sin(yawRad) * cp * distance,
          math.sin(pitchRad) * distance,
          -math.cos(yawRad) * cp * distance,
        );
  }

  Vec3 get forward => (target - position).normalized();

  Vec3 get right {
    final yawRad = yaw * math.pi / 180;
    return Vec3(math.cos(yawRad), 0, math.sin(yawRad)).normalized();
  }

  Vec3 get up => forward.cross(right).normalized();

  OrbitCamera copyWith({
    double? yaw,
    double? pitch,
    double? distance,
    Vec3? target,
    OrbitBounds? bounds,
  }) {
    return OrbitCamera(
      yaw: yaw ?? this.yaw,
      pitch: pitch ?? this.pitch,
      distance: distance ?? this.distance,
      target: target ?? this.target,
      bounds: bounds ?? this.bounds,
      near: near,
    );
  }

  /// Reenquadra o conjunto mantendo a rotação atual.
  OrbitCamera fitTo(
    OrbitBounds value, {
    Size viewport = const Size(800, 600),
    double focal = 600,
    double margin = 1.35,
  }) {
    final fitted = value.isEmpty ? OrbitBounds.unit : value;
    final halfSide = math.max(
      1.0,
      math.min(viewport.width, viewport.height) / 2,
    );
    final needed = focal * fitted.radius * margin / halfSide;
    return copyWith(target: fitted.center, bounds: fitted, distance: needed);
  }

  @override
  Vec3 viewPoint(Vec3 point) => viewDirection(point - position);

  @override
  Vec3 viewDirection(Vec3 value) =>
      Vec3(value.dot(right), value.dot(up), value.dot(forward));

  /// Nulo quando o ponto está atrás do plano próximo da câmera.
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

/// Face voltada para a câmera quando a normal aponta para ela.
bool isFaceFrontFacing(Vec3 normal, Vec3 faceCenter, Vec3 cameraPos) =>
    normal.dot(cameraPos - faceCenter) > 1e-6;
