import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/structure_block.dart';

/// Uma face externa de um bloco em caixa.
///
/// Os cantos seguem sempre a ordem (superior esquerdo, superior direito,
/// inferior direito, inferior esquerdo) quando a face é vista de fora:
/// u cresce para a direita da tela e v cresce para baixo.
class OuterFace {
  const OuterFace({
    required this.block,
    required this.partType,
    required this.origin,
    required this.du,
    required this.dv,
    required this.normal,
  });

  final StructureBlock block;
  final String partType;
  final Vec3 origin;
  final Vec3 du;
  final Vec3 dv;
  final Vec3 normal;

  List<Vec3> get corners => [
        origin,
        origin + du,
        origin + du + dv,
        origin + dv,
      ];

  Vec3 get center => origin + (du + dv) * 0.5;

  double get width => du.length;

  double get height => dv.length;
}

Vec3 rotateY(Vec3 value, double degrees) {
  final rad = degrees * math.pi / 180;
  final c = math.cos(rad);
  final s = math.sin(rad);
  return Vec3(value.x * c + value.z * s, value.y, -value.x * s + value.z * c);
}

/// Seis faces externas de um bloco `box`. O chão existe para cortes futuros;
/// a vista de fora não o desenha.
List<OuterFace> boxOuterFaces(StructureBlock block) {
  if (block.shape != 'box') return const <OuterFace>[];
  final w = block.sizeW;
  final d = block.sizeD;
  final h = block.sizeH;
  final x = w / 2;
  final z = d / 2;
  final specs = <(String, Vec3, Vec3, Vec3, Vec3)>[
    (
      'piece_wall_front',
      Vec3(-x, h, -z),
      Vec3(w, 0, 0),
      Vec3(0, -h, 0),
      Vec3(0, 0, -1),
    ),
    (
      'piece_wall_right',
      Vec3(x, h, -z),
      Vec3(0, 0, d),
      Vec3(0, -h, 0),
      Vec3(1, 0, 0),
    ),
    (
      'piece_wall_back',
      Vec3(x, h, z),
      Vec3(-w, 0, 0),
      Vec3(0, -h, 0),
      Vec3(0, 0, 1),
    ),
    (
      'piece_wall_left',
      Vec3(-x, h, z),
      Vec3(0, 0, -d),
      Vec3(0, -h, 0),
      Vec3(-1, 0, 0),
    ),
    (
      'piece_floor',
      Vec3(-x, 0, -z),
      Vec3(w, 0, 0),
      Vec3(0, 0, d),
      Vec3(0, -1, 0),
    ),
    (
      'piece_ceiling',
      Vec3(-x, h, z),
      Vec3(w, 0, 0),
      Vec3(0, 0, -d),
      Vec3(0, 1, 0),
    ),
  ];
  final offset = Vec3(block.posX, block.posY, block.posZ);
  Vec3 place(Vec3 v) => rotateY(v, block.rotY) + offset;
  return [
    for (final spec in specs)
      OuterFace(
        block: block,
        partType: spec.$1,
        origin: place(spec.$2),
        du: rotateY(spec.$3, block.rotY),
        dv: rotateY(spec.$4, block.rotY),
        normal: rotateY(spec.$5, block.rotY).normalized(),
      ),
  ];
}

/// Caixa envolvente de todos os blocos, considerando rotação e posição.
OrbitBounds boundsForBlocks(Iterable<StructureBlock> blocks) {
  var minX = double.infinity;
  var minY = double.infinity;
  var minZ = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  var maxZ = double.negativeInfinity;
  for (final block in blocks) {
    final x = block.sizeW / 2;
    final z = block.sizeD / 2;
    for (final dx in [-x, x]) {
      for (final dz in [-z, z]) {
        for (final dy in [0.0, block.sizeH]) {
          final p = rotateY(Vec3(dx, dy, dz), block.rotY) +
              Vec3(block.posX, block.posY, block.posZ);
          minX = math.min(minX, p.x);
          minY = math.min(minY, p.y);
          minZ = math.min(minZ, p.z);
          maxX = math.max(maxX, p.x);
          maxY = math.max(maxY, p.y);
          maxZ = math.max(maxZ, p.z);
        }
      }
    }
  }
  if (minX.isInfinite) return OrbitBounds(Vec3.zero, Vec3.zero);
  return OrbitBounds(Vec3(minX, minY, minZ), Vec3(maxX, maxY, maxZ));
}

/// Painter's algorithm: centros mais distantes primeiro.
List<OuterFace> sortFacesByDepth(
  Iterable<OuterFace> faces,
  Vec3 cameraPos,
) {
  final ordered = faces.toList();
  ordered.sort(
    (a, b) => b.center.distanceTo(cameraPos).compareTo(
          a.center.distanceTo(cameraPos),
        ),
  );
  return ordered;
}

/// Hit-test do polígono projetado de uma face.
bool faceContainsScreenPoint(
  OuterFace face,
  Offset point,
  Offset? Function(Vec3) project,
) {
  final polygon = <Offset>[];
  for (final corner in face.corners) {
    final projected = project(corner);
    if (projected == null) return false;
    polygon.add(projected);
  }
  var inside = false;
  for (var i = 0, j = 3; i < 4; j = i++) {
    final a = polygon[i];
    final b = polygon[j];
    final crosses = (a.dy > point.dy) != (b.dy > point.dy) &&
        point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx;
    if (crosses) inside = !inside;
  }
  return inside;
}
