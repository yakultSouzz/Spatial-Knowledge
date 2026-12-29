import 'dart:math' as math;

import 'package:ske/geometry/block_snap.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/structure_block.dart';

const int _kStone = 0xFF6B6F76;
const int _kWall = 0xFFB8A98F;
const int _kRoof = 0xFFA85C4A;
const int _kWood = 0xFF8A6A4F;
const int _kGold = 0xFFD8B65A;
const int _kBlue = 0xFF6E8CA0;
const int _kCyan = 0xFF00BCD4;
const int _kPurple = 0xFF8E6E9E;

StructureBlock _prefabBlock({
  required String shape,
  required String label,
  required int color,
  double posX = 0,
  double posY = 0,
  double posZ = 0,
  double rotY = 0,
  required double sizeW,
  required double sizeD,
  required double sizeH,
}) => StructureBlock(
  structureId: 0,
  shape: shape,
  label: label,
  posX: posX,
  posY: posY,
  posZ: posZ,
  rotY: rotY,
  sizeW: sizeW,
  sizeD: sizeD,
  sizeH: sizeH,
  color: color,
);

class PrefabTemplate {
  const PrefabTemplate({
    required this.key,
    required this.name,
    required this.description,
    required this.blocks,
  });

  final String key;
  final String name;
  final String description;
  final List<StructureBlock> blocks;
}

class PrefabBounds {
  const PrefabBounds({
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.minZ,
    required this.maxZ,
  });

  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final double minZ;
  final double maxZ;

  double get width => maxX - minX;
  double get height => maxY - minY;
  double get depth => maxZ - minZ;
}

