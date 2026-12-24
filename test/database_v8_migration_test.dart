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

  test('migra v8 para v11 preservando peças e criando target nulo', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v8_');
    final path = p.join(dir.path, 'ske_v8.db');

    final v8 = await openDatabase(
      path,
      version: 8,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE scenes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE scene_parts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            scene_id INTEGER NOT NULL,
            part_type TEXT NOT NULL,
            x REAL NOT NULL DEFAULT 0,
            y REAL NOT NULL DEFAULT 0,
            z REAL NOT NULL DEFAULT 0,
            width REAL NOT NULL,
            height REAL NOT NULL,
            depth REAL NOT NULL DEFAULT 0,
            rotation REAL NOT NULL DEFAULT 0,
            color INTEGER,
            image_path TEXT,
            memory_id INTEGER,
            z_order INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );
    await v8.insert('scenes', {
      'id': 1,
      'name': 'Ambiente v8',
      'image_path': '',
      'created_at': DateTime.utc(2026).toIso8601String(),
    });
    await v8.insert('scene_parts', {
      'id': 7,
      'scene_id': 1,
      'part_type': 'piece_wall_front',
      'width': 0,
      'height': 0,
      'image_path': '/memoria/parede.png',
    });
    await v8.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 15);

    final columns = await db.rawQuery('PRAGMA table_info(scene_parts)');
    final names = columns.map((row) => row['name']).toSet();
    expect(names, contains('target_scene_id'));

    final parts = await DatabaseHelper.instance.getScenePartsForScene(1);
    expect(parts, hasLength(1));
    expect(parts.single.id, 7);
    expect(parts.single.partType, 'piece_wall_front');
    expect(parts.single.imagePath, '/memoria/parede.png');
    expect(parts.single.targetSceneId, isNull);
  });
}
