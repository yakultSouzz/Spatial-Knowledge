import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/structure.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('migra v10 para v11 adicionando imagem/cor sem perder blocos', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v10_');
    final path = p.join(dir.path, 'ske_v10.db');
    final now = DateTime.now().toIso8601String();

    final v10 = await openDatabase(
      path,
      version: 10,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE structures (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'building',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE structure_blocks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            structure_id INTEGER NOT NULL,
            scene_id INTEGER,
            shape TEXT NOT NULL DEFAULT 'box',
            label TEXT,
            pos_x REAL NOT NULL DEFAULT 0,
            pos_y REAL NOT NULL DEFAULT 0,
            pos_z REAL NOT NULL DEFAULT 0,
            rot_y REAL NOT NULL DEFAULT 0,
            size_w REAL NOT NULL,
            size_d REAL NOT NULL,
            size_h REAL NOT NULL,
            sort_order INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );
    await v10.insert('structures', {
      'id': 3,
      'name': 'Cidade v10',
      'kind': 'city',
      'created_at': now,
      'updated_at': now,
    });
    await v10.insert('structure_blocks', {
      'id': 9,
      'structure_id': 3,
      'shape': 'box',
      'label': 'Térreo',
      'size_w': 4.0,
      'size_d': 5.0,
      'size_h': 3.0,
      'sort_order': 0,
    });
    await v10.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;
    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 14);

    final columns = await db.rawQuery('PRAGMA table_info(structure_blocks)');
    final names = columns.map((row) => row['name']).toSet();
    expect(names, containsAll(<String>['image_path', 'color']));

    final structure = await DatabaseHelper.instance.getStructureById(3);
    expect(structure, isA<Structure>());
    expect(structure!.name, 'Cidade v10');
    final blocks = await DatabaseHelper.instance.getBlocksForStructure(3);
    expect(blocks.single.label, 'Térreo');
    expect(blocks.single.sizeW, 4);
    expect(blocks.single.imagePath, isNull);
    expect(blocks.single.color, isNull);
  });
}
