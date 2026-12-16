import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/geometry/outer_faces.dart';
import 'package:ske/models/structure_block.dart';

enum BlockFace { top, bottom, north, south, east, west }

/// Normal da face no referencial local do bloco.
/// Convenção: norte = −Z, leste = +X, topo = +Y.
Vec3 localFaceNormal(BlockFace face) => switch (face) {
      BlockFace.north => const Vec3(0, 0, -1),
      BlockFace.south => const Vec3(0, 0, 1),
      BlockFace.east => const Vec3(1, 0, 0),
      BlockFace.west => const Vec3(-1, 0, 0),
      BlockFace.top => const Vec3(0, 1, 0),
      BlockFace.bottom => const Vec3(0, -1, 0),
    };

/// Normal da face no mundo, aplicando a rotação Y do bloco.
Vec3 worldFaceNormal(StructureBlock block, BlockFace face) =>
    rotateY(localFaceNormal(face), block.rotY).normalized();

/// Mapeia o partType de [boxOuterFaces] para [BlockFace].
BlockFace? blockFaceFromPartType(String partType) => switch (partType) {
      'piece_wall_front' => BlockFace.north,
      'piece_wall_back' => BlockFace.south,
      'piece_wall_right' => BlockFace.east,
      'piece_wall_left' => BlockFace.west,
      'piece_ceiling' => BlockFace.top,
      'piece_floor' => BlockFace.bottom,
      _ => null,
    };

/// Caixa envolvente de um bloco (paralelepípedo alinhado ao bloco, girado por
/// rot_y). Formas curvas (cilindro/cone/esfera/plano) usam a mesma caixa
/// envolvente sizeW × sizeH × sizeD; plano usa espessura mínima de 0,05 m.
class BlockBounds {
  const BlockBounds({
    required this.posX,
    required this.posY,
    required this.posZ,
    required this.sizeW,
    required this.sizeD,
    required this.sizeH,
    required this.rotY,
  });

  final double posX;
  final double posY;
  final double posZ;
  final double sizeW;
  final double sizeD;
  final double sizeH;
  final double rotY;

  factory BlockBounds.fromBlock(StructureBlock block) {
    final d = block.shape == 'plane' ? math.max(block.sizeD, 0.05) : block.sizeD;
    return BlockBounds(
      posX: block.posX,
      posY: block.posY,
      posZ: block.posZ,
      sizeW: block.sizeW,
      sizeD: d,
      sizeH: block.sizeH,
      rotY: block.rotY,
    );
  }

  StructureBlock toBlock({int structureId = 0, String shape = 'box'}) =>
      StructureBlock(
        structureId: structureId,
        shape: shape,
        posX: posX,
        posY: posY,
        posZ: posZ,
        rotY: rotY,
        sizeW: sizeW,
        sizeD: sizeD,
        sizeH: sizeH,
      );

  double get centerY => posY + sizeH / 2;

  /// Centro da face no mundo.
  Vec3 faceCenter(BlockFace face) {
    final local = switch (face) {
      BlockFace.north => Vec3(0, sizeH / 2, -sizeD / 2),
      BlockFace.south => Vec3(0, sizeH / 2, sizeD / 2),
      BlockFace.east => Vec3(sizeW / 2, sizeH / 2, 0),
      BlockFace.west => Vec3(-sizeW / 2, sizeH / 2, 0),
      BlockFace.top => Vec3(0, sizeH, 0),
      BlockFace.bottom => Vec3(0, 0, 0),
    };
    return rotateY(local, rotY) + Vec3(posX, posY, posZ);
  }
}

double _snapToGrid(double value, double grid) {
  if (grid <= 0) return value;
  return (value / grid).roundToDouble() * grid;
}

class SnapResult {
  const SnapResult({required this.posX, required this.posY, required this.posZ, required this.rotY});
  final double posX;
  final double posY;
  final double posZ;
  final double rotY;
}

