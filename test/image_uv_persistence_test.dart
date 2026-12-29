import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/image_uv_adjustment.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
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

  test('backup v14 preserva ajuste de imagem em peças e blocos', () async {
    final dir = await Directory.systemTemp.createTemp('ske_uv_backup_');
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime.utc(2026);
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala UV',
        imagePath: '',
        createdAt: now,
        type: 'environment',
        width: 3,
        depth: 3,
        height: 2.7,
      ),
    );
    const partAdjustment = ImageUvAdjustment(
      offsetX: 0.25,
      offsetY: -0.15,
      scale: 1.5,
      rotationDeg: 30,
      fitMode: 'contain',
    );
    await DatabaseHelper.instance.insertScenePart(
      ScenePart(
        sceneId: sceneId,
        partType: 'piece_wall_front',
        width: 0,
        height: 0,
        imagePath: '/tmp/face.png',
        imageAdjustment: partAdjustment,
      ),
    );
    final structureId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Torre UV', createdAt: now, updatedAt: now),
    );
    const blockAdjustment = ImageUvAdjustment(
      offsetX: -0.2,
      offsetY: 0.1,
      scale: 0.8,
      rotationDeg: -45,
      fitMode: 'tile',
    );
    await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: structureId,
        shape: 'plane',
        imagePath: '/tmp/forma.png',
        imageAdjustment: blockAdjustment,
        sortOrder: 0,
      ),
    );

    final jsonPath = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: dir,
    );
    final raw = await File(jsonPath).readAsString();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    expect(decoded['version'], 14);
    final exportedPart =
        (decoded['sceneParts'] as List).single as Map<String, dynamic>;
    expect(exportedPart['offset_x'], 0.25);
    expect(exportedPart['offset_y'], -0.15);
    expect(exportedPart['scale'], 1.5);
    expect(exportedPart['rotation_deg'], 30.0);
    expect(exportedPart['fit_mode'], 'contain');
    final exportedBlock =
        (decoded['structureBlocks'] as List).single as Map<String, dynamic>;
    expect(exportedBlock['offset_x'], -0.2);
    expect(exportedBlock['offset_y'], 0.1);
    expect(exportedBlock['scale'], 0.8);
    expect(exportedBlock['rotation_deg'], -45.0);
    expect(exportedBlock['fit_mode'], 'tile');

    final parsed = await ImportService().parse(raw);
    expect(parsed.preview.backupVersion, 14);
    expect(parsed.sceneParts.single['fit_mode'], 'contain');
    expect(parsed.structureBlocks.single['offset_x'], -0.2);
    await ImportService().execute(parsed);

    final restoredPart = (await DatabaseHelper.instance.getScenePartsForScene(
      sceneId,
    )).singleWhere((part) => part.partType == 'piece_wall_front');
    expect(restoredPart.imageAdjustment, partAdjustment);
    final restoredBlock = (await DatabaseHelper.instance
        .getBlocksForStructure(structureId)).single;
    expect(restoredBlock.imageAdjustment, blockAdjustment);
  });

  test('backup v13 sem colunas de UV importa com defaults seguros', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 13,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena v13',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'type': 'image',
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
          'x': 0,
          'y': 0,
          'z': 0,
          'width': 0,
          'height': 0,
          'depth': 0,
          'rotation': 0,
          'color': null,
          'image_path': null,
          'memory_id': null,
          'target_scene_id': null,
          'z_order': 0,
        },
      ],
      'structures': [
        {
          'id': 1,
          'name': 'Torre v13',
          'kind': 'building',
          'created_at': now,
          'updated_at': now,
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
    expect(parsed.preview.backupVersion, 13);
    expect(parsed.sceneParts.single['offset_x'], 0.0);
    expect(parsed.sceneParts.single['fit_mode'], 'cover');
    expect(parsed.structureBlocks.single['scale'], 1.0);
    expect(parsed.structureBlocks.single['fit_mode'], 'cover');
    await ImportService().execute(parsed);
    final part = (await DatabaseHelper.instance.getScenePartsForScene(1))
        .single;
    expect(part.imageAdjustment, const ImageUvAdjustment());
    final block = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(block.imageAdjustment, const ImageUvAdjustment());
  });

  test('backup v14 sanitiza ajuste inválido e avisa no preview', () async {
    final now = DateTime.utc(2026).toIso8601String();
    final json = jsonEncode({
      'version': 14,
      'scenes': [
        {
          'id': 1,
          'name': 'Cena v14',
          'image_path': 'assets/salar.jpg',
          'created_at': now,
          'type': 'image',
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
          'x': 0,
          'y': 0,
          'z': 0,
          'width': 0,
          'height': 0,
          'depth': 0,
          'rotation': 0,
          'color': null,
          'image_path': null,
          'memory_id': null,
          'target_scene_id': null,
          'z_order': 0,
          'offset_x': 9,
          'offset_y': null,
          'scale': 0,
          'rotation_deg': 999,
          'fit_mode': 'zoom',
        },
      ],
      'structures': <Map<String, dynamic>>[],
      'structureBlocks': <Map<String, dynamic>>[],
    });

    final parsed = await ImportService().parse(json);
    final row = parsed.sceneParts.single;
    expect(row['offset_x'], 2.0);
    expect(row['offset_y'], 0.0);
    expect(row['scale'], 1.0);
    expect(row['rotation_deg'], 180.0);
    expect(row['fit_mode'], 'cover');
    expect(
      parsed.preview.warnings.any(
        (warning) => warning.contains('ajuste(s) de imagem de face'),
      ),
      isTrue,
    );
  });
}