final List<PrefabTemplate> prefabCatalog = List.unmodifiable(<PrefabTemplate>[
  PrefabTemplate(
    key: 'casa_simples',
    name: 'Casa simples',
    description: 'Estrutura térrea com telhado e chaminé',
    blocks: <StructureBlock>[
      _prefabBlock(
        shape: 'box',
        label: 'Fundação',
        color: _kStone,
        sizeW: 6,
        sizeD: 4,
        sizeH: 0.5,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Parede norte',
        color: _kWall,
        posY: 0.5,
        posZ: -1.85,
        sizeW: 6,
        sizeD: 0.3,
        sizeH: 3,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Parede sul',
        color: _kWall,
        posY: 0.5,
        posZ: 1.85,
        sizeW: 6,
        sizeD: 0.3,
        sizeH: 3,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Parede leste',
        color: _kWall,
        posX: 2.85,
        posY: 0.5,
        sizeW: 0.3,
        sizeD: 3.4,
        sizeH: 3,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Parede oeste',
        color: _kWall,
        posX: -2.85,
        posY: 0.5,
        sizeW: 0.3,
        sizeD: 3.4,
        sizeH: 3,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Telhado',
        color: _kRoof,
        posY: 3.5,
        sizeW: 6.6,
        sizeD: 4.6,
        sizeH: 0.4,
      ),
      _prefabBlock(
        shape: 'cylinder',
        label: 'Chaminé',
        color: _kStone,
        posX: 1.8,
        posY: 3.9,
        posZ: -1.0,
        sizeW: 1,
        sizeD: 1,
        sizeH: 1.2,
      ),
    ],
  ),
  PrefabTemplate(
    key: 'torre',
    name: 'Torre',
    description: 'Torre cilíndrica com cobertura e mastro',
    blocks: <StructureBlock>[
      _prefabBlock(
        shape: 'box',
        label: 'Base da torre',
        color: _kStone,
        sizeW: 4,
        sizeD: 4,
        sizeH: 0.5,
      ),
      _prefabBlock(
        shape: 'cylinder',
        label: 'Corpo da torre',
        color: _kBlue,
        posY: 0.5,
        sizeW: 3,
        sizeD: 3,
        sizeH: 6,
      ),
      _prefabBlock(
        shape: 'cylinder',
        label: 'Câmara superior',
        color: _kPurple,
        posY: 6.5,
        sizeW: 2.4,
        sizeD: 2.4,
        sizeH: 2.5,
      ),
      _prefabBlock(
        shape: 'cone',
        label: 'Cobertura',
        color: _kRoof,
        posY: 9,
        sizeW: 3.2,
        sizeD: 3.2,
        sizeH: 2.4,
      ),
      _prefabBlock(
        shape: 'cylinder',
        label: 'Mastro',
        color: _kGold,
        posY: 11.4,
        sizeW: 0.15,
        sizeD: 0.15,
        sizeH: 1.2,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Bandeira',
        color: _kRoof,
        posX: 0.5,
        posY: 11.95,
        sizeW: 0.85,
        sizeD: 0.12,
        sizeH: 0.5,
      ),
    ],
  ),
  PrefabTemplate(
    key: 'portal_arco',
    name: 'Portal / Arco',
    description: 'Arco de passagem com pedestais e orbe',
    blocks: <StructureBlock>[
      _prefabBlock(
        shape: 'box',
        label: 'Pedestal oeste',
        color: _kStone,
        posX: -1.9,
        sizeW: 1.3,
        sizeD: 1.5,
        sizeH: 0.4,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pedestal leste',
        color: _kStone,
        posX: 1.9,
        sizeW: 1.3,
        sizeD: 1.5,
        sizeH: 0.4,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pilar oeste',
        color: _kWall,
        posX: -1.9,
        posY: 0.4,
        sizeW: 1,
        sizeD: 1.1,
        sizeH: 3.6,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pilar leste',
        color: _kWall,
        posX: 1.9,
        posY: 0.4,
        sizeW: 1,
        sizeD: 1.1,
        sizeH: 3.6,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Viga superior',
        color: _kGold,
        posY: 4,
        sizeW: 5.2,
        sizeD: 1.4,
        sizeH: 0.7,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Coroa do portal',
        color: _kStone,
        posY: 4.7,
        sizeW: 1.4,
        sizeD: 1.4,
        sizeH: 0.5,
      ),
      _prefabBlock(
        shape: 'sphere',
        label: 'Orbe',
        color: _kCyan,
        posY: 5.2,
        sizeW: 0.8,
        sizeD: 0.8,
        sizeH: 0.8,
      ),
    ],
  ),
  PrefabTemplate(
    key: 'ponte_passarela',
    name: 'Ponte / Passarela',
    description: 'Tabuleiro elevado com pilares e guarda-corpos',
    blocks: <StructureBlock>[
      _prefabBlock(
        shape: 'box',
        label: 'Tabuleiro',
        color: _kWood,
        posY: 1.2,
        sizeW: 8,
        sizeD: 2,
        sizeH: 0.4,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pilar oeste',
        color: _kStone,
        posX: -3.2,
        sizeW: 0.8,
        sizeD: 1.2,
        sizeH: 1.2,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pilar central',
        color: _kStone,
        sizeW: 0.8,
        sizeD: 1.2,
        sizeH: 1.2,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Pilar leste',
        color: _kStone,
        posX: 3.2,
        sizeW: 0.8,
        sizeD: 1.2,
        sizeH: 1.2,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Guarda-corpo norte',
        color: _kGold,
        posY: 1.6,
        posZ: -0.95,
        sizeW: 8,
        sizeD: 0.1,
        sizeH: 0.9,
      ),
      _prefabBlock(
        shape: 'box',
        label: 'Guarda-corpo sul',
        color: _kGold,
        posY: 1.6,
        posZ: 0.95,
        sizeW: 8,
        sizeD: 0.1,
        sizeH: 0.9,
      ),
    ],
  ),
  PrefabTemplate(
    key: 'planeta_anel',
    name: 'Planeta com anel',
    description: 'Esfera celeste com anel segmentado e lua',
    blocks: <StructureBlock>[
      _prefabBlock(
        shape: 'sphere',
        label: 'Planeta',
        color: _kBlue,
        sizeW: 4,
        sizeD: 4,
        sizeH: 4,
      ),
      for (var i = 0; i < 12; i++)
        _prefabBlock(
          shape: 'box',
          label: 'Anel ${i + 1}',
          color: _kGold,
          posX: 3.2 * math.cos(i * math.pi / 6),
          posY: 1.9,
          posZ: -3.2 * math.sin(i * math.pi / 6),
          rotY: i * 30 + 90,
          sizeW: 1.3,
          sizeD: 0.55,
          sizeH: 0.24,
        ),
      _prefabBlock(
        shape: 'sphere',
        label: 'Lua',
        color: _kWall,
        posX: 4.4,
        posY: 4.5,
        sizeW: 1.2,
        sizeD: 1.2,
        sizeH: 1.2,
      ),
    ],
  ),
]);

PrefabTemplate? prefabByKey(String key) {
  for (final prefab in prefabCatalog) {
    if (prefab.key == key) return prefab;
  }
  return null;
}

PrefabTemplate customPrefabTemplate(CustomPrefab prefab) {
  return PrefabTemplate(
    key: 'custom_${prefab.id ?? 0}',
    name: prefab.name,
    description:
        '${customPrefabCategoryLabel(prefab.category)} • ${prefab.blocks.length} blocos',
    blocks: prefab.blocks,
  );
}

