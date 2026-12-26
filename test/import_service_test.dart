import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/services/import_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );
  });

  test('T1: round-trip fiel (export -> parse -> execute -> export)', () async {
    await DatabaseHelper.instance.seedDatabase();
    final tempDir = await Directory.systemTemp.createTemp('ske_import_test_');

    final path1 = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json1 = await File(path1).readAsString();

    final parsed = await ImportService().parse(json1);
    await ImportService().execute(parsed);

    final path2 = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json2 = await File(path2).readAsString();

    final map1 = jsonDecode(json1) as Map<String, dynamic>;
    final map2 = jsonDecode(json2) as Map<String, dynamic>;
    map1.remove('exportedAt');
    map2.remove('exportedAt');

    expect(map2['scenes'], map1['scenes']);
    expect(map2['hotspots'], map1['hotspots']);
    expect(map2['memories'], map1['memories']);
    expect(map2['associations'], map1['associations']);
    expect(map2['structures'], map1['structures']);
    expect(map2['structureBlocks'], map1['structureBlocks']);
  });

  test('T2: JSON malformado lança ImportException', () async {
    await expectLater(
      ImportService().parse('isto não é json'),
      throwsA(isA<ImportException>()),
    );
  });

  test('T3: versão inválida lança ImportException', () async {
    await expectLater(
      ImportService().parse(
        '{"version": 99, "scenes": [], "hotspots": [], '
        '"memories": [], "associations": []}',
      ),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('Versão'),
        ),
      ),
    );
  });

  test('T4: backup vazio deixa DB zerado', () async {
    await DatabaseHelper.instance.seedDatabase();

    final parsed = await ImportService().parse(
      '{"version": 1, "scenes": [], "hotspots": [], '
      '"memories": [], "associations": []}',
    );
    await ImportService().execute(parsed);

    expect(await DatabaseHelper.instance.getAllScenes(), isEmpty);
    expect(await DatabaseHelper.instance.getAllMemories(), isEmpty);
  });

  test('T5: hotspot com scene_id inexistente é rejeitado', () async {
    final json = jsonEncode({
      'version': 1,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': [
        {
          'id': 1,
          'scene_id': 999,
          'x_coord': 0.5,
          'y_coord': 0.5,
          'type': 'reference',
          'label': 'x',
          'targetSceneId': null,
          'customIconPath': null,
          'scale': 1.0,
          'rotation': 0.0,
          'zIndex': 0,
        },
      ],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(isA<ImportException>()),
    );
  });

  test('T6: imagens ausentes viram placeholder + preview conta', () async {
    final json = jsonEncode({
      'version': 1,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena',
          'image_path': '/caminho/que/nao/existe.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'is360': 0,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.missingSceneImages, 1);
    expect(parsed.scenes.first['image_path'], 'assets/salar.jpg');
  });

  test('T7: rollback em falha de constraint', () async {
    await DatabaseHelper.instance.seedDatabase();
    final before = await DatabaseHelper.instance.getAllScenes();
    expect(before, isNotEmpty);

    final invalid = ParsedBackup(
      preview: const BackupPreview(
        backupVersion: 1,
        exportedAt: null,
        sceneCount: 0,
        hotspotCount: 0,
        memoryCount: 0,
        associationCount: 1,
        scenePartCount: 0,
        missingSceneImages: 0,
        missingHotspotImages: 0,
        warnings: <String>[],
      ),
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: [
        {'hotspot_id': 999, 'memory_id': 999, 'relation_type': 'x'},
      ],
    );

    await expectLater(ImportService().execute(invalid), throwsA(anything));

    final after = await DatabaseHelper.instance.getAllScenes();
    expect(after.length, before.length);
  });

  test('T8: PK duplicada em scenes é rejeitada', () async {
    final json = jsonEncode({
      'version': 1,
      'scenes': [
        {
          'id': 1,
          'name': 'A',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'is360': 0,
        },
        {
          'id': 1,
          'name': 'B',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'is360': 0,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(isA<ImportException>()),
    );
  });

  test('T9: is360 preservado após import', () async {
    final json = jsonEncode({
      'version': 1,
      'scenes': [
        {
          'id': 42,
          'name': 'Cena360',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'is360': 1,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final rows = await (await DatabaseHelper.instance.database).query('scenes');
    expect(rows.length, 1);
    expect(rows.first['is360'], 1);
  });

  test('T10: IDs preservados após import', () async {
    final now = DateTime.now().toIso8601String();
    final json = jsonEncode({
      'version': 1,
      'scenes': [
        {
          'id': 1,
          'name': 'S1',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'is360': 0,
        },
        {
          'id': 5,
          'name': 'S5',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'is360': 0,
        },
        {
          'id': 9,
          'name': 'S9',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'is360': 0,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final scenes = await DatabaseHelper.instance.getAllScenes();
    expect(scenes.map((s) => s.id).toList(), [1, 5, 9]);
  });

  test('T11: round-trip v3 inclui scene_parts', () async {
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
        name: 'Env',
        imagePath: 'assets/salar.jpg',
        createdAt: now,
        type: 'environment',
      ),
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(sceneId: sceneId, partType: 'floor', width: 3, height: 0.1),
    );

    final tempDir = await Directory.systemTemp.createTemp('ske_import_v2_');
    final path1 = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json1 = await File(path1).readAsString();
    final parsed = await ImportService().parse(json1);
    expect(parsed.preview.scenePartCount, 1);
    expect(parsed.sceneParts.length, 1);
    expect(parsed.preview.backupVersion, 12);
  });

  test('T12: backup v1 (sem sceneParts) importa com lista vazia', () async {
    final json = jsonEncode({
      'version': 1,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.sceneParts, isEmpty);
    expect(parsed.preview.backupVersion, 1);
  });

  test('T13: round-trip v3 preserva guias de perspectiva', () async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena guiada',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
        vpMode: 2,
        vp1X: 0.2,
        vp1Y: 0.4,
        vp2X: 0.8,
        vp2Y: 0.4,
        horizonY: 0.4,
      ),
    );

    final tempDir = await Directory.systemTemp.createTemp('ske_import_v3_');
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json = await File(path).readAsString();
    expect((jsonDecode(json) as Map<String, dynamic>)['version'], 12);

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 12);
    await ImportService().execute(parsed);

    final saved = await DatabaseHelper.instance.getSceneById(sceneId);
    expect(saved?.vpMode, 2);
    expect(saved?.vp1X, closeTo(0.2, 1e-9));
    expect(saved?.vp2Y, closeTo(0.4, 1e-9));
    expect(saved?.horizonY, closeTo(0.4, 1e-9));
    expect(saved?.floorY, isNull);
  });

  test('T14: backup v2 antigo importa com guias nulas', () async {
    final json = jsonEncode({
      'version': 2,
      'scenes': [
        {
          'id': 3,
          'name': 'Cena v2',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'is360': 0,
          'type': 'image',
          'width': null,
          'depth': null,
          'height': null,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final saved = await DatabaseHelper.instance.getSceneById(3);
    expect(saved?.name, 'Cena v2');
    expect(saved?.vpMode, 0);
    expect(saved?.vp1X, isNull);
    expect(saved?.horizonY, isNull);
  });

  test('T15: versão 7 é aceita', () async {
    final parsed = await ImportService().parse(
      '{"version": 7, "scenes": [], "hotspots": [], '
      '"memories": [], "associations": []}',
    );
    expect(parsed.preview.backupVersion, 7);
  });

  test('T16: coluna desconhecida em scenes é rejeitada', () async {
    final json = jsonEncode({
      'version': 3,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'foo': 1,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('coluna desconhecida'),
        ),
      ),
    );
  });

  test('T18: backup v3 sem on_ground importa como flutuando', () async {
    final json = jsonEncode({
      'version': 3,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena v3',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'type': 'image',
        },
      ],
      'hotspots': [
        {
          'id': 1,
          'scene_id': 1,
          'x_coord': 0.5,
          'y_coord': 0.5,
          'type': 'memory',
          'label': 'Antigo',
          'scale': 1.0,
          'rotation': 0.0,
          'zIndex': 0,
        },
      ],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final saved = (await DatabaseHelper.instance.getHotspotsForScene(1)).single;
    expect(saved.onGround, isFalse);
  });

  test('T19: on_ground inválido é rejeitado', () async {
    final json = jsonEncode({
      'version': 4,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'type': 'image',
        },
      ],
      'hotspots': [
        {
          'id': 1,
          'scene_id': 1,
          'x_coord': 0.5,
          'y_coord': 0.5,
          'type': 'memory',
          'label': 'Inválido',
          'scale': 1.0,
          'rotation': 0.0,
          'zIndex': 0,
          'on_ground': 2,
        },
      ],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('on_ground'),
        ),
      ),
    );
  });

  test('T20: round-trip v4 preserva on_ground', () async {
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena chão',
        imagePath: 'assets/salar.jpg',
        createdAt: now,
        floorY: 0.5,
      ),
    );
    await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.2,
        yCoord: 0.8,
        type: 'memory',
        label: 'Pousado',
        onGround: true,
      ),
    );

    final tempDir = await Directory.systemTemp.createTemp('ske_import_v4_');
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json = await File(path).readAsString();
    expect((jsonDecode(json) as Map<String, dynamic>)['version'], 12);

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final saved = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
        .single;
    expect(saved.onGround, isTrue);
  });

  test('T17: tipos inválidos nas guias são rejeitados', () async {
    final json = jsonEncode({
      'version': 3,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena',
          'image_path': 'assets/salar.jpg',
          'created_at': DateTime.now().toIso8601String(),
          'vp_mode': 1,
          'vp1_x': 'não é número',
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('vp1_x'),
        ),
      ),
    );
  });

  test('T21: round-trip v5 preserva target_scene_id da peça', () async {
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final now = DateTime.now();
    final originId = await DatabaseHelper.instance.insertScene(
      Scene(name: 'Origem', imagePath: '', createdAt: now, type: 'environment'),
    );
    final targetId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Destino',
        imagePath: '',
        createdAt: now,
        type: 'environment',
      ),
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: originId,
        partType: 'piece_wall_front',
        width: 0,
        height: 0,
        targetSceneId: targetId,
      ),
    );

    final tempDir = await Directory.systemTemp.createTemp('ske_import_v5_');
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json = await File(path).readAsString();
    expect((jsonDecode(json) as Map<String, dynamic>)['version'], 12);

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 12);
    await ImportService().execute(parsed);

    final parts = await DatabaseHelper.instance.getScenePartsForScene(originId);
    expect(parts.single.targetSceneId, targetId);
  });

  test('T22: backup v4 sem target_scene_id importa como nulo', () async {
    final json = jsonEncode({
      'version': 4,
      'scenes': [
        {
          'id': 1,
          'name': 'Origem v4',
          'image_path': '',
          'created_at': DateTime.now().toIso8601String(),
          'type': 'environment',
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': [
        {
          'id': 1,
          'scene_id': 1,
          'part_type': 'piece_wall_front',
          'width': 0,
          'height': 0,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    await ImportService().execute(parsed);

    final parts = await DatabaseHelper.instance.getScenePartsForScene(1);
    expect(parts.single.targetSceneId, isNull);
  });

  test('T23: target_scene_id com texto é rejeitado', () async {
    final json = jsonEncode({
      'version': 5,
      'scenes': [
        {
          'id': 1,
          'name': 'Origem',
          'image_path': '',
          'created_at': DateTime.now().toIso8601String(),
          'type': 'environment',
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': [
        {
          'id': 1,
          'scene_id': 1,
          'part_type': 'piece_wall_front',
          'width': 0,
          'height': 0,
          'target_scene_id': 'não é inteiro',
        },
      ],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('target_scene_id'),
        ),
      ),
    );
  });

  test('T24: destino inexistente vira nulo com aviso', () async {
    final json = jsonEncode({
      'version': 5,
      'scenes': [
        {
          'id': 1,
          'name': 'Origem',
          'image_path': '',
          'created_at': DateTime.now().toIso8601String(),
          'type': 'environment',
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': [
        {
          'id': 1,
          'scene_id': 1,
          'part_type': 'piece_wall_front',
          'width': 0,
          'height': 0,
          'target_scene_id': 999,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.sceneParts.single['target_scene_id'], isNull);
    expect(
      parsed.preview.warnings.any((w) => w.contains('destino ausente')),
      isTrue,
    );
    await ImportService().execute(parsed);

    final parts = await DatabaseHelper.instance.getScenePartsForScene(1);
    expect(parts.single.targetSceneId, isNull);
  });

  test('T25: round-trip v6 preserva estruturas e blocos', () async {
    final now = DateTime.now();
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala da torre',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 5,
        depth: 6,
        height: 3,
      ),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Torre', createdAt: now, updatedAt: now),
    );
    await DatabaseHelper.instance.addFloorBlock(structureId, sceneId);

    final tempDir = await Directory.systemTemp.createTemp('ske_import_v6_');
    final path = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: tempDir,
    );
    final json = await File(path).readAsString();
    expect((jsonDecode(json) as Map<String, dynamic>)['version'], 12);

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 12);
    expect(parsed.preview.structureCount, 1);
    expect(parsed.preview.structureBlockCount, 1);
    await ImportService().execute(parsed);

    final structures = await DatabaseHelper.instance.getAllStructures();
    expect(structures.single.name, 'Torre');
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    );
    expect(blocks.single.sceneId, sceneId);
    expect(blocks.single.sizeW, 5);
    expect(blocks.single.sizeH, 3);
  });

  test('T26: backup v5 importa sem estruturas', () async {
    final parsed = await ImportService().parse(
      '{"version": 5, "scenes": [], "hotspots": [], '
      '"memories": [], "associations": [], "sceneParts": []}',
    );
    expect(parsed.structures, isEmpty);
    expect(parsed.structureBlocks, isEmpty);
    expect(parsed.preview.structureCount, 0);
  });

  test('T27: bloco com ambiente ausente vira nulo com aviso', () async {
    final json = jsonEncode({
      'version': 6,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'scene_id': 999,
          'shape': 'box',
          'pos_x': 0,
          'pos_y': 0,
          'pos_z': 0,
          'rot_y': 0,
          'size_w': 4,
          'size_d': 4,
          'size_h': 3,
          'sort_order': 0,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.structureBlocks.single['scene_id'], isNull);
    expect(
      parsed.preview.warnings.any((w) => w.contains('ambiente ausente')),
      isTrue,
    );
    await ImportService().execute(parsed);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(block.sceneId, isNull);
  });

  test('T28: forma desconhecida vira caixa com aviso', () async {
    final json = jsonEncode({
      'version': 6,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'shape': 'toroid',
          'size_w': 4,
          'size_d': 4,
          'size_h': 3,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.structureBlocks.single['shape'], 'box');
    expect(
      parsed.preview.warnings.any((w) => w.contains('forma desconhecida')),
      isTrue,
    );
  });

  test('T29: bloco com estrutura inexistente é rejeitado', () async {
    final json = jsonEncode({
      'version': 6,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': <Map<String, dynamic>>[],
      'structureBlocks': [
        {'id': 1, 'structure_id': 9, 'size_w': 4, 'size_d': 4, 'size_h': 3},
      ],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('structure_id'),
        ),
      ),
    );
  });

  test('T31: backup v13 é rejeitado', () async {
    await expectLater(
      ImportService().parse(
        '{"version": 13, "scenes": [], "hotspots": [], '
        '"memories": [], "associations": []}',
      ),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('Versão de backup incompatível'),
        ),
      ),
    );
  });

  test('T32: v7 preserva forma, cor e imagem local', () async {
    final dir = await Directory.systemTemp.createTemp('ske_import_forma_');
    addTearDown(() => dir.delete(recursive: true));
    final image = File(p.join(dir.path, 'forma.png'));
    await image.writeAsBytes(const [1, 2, 3]);
    final now = DateTime.now().toIso8601String();
    final json = jsonEncode({
      'version': 7,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Planeta',
          'kind': 'planet',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'shape': 'sphere',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'image_path': image.path,
          'color': 0xFFD8B65A,
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 7);
    expect(parsed.structureBlocks.single['shape'], 'sphere');
    await ImportService().execute(parsed);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(block.shape, 'sphere');
    expect(block.imagePath, image.path);
    expect(block.color, 0xFFD8B65A);
  });

  test('T33: imagem de forma ausente vira nula com aviso', () async {
    final now = DateTime.now().toIso8601String();
    final json = jsonEncode({
      'version': 7,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'shape': 'cone',
          'size_w': 3,
          'size_d': 3,
          'size_h': 4,
          'image_path': 'images/faltando.png',
        },
      ],
    });

    final parsed = await ImportService().parse(json);
    expect(parsed.structureBlocks.single['image_path'], isNull);
    expect(
      parsed.preview.warnings.any((w) => w.contains('forma ausente')),
      isTrue,
    );
  });

  test('T30: tipo de estrutura inválido é rejeitado', () async {
    final json = jsonEncode({
      'version': 6,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'castelo',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
      ],
      'structureBlocks': <Map<String, dynamic>>[],
    });

    await expectLater(
      ImportService().parse(json),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          contains('kind'),
        ),
      ),
    );
  });

  test('T34: v8 antigo recebe billboard 0 e sem memórias', () async {
    final now = DateTime.now().toIso8601String();
    final json = jsonEncode({
      'version': 8,
      'scenes': [
        {
          'id': 1,
          'name': 'Sala',
          'image_path': '',
          'created_at': now,
          'type': 'environment',
          'width': 4,
          'depth': 4,
          'height': 3,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'cutouts': [
        {
          'id': 1,
          'name': 'Vaso',
          'image_path': '/tmp/vaso.png',
          'category': 'prop',
          'aspect': 1,
          'created_at': now,
        },
      ],
      'roomObjects': [
        {
          'id': 1,
          'environment_id': 1,
          'cutout_id': 1,
          'image_path': '/tmp/vaso.png',
          'created_at': now,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 8);
    expect(parsed.roomObjects.single['billboard'], 0);
    expect(parsed.objectMemories, isEmpty);
    expect(parsed.preview.objectMemoryCount, 0);
  });

  test('T35: v9 importa memória de objeto preservando Loci e tags', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 9,
      'scenes': [
        {
          'id': 1,
          'name': 'Sala',
          'image_path': '',
          'created_at': now,
          'type': 'environment',
          'width': 4,
          'depth': 4,
          'height': 3,
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'cutouts': [
        {
          'id': 1,
          'name': 'Vaso',
          'image_path': '/tmp/vaso.png',
          'category': 'prop',
          'aspect': 1,
          'created_at': now,
        },
      ],
      'roomObjects': [
        {
          'id': 4,
          'environment_id': 1,
          'cutout_id': 1,
          'image_path': '/tmp/vaso.png',
          'billboard': 1,
          'created_at': now,
        },
      ],
      'objectMemories': [
        {
          'id': 2,
          'room_object_id': 4,
          'title': 'Vaso',
          'body': 'Da avó',
          'tags': 'familia,sala',
          'locus_number': 3,
          'recall_ok': 2,
          'recall_miss': 1,
          'created_at': now,
          'updated_at': now,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 9);
    expect(parsed.preview.objectMemoryCount, 1);
    await ImportService().execute(parsed);
    final object = (await DatabaseHelper.instance.getRoomObjectsForEnvironment(
      1,
    )).single;
    expect(object.billboard, isTrue);
    final memory =
        (await DatabaseHelper.instance.getObjectMemoriesForEnvironment(1))
            .single;
    expect(memory.locusNumber, 3);
    expect(memory.tags, 'familia,sala');
    expect(memory.recallOk, 2);
    expect(memory.recallMiss, 1);
  });

  test('T36: v9 sem door_face importa como nulo', () async {
    final json = jsonEncode({
      'version': 9,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': DateTime.utc(2026).toIso8601String(),
          'updated_at': DateTime.utc(2026).toIso8601String(),
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'scene_id': null,
          'shape': 'box',
          'pos_x': 0,
          'pos_y': 0,
          'pos_z': 0,
          'rot_y': 0,
          'size_w': 4,
          'size_d': 4,
          'size_h': 3,
          'sort_order': 0,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 9);
    expect(parsed.structureBlocks.single['door_face'], isNull);
    await ImportService().execute(parsed);
    final block = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(block.doorFace, isNull);
  });

  test('T37: v10 com door_face inválida limpa campo com aviso', () async {
    final json = jsonEncode({
      'version': 10,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': DateTime.utc(2026).toIso8601String(),
          'updated_at': DateTime.utc(2026).toIso8601String(),
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'scene_id': null,
          'shape': 'box',
          'pos_x': 0,
          'pos_y': 0,
          'pos_z': 0,
          'rot_y': 0,
          'size_w': 4,
          'size_d': 4,
          'size_h': 3,
          'sort_order': 0,
          'door_face': 'diagonal',
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 10);
    expect(parsed.structureBlocks.single['door_face'], isNull);
    expect(
      parsed.preview.warnings.any((w) => w.contains('porta inválida')),
      isTrue,
    );
  });

  test('T38: v10 sem vinculo importa com campos nulos', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 10,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Torre',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 4,
          'size_d': 4,
          'size_h': 3,
          'sort_order': 0,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    final block = parsed.structureBlocks.single;
    expect(block['link_kind'], isNull);
    expect(block['linked_structure_id'], isNull);
    expect(parsed.preview.warnings.any((w) => w.contains('vínculo')), isFalse);
  });

  test('T39: v11 preserva vinculo valido no round-trip', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 11,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Origem',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 2,
          'name': 'Destino',
          'kind': 'planet',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'structureBlocks': [
        {
          'id': 4,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'sort_order': 0,
          'link_kind': 'planet',
          'linked_structure_id': 2,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    expect(parsed.preview.backupVersion, 11);
    expect(parsed.structureBlocks.single['link_kind'], 'planet');
    expect(parsed.structureBlocks.single['linked_structure_id'], 2);
    await ImportService().execute(parsed);
    final saved = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(saved.linkKind, 'planet');
    expect(saved.linkedStructureId, 2);
  });

  test('T40: v11 limpa vinculo invalido com aviso', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 11,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
      'structures': [
        {
          'id': 1,
          'name': 'Origem',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
        },
        {
          'id': 2,
          'name': 'Destino',
          'kind': 'planet',
          'created_at': now,
          'updated_at': now,
        },
      ],
      'structureBlocks': [
        {
          'id': 1,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'sort_order': 0,
          'link_kind': 'orbita',
          'linked_structure_id': 2,
        },
        {
          'id': 2,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'sort_order': 1,
          'link_kind': 'structure',
          'linked_structure_id': 99,
        },
        {
          'id': 3,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'sort_order': 2,
          'link_kind': 'portal',
          'linked_structure_id': null,
        },
        {
          'id': 4,
          'structure_id': 1,
          'shape': 'box',
          'size_w': 3,
          'size_d': 3,
          'size_h': 3,
          'sort_order': 3,
          'link_kind': 'structure',
          'linked_structure_id': 2,
        },
      ],
    });
    final parsed = await ImportService().parse(json);
    for (final block in parsed.structureBlocks.take(3)) {
      expect(block['link_kind'], isNull);
      expect(block['linked_structure_id'], isNull);
    }
    final valid = parsed.structureBlocks.last;
    expect(valid['link_kind'], 'structure');
    expect(valid['linked_structure_id'], 2);
    expect(
      parsed.preview.warnings.any(
        (w) => w.contains('vínculo') && w.contains('inválido'),
      ),
      isTrue,
    );
  });
}
