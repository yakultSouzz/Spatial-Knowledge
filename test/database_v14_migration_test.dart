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

  test('migra v14 para v15 adicionando vinculo sem perder blocos', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v14_');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'ske_v14.db');
    final now = DateTime.utc(2026).toIso8601String();
    final v14 = await openDatabase(
      path,
      version: 14,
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
            sort_order INTEGER NOT NULL DEFAULT 0,
            image_path TEXT,
            color INTEGER,
            door_face TEXT
          )
        ''');
      },
    );
    await v14.insert('structures', {
      'id': 1,
      'name': 'Origem',
      'kind': 'building',
      'created_at': now,
      'updated_at': now,
    });
    await v14.insert('structures', {
      'id': 2,
      'name': 'Destino',
      'kind': 'planet',
      'created_at': now,
      'updated_at': now,
    });
    await v14.insert('structure_blocks', {
      'id': 7,
      'structure_id': 1,
      'scene_id': null,
      'shape': 'box',
      'label': 'Portal',
      'pos_x': 1,
      'pos_y': 2,
      'pos_z': 3,
      'rot_y': 0,
      'size_w': 4,
      'size_d': 5,
      'size_h': 3,
      'sort_order': 0,
      'color': 0xFFD8B65A,
      'door_face': 'east',
    });
    await v14.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;
    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 16);
    final columns = await db.rawQuery('PRAGMA table_info(structure_blocks)');
    expect(
      columns.map((row) => row['name']),
      containsAll(<String>['link_kind', 'linked_structure_id']),
    );
    final block = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(block.id, 7);
    expect(block.label, 'Portal');
    expect(block.posX, 1);
    expect(block.posY, 2);
    expect(block.posZ, 3);
    expect(block.color, 0xFFD8B65A);
    expect(block.doorFace, 'east');
    expect(block.linkKind, isNull);
    expect(block.linkedStructureId, isNull);

    await DatabaseHelper.instance.updateStructureBlock(
      block.copyWith(linkKind: 'planet', linkedStructureId: 2),
    );
    final linked = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(linked.linkKind, 'planet');
    expect(linked.linkedStructureId, 2);
    await DatabaseHelper.instance.updateStructureBlock(
      linked.copyWith(clearLink: true),
    );
    final cleared = (await DatabaseHelper.instance.getBlocksForStructure(1))
        .single;
    expect(cleared.linkKind, isNull);
    expect(cleared.linkedStructureId, isNull);
  });
}
