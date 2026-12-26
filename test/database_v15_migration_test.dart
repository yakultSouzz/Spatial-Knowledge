import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'migra v15 para v16 criando mundo padrão e colunas de organização',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v15_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'ske_v15.db');
      final now = DateTime.utc(2026).toIso8601String();
      final v15 = await openDatabase(
        path,
        version: 15,
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE scenes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            created_at TEXT NOT NULL,
            type TEXT DEFAULT 'image',
            width REAL,
            depth REAL,
            height REAL
          )
        ''');
          await db.execute('''
          CREATE TABLE structures (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'building',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        },
      );
      await v15.insert('scenes', {
        'id': 3,
        'name': 'Oficina',
        'image_path': '',
        'created_at': now,
        'type': 'environment',
        'width': 4.0,
        'depth': 5.0,
        'height': 2.8,
      });
      await v15.insert('structures', {
        'id': 2,
        'name': 'Ateliê',
        'kind': 'building',
        'created_at': now,
        'updated_at': now,
      });
      await v15.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;
      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 16);

      final sceneColumns = await db.rawQuery('PRAGMA table_info(scenes)');
      expect(
        sceneColumns.map((row) => row['name']),
        containsAll(<String>[
          'world_id',
          'folder_id',
          'favorite',
          'last_opened_at',
        ]),
      );
      final structureColumns = await db.rawQuery(
        'PRAGMA table_info(structures)',
      );
      expect(
        structureColumns.map((row) => row['name']),
        containsAll(<String>[
          'world_id',
          'folder_id',
          'favorite',
          'last_opened_at',
        ]),
      );

      final worlds = await DatabaseHelper.instance.getAllWorlds();
      expect(worlds, hasLength(1));
      expect(worlds.single.name, 'Meu mundo');
      final scene = (await DatabaseHelper.instance.getSceneById(3))!;
      expect(scene.name, 'Oficina');
      expect(scene.worldId, worlds.single.id);
      expect(scene.folderId, isNull);
      expect(scene.favorite, isFalse);
      expect(scene.lastOpenedAt, isNull);
      final structure = (await DatabaseHelper.instance.getStructureById(2))!;
      expect(structure.name, 'Ateliê');
      expect(structure.worldId, worlds.single.id);
      expect(structure.folderId, isNull);
      expect(structure.favorite, isFalse);
      expect(structure.lastOpenedAt, isNull);
      expect(await DatabaseHelper.instance.getAllFolders(), isEmpty);
    },
  );
}
