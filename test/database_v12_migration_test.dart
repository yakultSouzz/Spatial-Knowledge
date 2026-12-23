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

  test('migra v12 para v13 criando billboard e object_memories', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v12_');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, 'ske_v12.db');
    final now = DateTime.utc(2026).toIso8601String();
    final v12 = await openDatabase(
      path,
      version: 12,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cutouts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'prop',
            aspect REAL NOT NULL DEFAULT 1.0,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE room_objects (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            environment_id INTEGER NOT NULL,
            cutout_id INTEGER NOT NULL,
            image_path TEXT NOT NULL,
            x REAL NOT NULL DEFAULT 0,
            z REAL NOT NULL DEFAULT 0,
            y REAL NOT NULL DEFAULT 0,
            height_m REAL NOT NULL DEFAULT 1.0,
            rotation_y_deg REAL NOT NULL DEFAULT 0,
            layer INTEGER NOT NULL DEFAULT 2,
            label TEXT,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    await v12.insert('cutouts', {
      'id': 1,
      'name': 'Vaso',
      'image_path': '/tmp/vaso.png',
      'category': 'prop',
      'aspect': 1.0,
      'created_at': now,
    });
    await v12.insert('room_objects', {
      'id': 7,
      'environment_id': 3,
      'cutout_id': 1,
      'image_path': '/tmp/vaso.png',
      'created_at': now,
    });
    await v12.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;
    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 14);
    final columns = await db.rawQuery('PRAGMA table_info(room_objects)');
    expect(columns.map((row) => row['name']), contains('billboard'));
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = 'object_memories'",
    );
    expect(tables, hasLength(1));
    final objects = await DatabaseHelper.instance.getAllRoomObjects();
    expect(objects.single.billboard, isFalse);
  });
}
