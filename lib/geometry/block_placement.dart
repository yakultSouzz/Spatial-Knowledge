import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/models/structure_block.dart';

enum BuildPlacementStatus { placed, overlap, belowGround }

class BuildPlacement {
  final BuildPlacementStatus status;
  final SnapResult? snap;

  const BuildPlacement.placed(SnapResult this.snap)
      : status = BuildPlacementStatus.placed;

  const BuildPlacement.overlap()
      : status = BuildPlacementStatus.overlap,
        snap = null;

  const BuildPlacement.belowGround()
      : status = BuildPlacementStatus.belowGround,
        snap = null;

  bool get isPlaced => status == BuildPlacementStatus.placed;
}

/// Calcula o encaixe de um novo bloco numa face, sem efeitos colaterais.
/// Retorna [BuildPlacement.belowGround] se a base ficaria abaixo de y=0,
/// [BuildPlacement.overlap] se o volume colidir com blocos existentes, ou
/// [BuildPlacement.placed] com o [SnapResult] quando couber.
BuildPlacement planBlockPlacement({
  required StructureBlock origin,
  required BlockFace face,
  required double sizeW,
  required double sizeD,
  required double sizeH,
  required List<StructureBlock> existing,
  String shape = 'box',
  int structureId = 0,
  double grid = 0.5,
}) {
  final snap = snapNewBlock(
    ofBlock: origin,
    face: face,
    newSize: (w: sizeW, d: sizeD, h: sizeH),
    grid: grid,
  );
  if (snap == null) return const BuildPlacement.belowGround();
  final candidate = candidateBlock(
    structureId: structureId,
    shape: shape,
    snap: snap,
    sizeW: sizeW,
    sizeD: sizeD,
    sizeH: sizeH,
  );
  if (overlapsAny(candidate, existing)) return const BuildPlacement.overlap();
  return BuildPlacement.placed(snap);
}


class PlacedBlock {
  const PlacedBlock({required this.block, required this.id});
  final StructureBlock block;
  final int id;
}

/// Planeja e aplica a criação de um bloco encaixado na face.
/// Não mostra UI; retorna o status para a UI traduzir em mensagem.
/// Em caso de sucesso insere no banco e devolve [PlacedBlock].
class BuildActions {
  static Future<({BuildPlacementStatus status, PlacedBlock? placed})> addSnappedBlock({
    required DatabaseHelper db,
    required StructureBlock origin,
    required BlockFace face,
    required StructureBlock template,
  }) async {
    final blocks = await db.getBlocksForStructure(origin.structureId);
    final plan = planBlockPlacement(
      origin: origin,
      face: face,
      sizeW: template.sizeW,
      sizeD: template.sizeD,
      sizeH: template.sizeH,
      existing: blocks,
      shape: template.shape,
      structureId: origin.structureId,
    );
    if (plan.status != BuildPlacementStatus.placed) {
      return (status: plan.status, placed: null);
    }
    final snap = plan.snap!;
    final toInsert = template.copyWith(
      id: null,
      structureId: origin.structureId,
      posX: snap.posX,
      posY: snap.posY,
      posZ: snap.posZ,
      rotY: snap.rotY,
      sortOrder: blocks.length,
    );
    final id = await db.insertStructureBlock(toInsert);
    return (status: BuildPlacementStatus.placed, placed: PlacedBlock(block: toInsert.copyWith(id: id), id: id));
  }
}
