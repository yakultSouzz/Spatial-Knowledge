import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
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
    expect(
      await DatabaseHelper.instance.getHotspotsForScene(sceneId),
      isEmpty,
    );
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

    final hotspots = await DatabaseHelper.instance.getHotspotsForScene(
      sceneId,
    );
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
    final hotspots = await DatabaseHelper.instance.getHotspotsForScene(
      sceneId,
    );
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
    final decoded = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    expect(decoded.keys, containsAll(<String>[
      'version',
      'exportedAt',
      'scenes',
      'hotspots',
      'memories',
      'associations',
    ]));
    expect(decoded['scenes'], isA<List<dynamic>>());
    expect(decoded['hotspots'], isA<List<dynamic>>());
    expect(decoded['memories'], isA<List<dynamic>>());
    expect(decoded['associations'], isA<List<dynamic>>());
  });
}
