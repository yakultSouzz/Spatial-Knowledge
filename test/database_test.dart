import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('inserts and retrieves a memory', () async {
    final now = DateTime.now();
    final memory = Memory(
      title: 'Memória de teste',
      contentMarkdown: '# Conteúdo\nteste',
      createdAt: now,
      updatedAt: now,
    );

    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final id = await DatabaseHelper.instance.insertMemory(memory);
    final memories = await DatabaseHelper.instance.getAllMemories();

    expect(id, greaterThan(0));
    expect(memories, hasLength(1));
    expect(memories.first.id, id);
    expect(memories.first.title, memory.title);
    expect(memories.first.contentMarkdown, memory.contentMarkdown);
  });

  test('deletes a scene and its hotspots without deleting memories', () async {
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena para excluir',
        imagePath: 'assets/salar.jpg',
        createdAt: now,
      ),
    );
    final hotspotId = await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.5,
        yCoord: 0.5,
        type: 'orientation',
        label: 'Ponto da cena excluída',
      ),
    );
    final memoryId = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: 'Memória sobrevivente',
        contentMarkdown: 'Conteúdo',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.insertAssociation(
      Association(
        hotspotId: hotspotId,
        memoryId: memoryId,
        relationType: 'reference',
      ),
    );

    final deleted = await DatabaseHelper.instance.deleteScene(sceneId);

    expect(deleted, 1);
    expect(await DatabaseHelper.instance.getSceneById(sceneId), isNull);
    expect(await DatabaseHelper.instance.getHotspotsForScene(sceneId), isEmpty);
    final memories = await DatabaseHelper.instance.getAllMemories();
    expect(memories.any((memory) => memory.id == memoryId), isTrue);
  });

  test('persists hotspot spatial properties', () async {
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena com propriedades espaciais',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
      ),
    );
    final hotspotId = await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.2,
        yCoord: 0.4,
        type: 'formation',
        label: 'Objeto em camada',
        scale: 1.75,
        rotation: 0.5,
        zIndex: 3,
      ),
    );

    final hotspots = await DatabaseHelper.instance.getHotspotsForScene(sceneId);
    final savedHotspot = hotspots.singleWhere(
      (hotspot) => hotspot.id == hotspotId,
    );

    expect(savedHotspot.scale, closeTo(1.75, 0.0001));
    expect(savedHotspot.rotation, closeTo(0.5, 0.0001));
    expect(savedHotspot.zIndex, 3);
  });

  test('updates hotspot spatial properties', () async {
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena para atualizar hotspot',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
      ),
    );
    final hotspotId = await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.1,
        yCoord: 0.1,
        type: 'formation',
        label: 'Objeto móvel',
      ),
    );

    final updated = await DatabaseHelper.instance.updateHotspot(
      Hotspot(
        id: hotspotId,
        sceneId: sceneId,
        xCoord: 0.8,
        yCoord: 0.9,
        type: 'formation',
        label: 'Objeto móvel',
        scale: 2.5,
        rotation: 1.1,
        zIndex: 4,
      ),
    );
    final hotspots = await DatabaseHelper.instance.getHotspotsForScene(sceneId);
    final savedHotspot = hotspots.singleWhere(
      (hotspot) => hotspot.id == hotspotId,
    );

    expect(updated, 1);
    expect(savedHotspot.xCoord, closeTo(0.8, 0.0001));
    expect(savedHotspot.yCoord, closeTo(0.9, 0.0001));
    expect(savedHotspot.scale, closeTo(2.5, 0.0001));
    expect(savedHotspot.rotation, closeTo(1.1, 0.0001));
  });

  test('exports database to json file with expected keys', () async {
    final tempDir = await Directory.systemTemp.createTemp('ske_export_test_');
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final file = File(path);

    expect(await file.exists(), isTrue);
    final decoded =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(
      decoded.keys,
      containsAll(<String>[
        'version',
        'exportedAt',
        'scenes',
        'hotspots',
        'memories',
        'associations',
        'sceneParts',
        'structures',
        'structureBlocks',
      ]),
    );
    expect(decoded['scenes'], isA<List<dynamic>>());
    expect(decoded['hotspots'], isA<List<dynamic>>());
    expect(decoded['memories'], isA<List<dynamic>>());
    expect(decoded['associations'], isA<List<dynamic>>());
    expect(decoded['sceneParts'], isA<List<dynamic>>());
    expect(decoded['structures'], isA<List<dynamic>>());
    expect(decoded['structureBlocks'], isA<List<dynamic>>());
  });

  test('v6: cria e recupera scene_part com memória vinculada', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Amb',
        imagePath: 'assets/salar.jpg',
        createdAt: now,
        type: 'environment',
        width: 4.0,
        depth: 5.0,
        height: 2.8,
      ),
    );
    final memId = await DatabaseHelper.instance.insertMemory(
      Memory(title: 'M', contentMarkdown: 'x', createdAt: now, updatedAt: now),
    );
    final partId = await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: sceneId,
        partType: 'wall',
        width: 4,
        height: 2.8,
        memoryId: memId,
      ),
    );

    final parts = await DatabaseHelper.instance.getScenePartsForScene(sceneId);
    expect(parts.length, 1);
    expect(parts.first.id, partId);
    expect(parts.first.memoryId, memId);
    expect(parts.first.partType, 'wall');

    final scene = await DatabaseHelper.instance.getSceneById(sceneId);
    expect(scene?.type, 'environment');
    expect(scene?.width, 4.0);
  });

  test('v6: delete de scene apaga scene_parts em cascata', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'X',
        imagePath: 'assets/salar.jpg',
        createdAt: now,
        type: 'environment',
      ),
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(sceneId: sceneId, partType: 'floor', width: 3, height: 0.1),
    );
    await DatabaseHelper.instance.deleteScene(sceneId);
    final parts = await DatabaseHelper.instance.getScenePartsForScene(sceneId);
    expect(parts, isEmpty);
  });

  test('hub: ambientes com medidas, renomear e excluir sem órfãos', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    final now = DateTime.now();
    final salaId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 4.0,
        depth: 5.0,
        height: 2.8,
      ),
    );
    final garagemId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Garagem',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 3.0,
        depth: 6.0,
        height: 2.5,
      ),
    );

    final memSala = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: 'Memória da sala',
        contentMarkdown: 'x',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: salaId,
        partType: 'column',
        x: 0.5,
        z: 0.5,
        width: 0.4,
        height: 2.8,
        depth: 0.4,
        memoryId: memSala,
      ),
    );
    final memGaragem = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: 'Memória da garagem',
        contentMarkdown: 'y',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: garagemId,
        partType: 'column',
        x: -0.5,
        z: 0.5,
        width: 0.4,
        height: 2.5,
        depth: 0.4,
        memoryId: memGaragem,
      ),
    );

    final environments = (await DatabaseHelper.instance.getAllScenes())
        .where((s) => s.type == 'environment')
        .toList();
    expect(environments.length, 2);
    final sala = await DatabaseHelper.instance.getSceneById(salaId);
    expect(sala?.width, 4.0);
    expect(sala?.depth, 5.0);
    expect(sala?.height, 2.8);

    await DatabaseHelper.instance.updateScene(
      sala!.copyWith(name: 'Sala Nova'),
    );
    final renamed = await DatabaseHelper.instance.getSceneById(salaId);
    expect(renamed?.name, 'Sala Nova');

    await DatabaseHelper.instance.deleteScene(salaId);

    expect(await DatabaseHelper.instance.getSceneById(salaId), isNull);
    expect(
      (await DatabaseHelper.instance.getSceneById(garagemId))?.name,
      'Garagem',
    );
    expect(
      await DatabaseHelper.instance.getScenePartsForScene(salaId),
      isEmpty,
    );
    expect(
      (await DatabaseHelper.instance.getScenePartsForScene(garagemId)).length,
      1,
    );
    expect(await DatabaseHelper.instance.getMemoryById(memSala), isNull);
    expect(await DatabaseHelper.instance.getMemoryById(memGaragem), isNotNull);
  });
}
