import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/world.dart';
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

  Future<int> addScene(String name, {int? worldId, int? folderId}) async {
    return DatabaseHelper.instance.insertScene(
      Scene(
        name: name,
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
        worldId: worldId,
        folderId: folderId,
      ),
    );
  }

  Future<int> addStructure(String name, {int? worldId, int? folderId}) async {
    return DatabaseHelper.instance.insertStructure(
      Structure(
        name: name,
        kind: 'building',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        worldId: worldId,
        folderId: folderId,
      ),
    );
  }

  test(
    'banco novo nasce com Meu mundo e inserções antigas ganham mundo padrão',
    () async {
      final worlds = await DatabaseHelper.instance.getAllWorlds();
      expect(worlds, hasLength(1));
      expect(worlds.single.name, 'Meu mundo');
      final sceneId = await addScene('Sala');
      final structureId = await addStructure('Casa');
      final scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      final structure = (await DatabaseHelper.instance.getStructureById(
        structureId,
      ))!;
      expect(scene.worldId, worlds.single.id);
      expect(structure.worldId, worlds.single.id);
      expect(scene.favorite, isFalse);
      expect(scene.lastOpenedAt, isNull);
    },
  );

  test('mundos e pastas CRUD, pastas aninhadas e anti-ciclo', () async {
    final now = DateTime.utc(2026);
    final secondWorldId = await DatabaseHelper.instance.insertWorld(
      World(name: 'Mundo B', createdAt: now, updatedAt: now),
    );
    await DatabaseHelper.instance.renameWorld(secondWorldId, 'Mundo B2');
    expect(
      (await DatabaseHelper.instance.getWorldById(secondWorldId))!.name,
      'Mundo B2',
    );

    final defaultWorldId = await DatabaseHelper.instance
        .getOrCreateDefaultWorld();
    final rootId = await DatabaseHelper.instance.insertFolder(
      Folder(
        worldId: defaultWorldId,
        name: 'Projetos',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final childId = await DatabaseHelper.instance.insertFolder(
      Folder(
        worldId: defaultWorldId,
        parentId: rootId,
        name: 'Subpasta',
        sortOrder: 1,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(
      await DatabaseHelper.instance.wouldCreateFolderCycle(rootId, childId),
      isTrue,
    );
    await expectLater(
      DatabaseHelper.instance.reparentFolder(rootId, childId),
      throwsArgumentError,
    );
    await DatabaseHelper.instance.reparentFolder(childId, null);
    expect(
      (await DatabaseHelper.instance.getFolderById(childId))!.parentId,
      isNull,
    );
    await DatabaseHelper.instance.renameFolder(childId, 'Subpasta 2');
    expect(
      (await DatabaseHelper.instance.getFolderById(childId))!.name,
      'Subpasta 2',
    );
    expect(
      await DatabaseHelper.instance.getFoldersForWorld(defaultWorldId),
      hasLength(2),
    );
  });

  test(
    'mover itens entre pastas/mundos valida pasta e preserva updateScene',
    () async {
      final now = DateTime.utc(2026);
      final worldA = await DatabaseHelper.instance.getOrCreateDefaultWorld();
      final worldB = await DatabaseHelper.instance.insertWorld(
        World(name: 'Mundo B', createdAt: now, updatedAt: now),
      );
      final folderA = await DatabaseHelper.instance.insertFolder(
        Folder(worldId: worldA, name: 'A', createdAt: now, updatedAt: now),
      );
      final folderB = await DatabaseHelper.instance.insertFolder(
        Folder(worldId: worldB, name: 'B', createdAt: now, updatedAt: now),
      );
      final sceneId = await addScene('Sala');
      final structureId = await addStructure('Casa');
      await DatabaseHelper.instance.moveSceneToFolder(
        sceneId,
        worldId: worldB,
        folderId: folderB,
      );
      await DatabaseHelper.instance.moveStructureToFolder(
        structureId,
        worldId: worldB,
        folderId: null,
      );
      await expectLater(
        DatabaseHelper.instance.moveSceneToFolder(
          sceneId,
          worldId: worldA,
          folderId: folderB,
        ),
        throwsArgumentError,
      );
      var scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      expect(scene.worldId, worldB);
      expect(scene.folderId, folderB);
      final structure = (await DatabaseHelper.instance.getStructureById(
        structureId,
      ))!;
      expect(structure.worldId, worldB);
      expect(structure.folderId, isNull);

      await DatabaseHelper.instance.setSceneFavorite(sceneId, true);
      await DatabaseHelper.instance.markSceneOpened(sceneId);
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      expect(scene.favorite, isTrue);
      expect(scene.lastOpenedAt, isNotNull);
      await DatabaseHelper.instance.updateScene(
        scene.copyWith(name: 'Sala nova'),
      );
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      expect(scene.name, 'Sala nova');
      expect(scene.worldId, worldB);
      expect(scene.folderId, folderB);
      expect(scene.favorite, isTrue);
      expect(scene.lastOpenedAt, isNotNull);

      await DatabaseHelper.instance.moveSceneToFolder(
        sceneId,
        worldId: worldA,
        folderId: folderA,
      );
      scene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      expect(scene.worldId, worldA);
      expect(scene.folderId, folderA);
    },
  );

  test(
    'excluir pasta move subpastas e itens para o pai sem perder dados',
    () async {
      final now = DateTime.utc(2026);
      final worldId = await DatabaseHelper.instance.getOrCreateDefaultWorld();
      final parentId = await DatabaseHelper.instance.insertFolder(
        Folder(worldId: worldId, name: 'Pai', createdAt: now, updatedAt: now),
      );
      final targetId = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: worldId,
          parentId: parentId,
          name: 'Alvo',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final childId = await DatabaseHelper.instance.insertFolder(
        Folder(
          worldId: worldId,
          parentId: targetId,
          name: 'Filha',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final sceneInTarget = await addScene(
        'Sala',
        worldId: worldId,
        folderId: targetId,
      );
      final sceneInChild = await addScene(
        'Quarto',
        worldId: worldId,
        folderId: childId,
      );
      final structureInTarget = await addStructure(
        'Casa',
        worldId: worldId,
        folderId: targetId,
      );

      await DatabaseHelper.instance.deleteFolder(targetId);

      expect((await DatabaseHelper.instance.getFolderById(targetId)), isNull);
      expect(
        (await DatabaseHelper.instance.getFolderById(childId))!.parentId,
        parentId,
      );
      expect(
        (await DatabaseHelper.instance.getSceneById(sceneInTarget))!.folderId,
        parentId,
      );
      expect(
        (await DatabaseHelper.instance.getSceneById(sceneInChild))!.folderId,
        childId,
      );
      expect(
        (await DatabaseHelper.instance.getStructureById(structureInTarget))!
            .folderId,
        parentId,
      );
    },
  );

  test('excluir mundo exige vazio e nunca remove o último mundo', () async {
    final now = DateTime.utc(2026);
    final defaultId = await DatabaseHelper.instance.getOrCreateDefaultWorld();
    expect(await DatabaseHelper.instance.deleteWorld(defaultId), 0);

    final worldB = await DatabaseHelper.instance.insertWorld(
      World(name: 'B', createdAt: now, updatedAt: now),
    );
    final sceneId = await addScene('Sala', worldId: worldB);
    expect(await DatabaseHelper.instance.deleteWorld(worldB), 0);
    await DatabaseHelper.instance.deleteScene(sceneId);

    final folderId = await DatabaseHelper.instance.insertFolder(
      Folder(worldId: worldB, name: 'Pasta', createdAt: now, updatedAt: now),
    );
    expect(await DatabaseHelper.instance.deleteWorld(worldB), 0);
    await DatabaseHelper.instance.deleteFolder(folderId);
    expect(await DatabaseHelper.instance.deleteWorld(worldB), 1);
    expect(await DatabaseHelper.instance.getWorldById(worldB), isNull);
    expect(await DatabaseHelper.instance.getAllWorlds(), hasLength(1));
  });
}
