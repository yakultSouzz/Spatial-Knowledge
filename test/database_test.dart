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
}