/// Calcula a posição de um novo bloco encaixado na [face] de [ofBlock].
///
/// - Lateral: encosta na face, mesma rotação Y, centro alinhado ao centro da
///   face e arredondado à grade [grid] (deslocando para fora para não criar
///   vão/penetração).
/// - Topo: sobre o de origem (posY = topo), mesmo X/Z.
/// - Base: embaixo (posY = base − altura). Retorna null se posY < 0.
SnapResult? snapNewBlock({
  required StructureBlock ofBlock,
  required BlockFace face,
  required ({double w, double d, double h}) newSize,
  double grid = 0.5,
}) {
  final origin = BlockBounds.fromBlock(ofBlock);
  final rotY = ofBlock.rotY;

  if (face == BlockFace.top) {
    final y = ofBlock.posY + ofBlock.sizeH;
    return SnapResult(
      posX: _snapToGrid(ofBlock.posX, grid),
      posY: y,
      posZ: _snapToGrid(ofBlock.posZ, grid),
      rotY: rotY,
    );
  }
  if (face == BlockFace.bottom) {
    final y = ofBlock.posY - newSize.h;
    if (y < -1e-6) return null;
    return SnapResult(
      posX: _snapToGrid(ofBlock.posX, grid),
      posY: math.max(0.0, y),
      posZ: _snapToGrid(ofBlock.posZ, grid),
      rotY: rotY,
    );
  }

  // Face lateral: centro do novo bloco = centro da face de origem + normal *
  // (meia-espessura do novo bloco ao longo daquela direção).
  final normal = worldFaceNormal(ofBlock, face);
  final faceCenter = origin.faceCenter(face);
  final halfDepth = switch (face) {
    BlockFace.north || BlockFace.south => newSize.d / 2,
    BlockFace.east || BlockFace.west => newSize.w / 2,
    _ => 0.0,
  };
  var pos = faceCenter + normal * halfDepth;
  // Mantém o centro vertical alinhado ao centro da face (meia altura do novo).
  pos = Vec3(pos.x, faceCenter.y - newSize.h / 2, pos.z);
  if (pos.y < -1e-6) pos = Vec3(pos.x, 0, pos.z);

  final originHalf = switch (face) {
    BlockFace.north || BlockFace.south => origin.sizeD / 2,
    BlockFace.east || BlockFace.west => origin.sizeW / 2,
    _ => 0.0,
  };
  final minDist = originHalf + halfDepth;
  final originCenter = Vec3(origin.posX, origin.centerY, origin.posZ);

  double signedDist(double sx, double sz) =>
      (Vec3(sx, originCenter.y, sz) - originCenter).dot(normal);

  // Busca local na grade: prefere o ponto na grade mais próximo do ideal que
  // não penetra; em empate prefere menor vão (signedDist mais perto de minDist).
  final baseX = _snapToGrid(pos.x, grid);
  final baseZ = _snapToGrid(pos.z, grid);
  var bestX = baseX;
  var bestZ = baseZ;
  var bestScore = double.infinity;
  for (var ix = -2; ix <= 2; ix++) {
    for (var iz = -2; iz <= 2; iz++) {
      final cx = baseX + ix * grid;
      final cz = baseZ + iz * grid;
      final sd = signedDist(cx, cz);
      if (sd < minDist - 1e-6) continue; // penetra
      // score: distância ao ideal + pequeno peso para o vão
      final idealDist = (cx - pos.x) * (cx - pos.x) + (cz - pos.z) * (cz - pos.z);
      final gap = sd - minDist;
      final score = idealDist + gap * gap * 0.25;
      if (score < bestScore) {
        bestScore = score;
        bestX = cx;
        bestZ = cz;
      }
    }
  }
  // Se nada encontrado (caso degenerado), empurra para fora a partir do ideal.
  if (bestScore == double.infinity) {
    bestX = baseX;
    bestZ = baseZ;
    var sd = signedDist(bestX, bestZ);
    for (var i = 0; i < 6 && sd < minDist - 1e-6; i++) {
      bestX = _snapToGrid(bestX + normal.x * grid, grid);
      bestZ = _snapToGrid(bestZ + normal.z * grid, grid);
      sd = signedDist(bestX, bestZ);
    }
  }
  var snappedX = bestX;
  var snappedZ = bestZ;

  var snappedY = _snapToGrid(pos.y, grid);
  if (snappedY < 0) snappedY = 0;

  // Verificação final: não criar vão. Se o arredondamento afastou demais,
  // aceita (afastou para fora) — "encostar" no sentido de pelo menos tocar.
  // Mas garantimos que não há penetração.
  return SnapResult(posX: snappedX, posY: snappedY, posZ: snappedZ, rotY: rotY);
}

const double _kTouchEps = 0.001; // 1 mm

/// Retângulo no plano XZ de um bloco (centrado em posX/posZ, girado por rot_y).
List<Offset> _footprintCorners(BlockBounds b) {
  final hx = b.sizeW / 2;
  final hz = b.sizeD / 2;
  final local = [
    const Offset(-1, -1),
    const Offset(1, -1),
    const Offset(1, 1),
    const Offset(-1, 1),
  ];
  final rad = b.rotY * math.pi / 180;
  final c = math.cos(rad);
  final s = math.sin(rad);
  return [
    for (final p in local)
      Offset(b.posX + p.dx * hx * c + p.dy * hz * s,
          b.posZ - p.dx * hx * s + p.dy * hz * c),
  ];
}

List<Offset> _axes(List<Offset> corners) {
  // Normais das arestas como eixos SAT.
  final axes = <Offset>[];
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i];
    final b = corners[(i + 1) % corners.length];
    final edge = Offset(b.dx - a.dx, b.dy - a.dy);
    final axis = Offset(-edge.dy, edge.dx);
    final len = axis.distance;
    if (len < 1e-9) continue;
    axes.add(Offset(axis.dx / len, axis.dy / len));
  }
  return axes;
}

({double min, double max}) _project(List<Offset> corners, Offset axis) {
  var minV = double.infinity;
  var maxV = double.negativeInfinity;
  for (final p in corners) {
    final v = p.dx * axis.dx + p.dy * axis.dy;
    if (v < minV) minV = v;
    if (v > maxV) maxV = v;
  }
  return (min: minV, max: maxV);
}

