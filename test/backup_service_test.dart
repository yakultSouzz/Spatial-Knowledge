import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/services/backup_service.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/room_object.dart';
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

  test('exporta zip com backup.json e imagens locais', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_export_');
    addTearDown(() => dir.delete(recursive: true));
    final sceneImage = File(p.join(dir.path, 'cena foto.png'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    final iconImage = File(p.join(dir.path, 'icone.jpg'))
      ..writeAsBytesSync([5, 6, 7]);

    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: sceneImage.path,
        createdAt: DateTime.utc(2026),
        floorY: 0.5,
      ),
    );
    await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.5,
        yCoord: 0.8,
        type: 'memory',
        label: 'Vaso',
        customIconPath: iconImage.path,
        onGround: true,
      ),
    );

    final zipPath = await BackupService().exportZip(directory: dir);
    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final names = archive.map((file) => file.name).toList();

    expect(names, contains('backup.json'));
    expect(names.where((name) => name.startsWith('images/')), hasLength(2));
    final backup = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(
      (backup['scenes'] as List).single['image_path'],
      startsWith('images/'),
    );
    expect(
      (backup['hotspots'] as List).single['customIconPath'],
      startsWith('images/'),
    );
    expect((backup['hotspots'] as List).single['on_ground'], 1);
    final imageEntry = archive.files.firstWhere(
      (file) => file.name.startsWith('images/'),
    );
    expect(imageEntry.content, isNotEmpty);
  });

  test('importa zip, copia imagens e restaura caminhos', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_roundtrip_');
    final mediaDir = await Directory.systemTemp.createTemp('ske_backup_media_');
    addTearDown(() => dir.delete(recursive: true));
    addTearDown(() => mediaDir.delete(recursive: true));
    final imageBytes = [10, 20, 30, 40];
    final sceneImage = File(p.join(dir.path, 'sala.png'))
      ..writeAsBytesSync(imageBytes);

    final sceneId = await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Sala',
        imagePath: sceneImage.path,
        createdAt: DateTime.utc(2026),
        floorY: 0.5,
      ),
    );
    await DatabaseHelper.instance.insertHotspot(
      Hotspot(
        sceneId: sceneId,
        xCoord: 0.4,
        yCoord: 0.8,
        type: 'memory',
        label: 'Mesa',
        onGround: true,
      ),
    );
    final zipPath = await BackupService().exportZip(directory: dir);

    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
    );

    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    expect(prepared.parsed.preview.sceneCount, 1);
    expect(prepared.parsed.preview.missingSceneImages, 0);

    await prepared.execute(mediaDirectory: mediaDir);

    final scenes = await DatabaseHelper.instance.getAllScenes();
    final hotspots = await DatabaseHelper.instance.getHotspotsForScene(
      scenes.single.id!,
    );
    expect(scenes.single.imagePath, startsWith(mediaDir.path));
    expect(await File(scenes.single.imagePath).readAsBytes(), imageBytes);
    expect(hotspots.single.onGround, isTrue);
  });

  test('zip com imagem ausente não falha e usa placeholder', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_missing_');
    addTearDown(() => dir.delete(recursive: true));
    final backup = {
      'version': 4,
      'scenes': [
        {
          'id': 1,
          'name': 'Sem foto',
          'image_path': 'images/falta.jpg',
          'created_at': DateTime.utc(2026).toIso8601String(),
        },
      ],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
    };
    final zipPath = await _writeZip(dir, {
      'backup.json': utf8.encode(jsonEncode(backup)),
    });

    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    expect(prepared.parsed.preview.missingSceneImages, 1);
    await prepared.execute(mediaDirectory: dir);

    final scenes = await DatabaseHelper.instance.getAllScenes();
    expect(scenes.single.imagePath, 'assets/salar.jpg');
  });

  test('rejeita zip slip antes de alterar o banco', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_slip_');
    addTearDown(() => dir.delete(recursive: true));
    await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Original',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.utc(2026),
      ),
    );
    final before = (await DatabaseHelper.instance.getAllScenes())
        .map((scene) => scene.name)
        .toList();
    final backup = {
      'version': 4,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': <Map<String, dynamic>>[],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
    };
    final zipPath = await _writeZip(dir, {
      'backup.json': utf8.encode(jsonEncode(backup)),
      '../fora.jpg': [1, 2, 3],
    });

    await expectLater(
      BackupService().prepare(zipPath),
      throwsA(
        isA<ImportException>().having(
          (error) => error.message,
          'message',
          contains('inseguro'),
        ),
      ),
    );
    final after = (await DatabaseHelper.instance.getAllScenes())
        .map((scene) => scene.name)
        .toList();
    expect(after, before);
  });

  test('backup inválido não substitui dados existentes', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_invalid_');
    addTearDown(() => dir.delete(recursive: true));
    await DatabaseHelper.instance.insertScene(
      Scene(
        name: 'Original',
        imagePath: 'assets/salar.jpg',
        createdAt: DateTime.utc(2026),
      ),
    );
    final backup = {
      'version': 4,
      'scenes': <Map<String, dynamic>>[],
      'hotspots': [
        {
          'id': 1,
          'scene_id': 999,
          'x_coord': 0.1,
          'y_coord': 0.1,
          'type': 'memory',
          'label': 'Órfão',
        },
      ],
      'memories': <Map<String, dynamic>>[],
      'associations': <Map<String, dynamic>>[],
      'sceneParts': <Map<String, dynamic>>[],
    };
    final zipPath = await _writeZip(dir, {
      'backup.json': utf8.encode(jsonEncode(backup)),
    });

    await expectLater(
      BackupService().prepare(zipPath),
      throwsA(isA<ImportException>()),
    );
    final scenes = await DatabaseHelper.instance.getAllScenes();
    expect(scenes.single.name, 'Original');
  });

  test('zip v6 preserva estruturas e blocos no round-trip', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_struct_');
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime.utc(2026);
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
      Structure(name: 'Casa', createdAt: now, updatedAt: now),
    );
    final blockId = await DatabaseHelper.instance.addFloorBlock(
      structureId,
      sceneId,
    );
    final originalBlock = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;
    await DatabaseHelper.instance.updateStructureBlock(
      originalBlock.copyWith(doorFace: 'east'),
    );

    final zipPath = await BackupService().exportZip(directory: dir);
    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final backup = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(backup['version'], 12);
    expect((backup['structures'] as List).single['name'], 'Casa');
    expect(
      (backup['structureBlocks'] as List).single['structure_id'],
      structureId,
    );
    expect((backup['structureBlocks'] as List).single['door_face'], 'east');

    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    await prepared.execute(mediaDirectory: dir);

    expect(
      (await DatabaseHelper.instance.getAllStructures()).single.name,
      'Casa',
    );
    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;
    expect(block.sceneId, sceneId);
    expect(block.id, blockId);
    expect(block.doorFace, 'east');
  });

  test('zip v11 preserva vinculos de bloco no round-trip', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_links_');
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime.utc(2026);
    final originId = await DatabaseHelper.instance.insertStructure(
      Structure(name: 'Origem', createdAt: now, updatedAt: now),
    );
    final targetId = await DatabaseHelper.instance.insertStructure(
      Structure(
        name: 'Destino',
        kind: 'planet',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await DatabaseHelper.instance.insertStructureBlock(
      StructureBlock(
        structureId: originId,
        shape: 'box',
        label: 'Portal',
        sizeW: 2,
        sizeD: 2,
        sizeH: 3,
        linkKind: 'portal',
        linkedStructureId: targetId,
      ),
    );

    final zipPath = await BackupService().exportZip(directory: dir);
    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final backup = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(backup['version'], 12);
    final backupBlock = (backup['structureBlocks'] as List).single;
    expect(backupBlock['link_kind'], 'portal');
    expect(backupBlock['linked_structure_id'], targetId);

    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    await prepared.execute(mediaDirectory: dir);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      originId,
    )).single;
    expect(block.linkKind, 'portal');
    expect(block.linkedStructureId, targetId);
  });

  test('zip v7 preserva imagem/cor de forma no round-trip', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_shape_');
    addTearDown(() => dir.delete(recursive: true));
    final image = File(p.join(dir.path, 'forma.png'));
    await image.writeAsBytes(const [10, 20, 30, 40]);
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
      'sphere',
      imagePath: image.path,
      color: 0xFFD8B65A,
    );

    final zipPath = await BackupService().exportZip(directory: dir);
    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final backup = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(
      archive.files.any((file) => file.name.startsWith('images/')),
      isTrue,
    );
    final backupBlock = (backup['structureBlocks'] as List).single;
    expect(backupBlock['shape'], 'sphere');
    expect(backupBlock['color'], 0xFFD8B65A);
    expect(backupBlock['image_path'], startsWith('images/'));

    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    await prepared.execute(mediaDirectory: dir);

    final block = (await DatabaseHelper.instance.getBlocksForStructure(
      structureId,
    )).single;
    expect(block.shape, 'sphere');
    expect(block.color, 0xFFD8B65A);
    expect(block.imagePath, isNotNull);
    expect(File(block.imagePath!).existsSync(), isTrue);
  });

  test('zip com imagem de forma faltando limpa o campo', () async {
    final dir = await Directory.systemTemp.createTemp(
      'ske_backup_shape_missing_',
    );
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime.now().toIso8601String();
    final zipPath = await _writeZip(dir, {
      'backup.json': utf8.encode(
        jsonEncode({
          'version': 7,
          'exportedAt': DateTime.now().toIso8601String(),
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
              'shape': 'cone',
              'size_w': 3,
              'size_d': 3,
              'size_h': 4,
              'image_path': 'images/faltando.png',
            },
          ],
        }),
      ),
    });

    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    expect(
      prepared.parsed.preview.warnings.any((w) => w.contains('forma ausente')),
      isTrue,
    );
    expect(prepared.parsed.structureBlocks.single['image_path'], isNull);
  });

  test('zip v5 preserva portal de face no round-trip', () async {
    final dir = await Directory.systemTemp.createTemp('ske_backup_portal_');
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime.utc(2026);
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

    final zipPath = await BackupService().exportZip(directory: dir);
    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final backup = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(backup['version'], 12);
    expect((backup['sceneParts'] as List).single['target_scene_id'], targetId);

    await DatabaseHelper.instance.replaceAllData(
      scenes: const [],
      hotspots: const [],
      memories: const [],
      associations: const [],
      sceneParts: const [],
    );
    final prepared = await BackupService().prepare(zipPath);
    addTearDown(prepared.dispose);
    await prepared.execute(mediaDirectory: dir);

    final parts = await DatabaseHelper.instance.getScenePartsForScene(originId);
    expect(parts.single.targetSceneId, targetId);
  });
  test(
    'zip v9 preserva cutouts, room_objects e memórias com imagens',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_backup_s9_');
      addTearDown(() => dir.delete(recursive: true));
      final cutoutImage = File(p.join(dir.path, 'vaso.png'))
        ..writeAsBytesSync([1, 2, 3, 4]);
      final objectImage = File(p.join(dir.path, 'vaso_copia.png'))
        ..writeAsBytesSync([5, 6, 7, 8]);
      final memoryImage = File(p.join(dir.path, 'memoria.png'))
        ..writeAsBytesSync([9, 10, 11, 12]);
      final now = DateTime.utc(2026);
      final envId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 4,
          height: 3,
        ),
      );
      final cutoutId = await DatabaseHelper.instance.insertCutout(
        Cutout(
          name: 'Vaso',
          imagePath: cutoutImage.path,
          aspect: 0.5,
          createdAt: now,
        ),
      );
      final objectId = await DatabaseHelper.instance.insertRoomObject(
        RoomObject(
          environmentId: envId,
          cutoutId: cutoutId,
          imagePath: objectImage.path,
          x: 0.5,
          z: 0.25,
          heightM: 1.2,
          rotationYDeg: 90,
          layer: 1,
          label: 'Vaso da mesa',
          billboard: true,
          createdAt: now,
        ),
      );
      await DatabaseHelper.instance.insertObjectMemory(
        ObjectMemory(
          roomObjectId: objectId,
          title: 'Vaso da mesa',
          body: 'Presente da avó',
          tags: 'sala,familia',
          imagePath: memoryImage.path,
          locusNumber: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final zipPath = await BackupService().exportZip(directory: dir);
      final archive = ZipDecoder().decodeBytes(
        await File(zipPath).readAsBytes(),
      );
      final backup = jsonDecode(
        utf8.decode(archive.findFile('backup.json')!.content as List<int>),
      ) as Map<String, dynamic>;
      expect(backup['version'], 12);
      expect(
        (backup['cutouts'] as List).single['image_path'],
        startsWith('images/'),
      );
      expect(
        (backup['roomObjects'] as List).single['image_path'],
        startsWith('images/'),
      );
      expect((backup['roomObjects'] as List).single['billboard'], 1);
      expect(
        (backup['objectMemories'] as List).single['image_path'],
        startsWith('images/'),
      );

      await DatabaseHelper.instance.replaceAllData(
        scenes: const [],
        hotspots: const [],
        memories: const [],
        associations: const [],
      );
      final prepared = await BackupService().prepare(zipPath);
      addTearDown(prepared.dispose);
      expect(prepared.parsed.preview.cutoutCount, 1);
      expect(prepared.parsed.preview.roomObjectCount, 1);
      expect(prepared.parsed.preview.objectMemoryCount, 1);
      await prepared.execute(mediaDirectory: dir);

      final cutout = (await DatabaseHelper.instance.getAllCutouts()).single;
      final object =
          (await DatabaseHelper.instance.getRoomObjectsForEnvironment(envId))
              .single;
      expect(cutout.name, 'Vaso');
      expect(File(cutout.imagePath).existsSync(), isTrue);
      expect(object.label, 'Vaso da mesa');
      expect(object.rotationYDeg, 90);
      expect(object.billboard, isTrue);
      expect(File(object.imagePath).existsSync(), isTrue);
      final memory =
          (await DatabaseHelper.instance.getObjectMemoriesForEnvironment(envId))
              .single;
      expect(memory.title, 'Vaso da mesa');
      expect(memory.body, 'Presente da avó');
      expect(memory.locusNumber, 1);
      expect(File(memory.imagePath!).existsSync(), isTrue);
    },
  );
}

Future<String> _writeZip(Directory dir, Map<String, List<int>> entries) async {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  final path = p.join(dir.path, 'teste.zip');
  await File(path).writeAsBytes(ZipEncoder().encode(archive));
  return path;
}
