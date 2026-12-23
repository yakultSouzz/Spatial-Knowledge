import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/scene.dart';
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

  test('CRUD de cutouts e room_objects', () async {
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Vaso',
        imagePath: '/tmp/vaso.png',
        category: 'prop',
        aspect: 0.5,
        createdAt: DateTime.utc(2026),
      ),
    );
    final objectId = await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/copia.png',
        x: 0.5,
        z: -0.25,
        y: 0.1,
        heightM: 1.2,
        rotationYDeg: 90,
        layer: 1,
        label: 'Vaso azul',
        createdAt: DateTime.utc(2026),
      ),
    );

    final cutout = await DatabaseHelper.instance.getCutoutById(cutoutId);
    expect(cutout?.name, 'Vaso');
    expect(cutout?.aspect, 0.5);
    await DatabaseHelper.instance.updateCutout(
      cutout!.copyWith(name: 'Vaso grande', category: 'architecture'),
    );
    expect(
      (await DatabaseHelper.instance.getCutoutById(cutoutId))?.category,
      'architecture',
    );

    final object = (await DatabaseHelper.instance
        .getRoomObjectsForEnvironment(envId)).single;
    expect(object.id, objectId);
    expect(object.label, 'Vaso azul');
    expect(object.rotationYDeg, 90);
    expect(object.layer, 1);
    await DatabaseHelper.instance.updateRoomObject(
      object.copyWith(
        heightM: 2.0,
        x: 1.0,
        layer: 3,
        clearLabel: true,
      ),
    );
    final updated = (await DatabaseHelper.instance
        .getRoomObjectsForEnvironment(envId)).single;
    expect(updated.heightM, 2.0);
    expect(updated.x, 1.0);
    expect(updated.layer, 3);
    expect(updated.label, isNull);

    expect(await DatabaseHelper.instance.deleteRoomObject(objectId), 1);
    expect(
      await DatabaseHelper.instance.getRoomObjectsForEnvironment(envId),
      isEmpty,
    );
    expect(await DatabaseHelper.instance.deleteCutout(cutoutId), 1);
    expect(await DatabaseHelper.instance.getAllCutouts(), isEmpty);
  });

  test('excluir ambiente remove room_objects e preserva cutout', () async {
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Mesa',
        imagePath: '/tmp/mesa.png',
        aspect: 2,
        createdAt: DateTime.utc(2026),
      ),
    );
    await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/mesa.png',
        createdAt: DateTime.utc(2026),
      ),
    );

    await DatabaseHelper.instance.deleteScene(envId);
    expect(await DatabaseHelper.instance.getAllRoomObjects(), isEmpty);
    expect(await DatabaseHelper.instance.getAllCutouts(), hasLength(1));
  });

  test('excluir cutout da biblioteca não apaga objeto colocado', () async {
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Planta',
        imagePath: '/tmp/planta.png',
        aspect: 1,
        createdAt: DateTime.utc(2026),
      ),
    );
    await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/copia_planta.png',
        createdAt: DateTime.utc(2026),
      ),
    );
    await DatabaseHelper.instance.deleteCutout(cutoutId);
    final object = (await DatabaseHelper.instance
        .getRoomObjectsForEnvironment(envId)).single;
    expect(object.imagePath, '/tmp/copia_planta.png');
    expect(object.cutoutId, cutoutId);
  });

  test('exportar e importar v8 é idempotente e v7 importa vazio', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v8_json_');
    addTearDown(() => dir.delete(recursive: true));
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Cadeira',
        imagePath: '/tmp/cadeira.png',
        aspect: 0.6,
        createdAt: DateTime.utc(2026),
      ),
    );
    final objectId = await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/copia_cadeira.png',
        x: 0.75,
        z: 0.25,
        heightM: 0.9,
        rotationYDeg: 180,
        layer: 2,
        label: 'Cadeira da mesa',
        billboard: true,
        createdAt: DateTime.utc(2026),
      ),
    );
    await DatabaseHelper.instance.insertObjectMemory(
      ObjectMemory(
        roomObjectId: objectId,
        title: 'Cadeira da mesa',
        body: 'Fica perto da janela',
        tags: 'sala,mobilia',
        locusNumber: 1,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );

    final path1 = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: dir,
    );
    final map1 = jsonDecode(await File(path1).readAsString())
        as Map<String, dynamic>;
    expect(map1['version'], 10);
    expect((map1['cutouts'] as List), hasLength(1));
    expect((map1['roomObjects'] as List), hasLength(1));
    expect((map1['roomObjects'] as List).single['billboard'], 1);
    expect((map1['objectMemories'] as List), hasLength(1));

    final parsed = await ImportService().parse(jsonEncode(map1));
    expect(parsed.preview.backupVersion, 10);
    expect(parsed.preview.cutoutCount, 1);
    expect(parsed.preview.roomObjectCount, 1);
    expect(parsed.preview.objectMemoryCount, 1);
    await ImportService().execute(parsed);
    final restored = (await DatabaseHelper.instance
        .getObjectMemoriesForEnvironment(envId)).single;
    expect(restored.title, 'Cadeira da mesa');
    expect(restored.tags, 'sala,mobilia');
    expect(restored.locusNumber, 1);
    expect(
      (await DatabaseHelper.instance.getRoomObjectsForEnvironment(envId))
          .single
          .billboard,
      isTrue,
    );

    final path2 = await DatabaseHelper.instance.exportDatabaseToJson(
      directory: dir,
    );
    final map2 = jsonDecode(await File(path2).readAsString())
        as Map<String, dynamic>;
    map1.remove('exportedAt');
    map2.remove('exportedAt');
    expect(map2, map1);

    final v7 = await ImportService().parse(
      '{"version": 7, "scenes": [], "hotspots": [], '
      '"memories": [], "associations": []}',
    );
    expect(v7.preview.backupVersion, 7);
    expect(v7.cutouts, isEmpty);
    expect(v7.roomObjects, isEmpty);
    await ImportService().execute(v7);
    expect(await DatabaseHelper.instance.getAllCutouts(), isEmpty);
    expect(await DatabaseHelper.instance.getAllRoomObjects(), isEmpty);
  });

  test('memórias de objeto: numeração Loci, exclusão e billboard', () async {
    final envId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: '',
        createdAt: DateTime.utc(2026),
        type: 'environment',
        width: 4,
        depth: 4,
        height: 3,
      ),
    );
    final cutoutId = await DatabaseHelper.instance.insertCutout(
      Cutout(
        name: 'Vaso',
        imagePath: '/tmp/vaso.png',
        aspect: 1,
        createdAt: DateTime.utc(2026),
      ),
    );
    final firstId = await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/vaso.png',
        billboard: true,
        createdAt: DateTime.utc(2026),
      ),
    );
    final secondId = await DatabaseHelper.instance.insertRoomObject(
      RoomObject(
        environmentId: envId,
        cutoutId: cutoutId,
        imagePath: '/tmp/vaso.png',
        createdAt: DateTime.utc(2026),
      ),
    );
    expect(await DatabaseHelper.instance.nextLocusNumber(envId), 1);
    final firstMemory = ObjectMemory(
      roomObjectId: firstId,
      title: 'Primeiro',
      body: 'Perto da janela',
      tags: 'sala, vaso',
      imagePath: '/tmp/memoria_vaso.png',
      locusNumber: 1,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    final firstMemoryId = await DatabaseHelper.instance.insertObjectMemory(
      firstMemory,
    );
    expect(await DatabaseHelper.instance.nextLocusNumber(envId), 2);
    await DatabaseHelper.instance.insertObjectMemory(
      ObjectMemory(
        roomObjectId: secondId,
        title: 'Segundo',
        locusNumber: 2,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    expect(
      (await DatabaseHelper.instance.getObjectMemoriesForEnvironment(envId))
          .map((m) => m.locusNumber),
      [1, 2],
    );
    final bundled = await DatabaseHelper.instance
        .getRoomObjectsWithMemoriesForEnvironment(envId);
    expect(bundled.objects.map((o) => o.id), [firstId, secondId]);
    expect(bundled.memories.map((m) => m.locusNumber), [1, 2]);
    expect(bundled.memories.first.body, 'Perto da janela');
    expect(bundled.memories.first.tags, 'sala, vaso');
    expect(bundled.memories.first.imagePath, '/tmp/memoria_vaso.png');
    final saved = (await DatabaseHelper.instance
        .getRoomObjectsForEnvironment(envId))
        .firstWhere((o) => o.id == firstId);
    expect(saved.billboard, isTrue);
    await DatabaseHelper.instance.updateRoomObject(
      saved.copyWith(billboard: false),
    );
    expect(
      (await DatabaseHelper.instance.getRoomObjectsForEnvironment(envId))
          .firstWhere((o) => o.id == firstId)
          .billboard,
      isFalse,
    );

    await DatabaseHelper.instance.deleteObjectMemory(firstMemoryId);
    expect(
      await DatabaseHelper.instance.getObjectMemoryForRoomObject(firstId),
      isNull,
    );
    expect(
      (await DatabaseHelper.instance.getObjectMemoriesForEnvironment(envId))
          .single
          .title,
      'Segundo',
    );
    await DatabaseHelper.instance.insertObjectMemory(
      ObjectMemory(
        roomObjectId: firstId,
        title: 'Terceiro',
        locusNumber: await DatabaseHelper.instance.nextLocusNumber(envId),
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    expect(
      (await DatabaseHelper.instance.getObjectMemoryForRoomObject(firstId))
          ?.locusNumber,
      3,
    );

    await DatabaseHelper.instance.deleteRoomObject(secondId);
    expect(
      await DatabaseHelper.instance.getObjectMemoryForRoomObject(secondId),
      isNull,
    );
    await DatabaseHelper.instance.deleteScene(envId);
    expect(await DatabaseHelper.instance.getAllObjectMemories(), isEmpty);
  });
}