List<StructureBlock> normalizePrefabBlocks(
  Iterable<StructureBlock> source,
) {
  final blocks = source.toList();
  if (blocks.isEmpty) return const <StructureBlock>[];
  final bounds = prefabBoundsForBlocks(blocks);
  final centerX = (bounds.minX + bounds.maxX) / 2;
  final centerZ = (bounds.minZ + bounds.maxZ) / 2;
  return <StructureBlock>[
    for (var i = 0; i < blocks.length; i++)
      StructureBlock(
        structureId: 0,
        shape: blocks[i].shape,
        label: blocks[i].label,
        posX: blocks[i].posX - centerX,
        posY: blocks[i].posY - bounds.minY,
        posZ: blocks[i].posZ - centerZ,
        rotY: blocks[i].rotY,
        sizeW: blocks[i].sizeW,
        sizeD: blocks[i].sizeD,
        sizeH: blocks[i].sizeH,
        sortOrder: i,
        imagePath: blocks[i].imagePath,
        color: blocks[i].color,
        imageAdjustment: blocks[i].imageAdjustment,
      ),
  ];
}

PrefabBounds prefabBoundsOf(PrefabTemplate prefab) =>
    prefabBoundsForBlocks(prefab.blocks);

PrefabBounds prefabBoundsForBlocks(Iterable<StructureBlock> source) {
  var minX = double.infinity;
  var minY = double.infinity;
  var minZ = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  var maxZ = double.negativeInfinity;
  for (final block in source) {
    final hx = block.sizeW / 2;
    final hz = block.sizeD / 2;
    final rad = block.rotY * math.pi / 180;
    final c = math.cos(rad);
    final s = math.sin(rad);
    for (final dx in <double>[-hx, hx]) {
      for (final dz in <double>[-hz, hz]) {
        final wx = block.posX + dx * c + dz * s;
        final wz = block.posZ - dx * s + dz * c;
        minX = math.min(minX, wx);
        maxX = math.max(maxX, wx);
        minZ = math.min(minZ, wz);
        maxZ = math.max(maxZ, wz);
      }
    }
    minY = math.min(minY, block.posY);
    maxY = math.max(maxY, block.posY + block.sizeH);
  }
  if (minX.isInfinite) {
    return const PrefabBounds(
      minX: 0,
      maxX: 0,
      minY: 0,
      maxY: 0,
      minZ: 0,
      maxZ: 0,
    );
  }
  return PrefabBounds(
    minX: minX,
    maxX: maxX,
    minY: minY,
    maxY: maxY,
    minZ: minZ,
    maxZ: maxZ,
  );
}

List<StructureBlock> instantiatePrefab(
  PrefabTemplate prefab, {
  required int structureId,
  double anchorX = 0,
  double anchorZ = 0,
  required int startSortOrder,
}) => <StructureBlock>[
  for (var i = 0; i < prefab.blocks.length; i++)
    prefab.blocks[i].copyWith(
      structureId: structureId,
      posX: prefab.blocks[i].posX + anchorX,
      posZ: prefab.blocks[i].posZ + anchorZ,
      sortOrder: startSortOrder + i,
    ),
];

List<StructureBlock>? placePrefabAtFreePoint({
  required PrefabTemplate prefab,
  required int structureId,
  required Iterable<StructureBlock> existing,
  int? startSortOrder,
  double grid = 2,
  int maxRings = 12,
}) {
  final existingList = existing.toList();
  final nextOrder = startSortOrder ?? _nextSortOrder(existingList);
  for (var ring = 0; ring <= maxRings; ring++) {
    final cells = _ringCells(ring);
    for (final cell in cells) {
      final candidate = instantiatePrefab(
        prefab,
        structureId: structureId,
        anchorX: cell.x * grid,
        anchorZ: cell.z * grid,
        startSortOrder: nextOrder,
      );
      var conflict = false;
      for (final block in candidate) {
        if (overlapsAny(block, existingList)) {
          conflict = true;
          break;
        }
      }
      if (!conflict) return candidate;
    }
  }
  return null;
}

List<({int x, int z})> _ringCells(int ring) {
  if (ring == 0) return const <({int x, int z})>[(x: 0, z: 0)];
  final cells = <({int x, int z})>[];
  for (var dx = -ring; dx <= ring; dx++) {
    for (var dz = -ring; dz <= ring; dz++) {
      if (dx.abs() == ring || dz.abs() == ring) {
        cells.add((x: dx, z: dz));
      }
    }
  }
  return cells;
}

int _nextSortOrder(Iterable<StructureBlock> blocks) {
  var next = 0;
  for (final block in blocks) {
    if (block.sortOrder + 1 > next) next = block.sortOrder + 1;
  }
  return next;
}
