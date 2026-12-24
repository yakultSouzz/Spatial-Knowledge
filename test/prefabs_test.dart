import 'package:flutter_test/flutter_test.dart';
import 'package:ske/geometry/block_snap.dart';
import 'package:ske/geometry/prefabs.dart';
import 'package:ske/models/structure_block.dart';

void main() {
  test('catalogo tem prefabs úteis com chaves únicas', () {
    expect(prefabCatalog.length, greaterThanOrEqualTo(5));
    final keys = prefabCatalog.map((prefab) => prefab.key).toList();
    expect(keys.toSet().length, keys.length);
    final names = prefabCatalog.map((prefab) => prefab.name).toSet();
    expect(
      names,
      containsAll(<String>[
        'Casa simples',
        'Torre',
        'Portal / Arco',
        'Ponte / Passarela',
        'Planeta com anel',
      ]),
    );
  });

  test('todos os prefabs ficam no chão e possuem dimensões válidas', () {
    for (final prefab in prefabCatalog) {
      expect(prefab.blocks, isNotEmpty, reason: prefab.key);
      final bounds = prefabBoundsOf(prefab);
      expect(bounds.minY, greaterThanOrEqualTo(0), reason: prefab.key);
      expect(bounds.maxY, greaterThan(bounds.minY), reason: prefab.key);
      expect(bounds.width, greaterThan(0), reason: prefab.key);
      expect(bounds.depth, greaterThan(0), reason: prefab.key);
      for (final dimension in <double>[
        bounds.minX,
        bounds.maxX,
        bounds.minY,
        bounds.maxY,
        bounds.minZ,
        bounds.maxZ,
        bounds.width,
        bounds.height,
        bounds.depth,
      ]) {
        expect(dimension.isFinite, isTrue, reason: prefab.key);
      }
      for (final block in prefab.blocks) {
        expect(structureBlockShapes, contains(block.shape), reason: prefab.key);
        expect(block.posY, greaterThanOrEqualTo(0), reason: prefab.key);
        expect(block.posY.isFinite, isTrue, reason: prefab.key);
        expect(block.posX.isFinite, isTrue, reason: prefab.key);
        expect(block.posZ.isFinite, isTrue, reason: prefab.key);
        expect(block.rotY.isFinite, isTrue, reason: prefab.key);
        expect(block.sizeW, greaterThan(0), reason: prefab.key);
        expect(block.sizeD, greaterThan(0), reason: prefab.key);
        expect(block.sizeH, greaterThan(0), reason: prefab.key);
        expect(block.sizeW.isFinite, isTrue, reason: prefab.key);
        expect(block.sizeD.isFinite, isTrue, reason: prefab.key);
        expect(block.sizeH.isFinite, isTrue, reason: prefab.key);
      }
    }
  });

  test('blocos internos dos prefabs não se sobrepõem', () {
    for (final prefab in prefabCatalog) {
      for (var i = 0; i < prefab.blocks.length; i++) {
        for (var j = i + 1; j < prefab.blocks.length; j++) {
          expect(
            overlapsAny(prefab.blocks[i], <StructureBlock>[prefab.blocks[j]]),
            isFalse,
            reason:
                '${prefab.key}: ${prefab.blocks[i].label} x '
                '${prefab.blocks[j].label}',
          );
        }
      }
    }
  });

  test('instancia prefab relativo em âncora e ordem', () {
    final house = prefabByKey('casa_simples')!;
    final blocks = instantiatePrefab(
      house,
      structureId: 7,
      anchorX: 10,
      anchorZ: -4,
      startSortOrder: 3,
    );
    expect(blocks.length, house.blocks.length);
    for (var i = 0; i < blocks.length; i++) {
      expect(blocks[i].id, isNull);
      expect(blocks[i].structureId, 7);
      expect(blocks[i].sortOrder, 3 + i);
      expect(blocks[i].posX, closeTo(house.blocks[i].posX + 10, 1e-9));
      expect(blocks[i].posY, closeTo(house.blocks[i].posY, 1e-9));
      expect(blocks[i].posZ, closeTo(house.blocks[i].posZ - 4, 1e-9));
      expect(blocks[i].sizeW, house.blocks[i].sizeW);
      expect(blocks[i].shape, house.blocks[i].shape);
    }
  });

  test('ponto livre na origem evita sobreposição com blocos existentes', () {
    final base = StructureBlock(
      id: 1,
      structureId: 2,
      shape: 'box',
      label: 'Base existente',
      posX: 0,
      posY: 0,
      posZ: 0,
      sizeW: 4,
      sizeD: 4,
      sizeH: 3,
      sortOrder: 0,
      color: 0xFF6E8CA0,
      imagePath: null,
      doorFace: null,
      sceneId: null,
    );
    for (final prefab in prefabCatalog) {
      final placed = placePrefabAtFreePoint(
        prefab: prefab,
        structureId: 2,
        existing: <StructureBlock>[base],
      );
      expect(placed, isNotNull, reason: prefab.key);
      expect(placed!.length, prefab.blocks.length);
      for (var i = 0; i < placed.length; i++) {
        expect(placed[i].structureId, 2);
        expect(placed[i].sortOrder, 1 + i);
        expect(placed[i].posY, greaterThanOrEqualTo(0));
        expect(overlapsAny(placed[i], <StructureBlock>[base]), isFalse);
        for (var j = i + 1; j < placed.length; j++) {
          expect(
            overlapsAny(placed[i], <StructureBlock>[placed[j]]),
            isFalse,
            reason: '${prefab.key}: bloco $i x $j',
          );
        }
      }
    }
  });

  test('estrutura vazia ancora o prefab na origem', () {
    final tower = prefabByKey('torre')!;
    final placed = placePrefabAtFreePoint(
      prefab: tower,
      structureId: 4,
      existing: const <StructureBlock>[],
    );
    expect(placed, isNotNull);
    expect(placed![0].posX, closeTo(tower.blocks[0].posX, 1e-9));
    expect(placed[0].posZ, closeTo(tower.blocks[0].posZ, 1e-9));
    expect(placed[0].posY, closeTo(tower.blocks[0].posY, 1e-9));
  });
}
