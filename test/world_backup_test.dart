import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/world.dart';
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

  test(
    'round-trip v12 preserva mundos, pastas, favoritos e recentes',
    () async {
      final now = DateTime.utc(2026);
      final worldId = await DatabaseHelper.instance.insertWorld(
        World(name: 'Reino', createdAt: now, updatedAt: now),
      );
      final folderId = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: worldId,
          name: 'Castelo',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final childId = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: worldId,
          parentId: folderId,
          name: 'Torre',
          sortOrder: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Salão',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 5,
          height: 3,
          worldId: worldId,
          folderId: childId,
          favorite: true,
        ),
      );
      await DatabaseHelper.instance.markSceneOpened(sceneId);
      final structureId = await DatabaseHelper.instance.insertStructure(
        Structure(
          name: 'Torre',
          kind: 'building',
          createdAt: now,
          updatedAt: now,
          worldId: worldId,
          folderId: folderId,
          favorite: true,
        ),
      );
      await DatabaseHelper.instance.markStructureOpened(structureId);

      final dir = await Directory.systemTemp.createTemp('ske_world_rt_');
      addTearDown(() => dir.delete(recursive: true));
      final path1 = await DatabaseHelper.instance.exportDatabaseToJson(
        directory: dir,
      );
      final json1 = await File(path1).readAsString();
      final map1 = jsonDecode(json1) as Map<String, dynamic>;
      expect(map1['version'], 12);
      expect(map1['worlds'], hasLength(2));
      expect(map1['folders'], hasLength(2));
      final exportedScene =
          (map1['scenes'] as List).single as Map<String, dynamic>;
      expect(exportedScene['world_id'], worldId);
      expect(exportedScene['folder_id'], childId);
      expect(exportedScene['favorite'], 1);
      expect(exportedScene['last_opened_at'], isNotNull);

      final parsed = await ImportService().parse(json1);
      expect(parsed.preview.backupVersion, 12);
      expect(parsed.preview.worldCount, 2);
      expect(parsed.preview.folderCount, 2);
      await ImportService().execute(parsed);

      final scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      expect(scene.worldId, worldId);
      expect(scene.folderId, childId);
      expect(scene.favorite, isTrue);
      expect(scene.lastOpenedAt, isNotNull);
      final structure = (await DatabaseHelper.instance.getStructureById(
        structureId,
      ))!;
      expect(structure.worldId, worldId);
      expect(structure.folderId, folderId);
      expect(structure.favorite, isTrue);
      expect(structure.lastOpenedAt, isNotNull);

      final path2 = await DatabaseHelper.instance.exportDatabaseToJson(
        directory: dir,
      );
      final map2 =
          jsonDecode(await File(path2).readAsString()) as Map<String, dynamic>;
      map1.remove('exportedAt');
      map2.remove('exportedAt');
      expect(map2, map1);
    },
  );

  test('backups v1 a v11 caem em Meu mundo sem campos novos', () async {
    final now = DateTime.utc(2026).toIso8601String();
    for (var version = 1; version <= 11; version++) {
      final json = jsonEncode({
        'version': version,
        'scenes': [
          {
            'id': 1,
            'name': 'Sala $version',
            'image_path': '',
            'created_at': now,
            'type': 'environment',
          },
        ],
        'hotspots': <Map<String, dynamic>>[],
        'memories': <Map<String, dynamic>>[],
        'associations': <Map<String, dynamic>>[],
        'structures': [
          {
            'id': 1,
            'name': 'Casa $version',
            'kind': 'building',
            'created_at': now,
            'updated_at': now,
          },
        ],
      });
      final parsed = await ImportService().parse(json);
      expect(parsed.preview.backupVersion, version);
      expect(parsed.worlds.single['name'], 'Meu mundo');
      expect(parsed.folders, isEmpty);
      await ImportService().execute(parsed);
      final worlds = await DatabaseHelper.instance.getAllWorlds();
      expect(worlds, hasLength(1));
      expect(worlds.single.name, 'Meu mundo');
      final scene = (await DatabaseHelper.instance.getSceneById(1))!;
      expect(scene.worldId, worlds.single.id);
      expect(scene.folderId, isNull);
      expect(scene.favorite, isFalse);
      expect(scene.lastOpenedAt, isNull);
      final structure = (await DatabaseHelper.instance.getStructureById(1))!;
      expect(structure.worldId, worlds.single.id);
      expect(structure.folderId, isNull);
      expect(structure.favorite, isFalse);
      expect(structure.lastOpenedAt, isNull);
    }
  });

  test(
    'v12 limpa pastas órfãs, ciclos e referências inválidas com aviso',
    () async {
      final now = DateTime.utc(2026).toIso8601String();
      final json = jsonEncode({
        'version': 12,
        'worlds': [
          {'id': 1, 'name': 'Meu mundo', 'created_at': now, 'updated_at': now},
        ],
        'folders': [
          {
            'id': 1,
            'world_id': 1,
            'parent_id': 2,
            'name': 'Ciclo A',
            'sort_order': 0,
            'created_at': now,
            'updated_at': now,
          },
          {
            'id': 2,
            'world_id': 1,
            'parent_id': 1,
            'name': 'Ciclo B',
            'sort_order': 1,
            'created_at': now,
            'updated_at': now,
          },
          {
            'id': 3,
            'world_id': 1,
            'parent_id': 999,
            'name': 'Órfã',
            'sort_order': 2,
            'created_at': now,
            'updated_at': now,
          },
          {
            'id': 4,
            'world_id': 999,
            'parent_id': null,
            'name': 'Mundo inválido',
            'sort_order': 0,
            'created_at': now,
            'updated_at': now,
          },
        ],
        'scenes': [
          {
            'id': 1,
            'name': 'Sem mundo',
            'image_path': '',
            'created_at': now,
            'type': 'environment',
            'world_id': 999,
            'folder_id': 4,
            'favorite': 0,
            'last_opened_at': null,
          },
          {
            'id': 2,
            'name': 'Pasta sumida',
            'image_path': '',
            'created_at': now,
            'type': 'environment',
            'world_id': 1,
            'folder_id': 999,
            'favorite': 0,
            'last_opened_at': null,
          },
          {
            'id': 3,
            'name': 'Válida',
            'image_path': '',
            'created_at': now,
            'type': 'environment',
            'world_id': 1,
            'folder_id': 2,
            'favorite': 1,
            'last_opened_at': now,
          },
        ],
        'hotspots': <Map<String, dynamic>>[],
        'memories': <Map<String, dynamic>>[],
        'associations': <Map<String, dynamic>>[],
      });

      final parsed = await ImportService().parse(json);
      expect(parsed.folders, hasLength(3));
      expect(parsed.folders.any((row) => row['id'] == 4), isFalse);
      expect(
        parsed.folders.where((row) => row['id'] == 1).single['parent_id'],
        isNull,
      );
      expect(
        parsed.folders.where((row) => row['id'] == 3).single['parent_id'],
        isNull,
      );
      expect(parsed.scenes[0]['world_id'], 1);
      expect(parsed.scenes[0]['folder_id'], isNull);
      expect(parsed.scenes[1]['folder_id'], isNull);
      expect(parsed.scenes[2]['folder_id'], 2);
      expect(parsed.scenes[2]['favorite'], 1);
      expect(parsed.preview.warnings.any((w) => w.contains('ciclo')), isTrue);
      expect(
        parsed.preview.warnings.any((w) => w.contains('pai inválido')),
        isTrue,
      );
      expect(
        parsed.preview.warnings.any((w) => w.contains('mundo inexistente')),
        isTrue,
      );
      expect(
        parsed.preview.warnings.any((w) => w.contains('pasta inválida')),
        isTrue,
      );

      await ImportService().execute(parsed);
      expect(await DatabaseHelper.instance.getAllWorlds(), hasLength(1));
      expect(await DatabaseHelper.instance.getAllFolders(), hasLength(3));
      final valid = (await DatabaseHelper.instance.getSceneById(3))!;
      expect(valid.worldId, 1);
      expect(valid.folderId, 2);
      expect(valid.favorite, isTrue);
      expect(valid.lastOpenedAt, isNotNull);
    },
  );
}
