import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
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

    await expectLater(
      ImportService().execute(invalid),
      throwsA(anything),
    );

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

    final rows = await (await DatabaseHelper.instance.database)
        .query('scenes');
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

  test('T11: round-trip v2 inclui scene_parts', () async {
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
    expect(parsed.preview.backupVersion, 2);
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
}
