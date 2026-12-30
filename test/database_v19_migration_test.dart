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

  test('migra v19 para v20 criando surface_layers sem perder dados', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v19_');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'ske_v19.db');
    final v19 = await openDatabase(
      path,
      version: 19,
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
          CREATE TABLE custom_prefabs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'medium',
            blocks_json TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
    await v19.insert('scenes', {
      'id': 7,
      'name': 'Cena v19',
      'image_path': 'assets/salar.jpg',
      'created_at': DateTime.utc(2026).toIso8601String(),
    });
    await v19.insert('custom_prefabs', {
      'name': 'Prefab v19',
      'category': 'small',
      'blocks_json': '[]',
      'created_at': DateTime.utc(2026).toIso8601String(),
      'updated_at': DateTime.utc(2026).toIso8601String(),
    });
    await v19.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;
    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 20);

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      ['surface_layers'],
    );
    expect(tables, hasLength(1));
    final columns = await db.rawQuery('PRAGMA table_info(surface_layers)');
    expect(
      columns.map((row) => row['name']),
      containsAll(<String>[
        'id',
        'target_type',
        'target_id',
        'image_path',
        'z_order',
        'offset_x',
        'offset_y',
        'scale',
        'rotation_deg',
        'opacity',
        'visible',
        'crop_rect_json',
        'created_at',
      ]),
    );
    final scene = await db.query('scenes', where: 'id = ?', whereArgs: [7]);
    expect(scene.single['name'], 'Cena v19');
    final prefab = await db.query('custom_prefabs');
    expect(prefab.single['name'], 'Prefab v19');
  });
}
