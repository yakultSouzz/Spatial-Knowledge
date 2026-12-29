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
    'migra v16 para v17 criando notas, rotas e paradas sem perder dados',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v16_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'ske_v16.db');
      final now = DateTime.utc(2026).toIso8601String();
      final v16 = await openDatabase(
        path,
        version: 16,
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE scenes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            created_at TEXT NOT NULL,
            type TEXT DEFAULT 'image',
            world_id INTEGER,
            folder_id INTEGER,
            favorite INTEGER NOT NULL DEFAULT 0,
            last_opened_at TEXT
          )
        ''');
        },
      );
      await v16.insert('scenes', {
        'id': 4,
        'name': 'Sala preservada',
        'image_path': '',
        'created_at': now,
        'type': 'environment',
        'world_id': 1,
      });
      await v16.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;
      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 19);

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = tables.map((row) => row['name']).toSet();
      expect(names, containsAll(<String>['notes', 'routes', 'route_stops']));

      final noteColumns = await db.rawQuery('PRAGMA table_info(notes)');
      expect(
        noteColumns.map((row) => row['name']),
        containsAll(<String>[
          'id',
          'world_id',
          'folder_id',
          'title',
          'body',
          'tags',
          'favorite',
          'created_at',
          'updated_at',
        ]),
      );
      final routeColumns = await db.rawQuery('PRAGMA table_info(routes)');
      expect(
        routeColumns.map((row) => row['name']),
        containsAll(<String>[
          'id',
          'world_id',
          'name',
          'created_at',
          'updated_at',
        ]),
      );
      final stopColumns = await db.rawQuery('PRAGMA table_info(route_stops)');
      expect(
        stopColumns.map((row) => row['name']),
        containsAll(<String>[
          'id',
          'route_id',
          'position',
          'target_type',
          'target_id',
          'label',
          'created_at',
          'updated_at',
        ]),
      );
      final foreignKeys = await db.rawQuery(
        'PRAGMA foreign_key_list(route_stops)',
      );
      expect(foreignKeys, hasLength(1));
      expect(foreignKeys.single['table'], 'routes');
      expect(foreignKeys.single['from'], 'route_id');
      expect(foreignKeys.single['on_delete'], 'CASCADE');

      final scene = (await DatabaseHelper.instance.getSceneById(4))!;
      expect(scene.name, 'Sala preservada');
      expect(await DatabaseHelper.instance.getAllNotes(), isEmpty);
      expect(await DatabaseHelper.instance.getAllRoutes(), isEmpty);
    },
  );
}