/// Sobreposição 2D (SAT) no plano XZ. Encostar (gap/overlap <= 1 mm) não conta.
bool _overlapsXZ(BlockBounds a, BlockBounds b) {
  final ca = _footprintCorners(a);
  final cb = _footprintCorners(b);
  final axes = [..._axes(ca), ..._axes(cb)];
  for (final axis in axes) {
    final pa = _project(ca, axis);
    final pb = _project(cb, axis);
    // Separação positiva além da tolerância => sem sobreposição.
    if (pa.max <= pb.min + _kTouchEps || pb.max <= pa.min + _kTouchEps) {
      return false;
    }
  }
  return true;
}

/// Intervalos em Y se sobrepõem (mais que tolerância)?
bool _overlapsY(BlockBounds a, BlockBounds b) {
  final aTop = a.posY + a.sizeH;
  final bTop = b.posY + b.sizeH;
  if (aTop <= b.posY + _kTouchEps) return false;
  if (bTop <= a.posY + _kTouchEps) return false;
  return true;
}

/// Verdadeiro se [candidate] sobrepõe qualquer bloco de [blocks] (ignorando
/// blocos com o mesmo id que [ignoreId]). Encostar não conta.
bool overlapsAny(
  StructureBlock candidate,
  Iterable<StructureBlock> blocks, {
  int? ignoreId,
}) {
  final cb = BlockBounds.fromBlock(candidate);
  for (final other in blocks) {
    if (ignoreId != null && other.id == ignoreId) continue;
    if (candidate.id != null && other.id == candidate.id) continue;
    final ob = BlockBounds.fromBlock(other);
    if (_overlapsY(cb, ob) && _overlapsXZ(cb, ob)) return true;
  }
  return false;
}

/// Bloco de teste (pos/size/rot) para checagem de sobreposição a partir de um
/// [SnapResult] e tamanho do novo bloco.
StructureBlock candidateBlock({
  required int structureId,
  required String shape,
  required SnapResult snap,
  required double sizeW,
  required double sizeD,
  required double sizeH,
}) {
  return StructureBlock(
    structureId: structureId,
    shape: shape,
    posX: snap.posX,
    posY: snap.posY,
    posZ: snap.posZ,
    rotY: snap.rotY,
    sizeW: sizeW,
    sizeD: sizeD,
    sizeH: sizeH,
  );
}

/// Retorna o [OuterFace] frontal mais próximo do raio de tela que passa por
/// [point], ou null. Considera apenas faces frontais (visíveis) do [block].
OuterFace? faceHitTestBox(
  StructureBlock block,
  Offset point,
  OrbitCamera camera,
  Size size,
  double focal,
) {
  Offset? project(Vec3 p) => camera.project(p, size, focal);
  final faces = boxOuterFaces(block)
      .where(
        (face) =>
            isFaceFrontFacing(face.normal, face.center, camera.position) &&
            project(face.center) != null,
      )
      .toList();
  // Mais distante primeiro -> percorre ao contrário para pegar a mais próxima.
  faces.sort(
    (a, b) => b.center
        .distanceTo(camera.position)
        .compareTo(a.center.distanceTo(camera.position)),
  );
  for (final face in faces.reversed) {
    if (faceContainsScreenPoint(face, point, project)) return face;
  }
  return null;
}

/// Hit-test de face para qualquer bloco. Para `box` usa as 6 faces reais.
/// Para formas, usa a caixa envolvente como proxy (formas curvas encaixam
/// pela caixa envolvente, documentado). O [OuterFace.block] retornado é o
/// bloco original (não o proxy) para formas.
OuterFace? faceHitTest(
  StructureBlock block,
  Offset point,
  OrbitCamera camera,
  Size size,
  double focal,
) {
  if (block.shape == 'box') return faceHitTestBox(block, point, camera, size, focal);
  final proxy = block.copyWith(shape: 'box');
  final hit = faceHitTestBox(proxy, point, camera, size, focal);
  if (hit == null) return null;
  return OuterFace(
    block: block,
    partType: hit.partType,
    origin: hit.origin,
    du: hit.du,
    dv: hit.dv,
    normal: hit.normal,
  );
}

/// Face frontal mais próxima sob o ponto entre vários blocos.
({StructureBlock block, OuterFace face})? pickFaceAt(
  List<StructureBlock> blocks,
  Offset point,
  OrbitCamera camera,
  Size size,
  double focal,
) {
  ({StructureBlock block, OuterFace face})? best;
  double? bestDist;
  for (final block in blocks) {
    final face = faceHitTest(block, point, camera, size, focal);
    if (face == null) continue;
    final dist = face.center.distanceTo(camera.position);
    if (bestDist == null || dist < bestDist) {
      bestDist = dist;
      // devolve o bloco original (não o proxy)
      best = (block: block, face: face);
    }
  }
  return best;
}
