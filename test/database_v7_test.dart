import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('banco novo já nasce em v11 com colunas de guias e on_ground', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final db = await DatabaseHelper.instance.database;

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 16);

    final columns = await db.rawQuery('PRAGMA table_info(scenes)');
    final names = columns.map((row) => row['name']).toSet();
    final hotspotColumns = await db.rawQuery('PRAGMA table_info(hotspots)');
    final hotspotNames = hotspotColumns.map((row) => row['name']).toSet();
    final partColumns = await db.rawQuery('PRAGMA table_info(scene_parts)');
    final partNames = partColumns.map((row) => row['name']).toSet();
    expect(hotspotNames, contains('on_ground'));
    expect(partNames, contains('target_scene_id'));
    final blockColumns = await db.rawQuery(
      'PRAGMA table_info(structure_blocks)',
    );
    expect(
      blockColumns.map((row) => row['name']).toSet(),
      containsAll(<String>['image_path', 'color']),
    );
    expect(
      names,
      containsAll(<String>[
        'vp_mode',
        'vp1_x',
        'vp1_y',
        'vp2_x',
        'vp2_y',
        'vp3_x',
        'vp3_y',
        'horizon_y',
        'floor_y',
      ]),
    );
  });

  test('salva e lê guias sem mexer nos outros campos', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );

    final id = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Cena com guias',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
      ),
    );
    final semGuias = await DatabaseHelper.instance.getSceneById(id);
    expect(semGuias?.vpMode, 0);
    expect(semGuias?.vp1X, isNull);
    expect(semGuias?.horizonY, isNull);

    final updated = await DatabaseHelper.instance.updateSceneGuides(
      id,
      mode: 2,
      vp1X: 0.2,
      vp1Y: 0.4,
      vp2X: 0.8,
      vp2Y: 0.4,
      horizonY: 0.4,
    );
    expect(updated, 1);

    final comGuias = await DatabaseHelper.instance.getSceneById(id);
    expect(comGuias?.name, 'Cena com guias');
    expect(comGuias?.imagePath, 'assets/salar.jpg');
    expect(comGuias?.vpMode, 2);
    expect(comGuias?.vp1X, closeTo(0.2, 1e-9));
    expect(comGuias?.vp2Y, closeTo(0.4, 1e-9));
    expect(comGuias?.vp3X, isNull);
    expect(comGuias?.horizonY, closeTo(0.4, 1e-9));
  });

  test('cria portal na peça e limpa preservando imagem e memória', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Portal',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
        type: 'environment',
      ),
    );

    await DatabaseHelper.instance.setPiecePortalTarget(
      sceneId,
      'piece_wall_front',
      42,
    );
    var parts = await DatabaseHelper.instance.getScenePartsForScene(sceneId);
    expect(parts, hasLength(1));
    expect(parts.single.targetSceneId, 42);
    expect(parts.single.width, 0);
    expect(parts.single.height, 0);
    expect(parts.single.depth, 0);

    await DatabaseHelper.instance.setPiecePortalTarget(
      sceneId,
      'piece_wall_front',
      43,
    );
    parts = await DatabaseHelper.instance.getScenePartsForScene(sceneId);
    expect(parts.single.targetSceneId, 43);

    final memoryId = await DatabaseHelper.instance.insertMemory(
      Memory(
        title: 'Lembrança',
        contentMarkdown: 'Texto',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    await DatabaseHelper.instance.updateScenePart(
      parts.single.copyWith(
        imagePath: '/memoria/parede.png',
        memoryId: memoryId,
      ),
    );
    await DatabaseHelper.instance.clearPiecePortalTarget(
      sceneId,
      'piece_wall_front',
    );
    parts = await DatabaseHelper.instance.getScenePartsForScene(sceneId);
    expect(parts, hasLength(1));
    expect(parts.single.targetSceneId, isNull);
    expect(parts.single.imagePath, '/memoria/parede.png');
    expect(parts.single.memoryId, memoryId);
  });

  test('limpar portal sem imagem nem memória apaga a linha da peça', () async {
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Portal vazio',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.now(),
        type: 'environment',
      ),
    );

    await DatabaseHelper.instance.setPiecePortalTarget(
      sceneId,
      'piece_floor',
      7,
    );
    await DatabaseHelper.instance.clearPiecePortalTarget(
      sceneId,
      'piece_floor',
    );

    expect(
      await DatabaseHelper.instance.getScenePartsForScene(sceneId),
      isEmpty,
    );
  });
}
