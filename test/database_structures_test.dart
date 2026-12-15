import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    for (final structure in await DatabaseHelper.instance.getAllStructures()) {
      await DatabaseHelper.instance.deleteStructure(structure.id!);
    }
    for (final scene in await DatabaseHelper.instance.getAllScenes()) {
      await DatabaseHelper.instance.deleteScene(scene.id!);
    }
  });

  test(
    'cria, renomeia e exclui estrutura apagando apenas seus blocos',
    () async {
      final now = DateTime.now();
      final sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 5,
          depth: 6,
          height: 3,
        ),
      );
      final structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await DatabaseHelper.instance.addFloorBlock(structureId, sceneId);

      expect(
        (await DatabaseHelper.instance.getAllStructures()).single.name,
        'Torre',
      );
      expect(
        await DatabaseHelper.instance.renameStructure(
          structureId,
          'Torre Norte',
        ),
        1,
      );
      expect(
        (await DatabaseHelper.instance.getStructureById(structureId))?.name,
        'Torre Norte',
      );

      expect(await DatabaseHelper.instance.deleteStructure(structureId), 1);
      expect(
        await DatabaseHelper.instance.getStructureById(structureId),
        isNull,
      );
      expect(
        await DatabaseHelper.instance.getBlocksForStructure(structureId),
        isEmpty,
      );
      expect(await DatabaseHelper.instance.getSceneById(sceneId), isNotNull);
    },
  );

  test('addFloorBlock empilha usando as medidas do ambiente', () async {
    final now = DateTime.now();
    final salaId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 5,
        depth: 6,
        height: 3,
      ),
    );
    final quartoId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Quarto',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 4,
        depth: 4,
        height: 2.5,
      ),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Casa', createdAt: now, updatedAt: now),
    );

    await DatabaseHelper.instance.addFloorBlock(structureId, salaId);
    await DatabaseHelper.instance.addFloorBlock(structureId, quartoId);

    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    );
    expect(blocks, hasLength(2));
    expect(blocks[0].posY, 0);
    expect(blocks[0].sizeW, 5);
    expect(blocks[0].sizeD, 6);
    expect(blocks[0].sizeH, 3);
    expect(blocks[1].posY, 3);
    expect(blocks[1].sizeH, 2.5);
    expect(blocks[1].sortOrder, 1);
  });

  test('addFloorBlock usa 4 x 4 x 3 quando ambiente não tem medidas', () async {
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sem medidas',
        imagePath: '',
        createdAt: now,
        type: 'environment',
      ),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Anexo', createdAt: now, updatedAt: now),
    );

    await DatabaseHelper.instance.addFloorBlock(structureId, sceneId);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;
    expect(block.sizeW, 4);
    expect(block.sizeD, 4);
    expect(block.sizeH, 3);
  });

  test('addShapeBlock empilha formas e salva imagem/cor', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(
        name: 'Planeta',
        kind: 'planet',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.addShapeBlock(
      structureId,
      'cylinder',
      color: 0xFFD8B65A,
      sizeW: 4,
      sizeD: 4,
      sizeH: 5,
    );
    await DatabaseHelper.instance.addShapeBlock(
      structureId,
      'sphere',
      imagePath: '/tmp/esfera.png',
      sizeW: 6,
      sizeD: 6,
      sizeH: 6,
    );
    await DatabaseHelper.instance.addShapeBlock(
      structureId,
      'plane',
      sizeW: 3,
      sizeH: 2,
    );

    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    );
    expect(blocks.map((block) => block.shape), ['cylinder', 'sphere', 'plane']);
    expect(blocks[0].posY, 0);
    expect(blocks[0].color, 0xFFD8B65A);
    expect(blocks[1].posY, 5);
    expect(blocks[1].imagePath, '/tmp/esfera.png');
    expect(blocks[2].posY, 0);

    await DatabaseHelper.instance.updateStructureBlock(
      blocks[1].copyWith(clearImage: true, color: 0xFF112233),
    );
    final updated = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    ))[1];
    expect(updated.imagePath, isNull);
    expect(updated.color, 0xFF112233);
  });

  test('addShapeBlock aceita caixa decorativa', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Caixas', createdAt: now, updatedAt: now),
    );
    await DatabaseHelper.instance.addShapeBlock(
      structureId,
      'box',
      label: 'Caixa decorativa',
      sizeW: 2,
      sizeD: 2,
      sizeH: 1,
    );
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    );
    expect(blocks.single.shape, 'box');
    expect(blocks.single.label, 'Caixa decorativa');
  });

  test('reordena blocos recalculando pos_y e sort_order', () async {
    final now = DateTime.now();
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Prédio', createdAt: now, updatedAt: now),
    );
    final firstId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: structureId,
        sizeW: 4,
        sizeD: 4,
        sizeH: 2,
        sortOrder: 0,
      ),
    );
    final secondId = await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: structureId,
        sizeW: 4,
        sizeD: 4,
        sizeH: 3,
        posY: 2,
        sortOrder: 1,
      ),
    );

    await DatabaseHelper.instance.reorderStructureBlocks(structureId, [
      secondId,
      firstId,
    ]);

    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    );
    expect(blocks.map((block) => block.id), [secondId, firstId]);
    expect(blocks[0].posY, 0);
    expect(blocks[0].sortOrder, 0);
    expect(blocks[1].posY, 3);
    expect(blocks[1].sortOrder, 1);
  });

  test('atualiza label e excluir ambiente deixa bloco órfão', () async {
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Ambiente',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Estrutura', createdAt: now, updatedAt: now),
    );
    final blockId = await DatabaseHelper.instance.addFloorBlock(
      structureId,
      sceneId,
    );
    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;

    await DatabaseHelper.instance.updateStructureBlock(
      block.copyWith(label: 'Térreo'),
    );

    expect(
      (await DatabaseHelper.instance.getBlocksForStructure(structureId))
          .single
          .label,
      'Térreo',
    );

    await DatabaseHelper.instance.deleteScene(sceneId);

    final orphan = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;
    expect(orphan.id, blockId);
    expect(orphan.sceneId, sceneId);
    expect(await DatabaseHelper.instance.getSceneById(sceneId), isNull);
  });
}
