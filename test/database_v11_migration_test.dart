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
    'migra v11 para v12 preservando cenas e criando tabelas novas',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v11_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'ske_v11.db');
      final now = DateTime.utc(2026).toIso8601String();
      final v11 = await openDatabase(
        path,
        version: 11,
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
        },
      );
      await v11.insert('scenes', {
        'id': 5,
        'name': 'Sala antiga',
        'image_path': '',
        'created_at': now,
        'type': 'environment',
        'width': 4,
        'depth': 5,
        'height': 3,
      });
      await v11.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;
      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 16);
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name IN ('cutouts', 'room_objects')",
      );
      expect(
        tables.map((row) => row['name']),
        containsAll(<String>['cutouts', 'room_objects']),
      );
      final saved = await DatabaseHelper.instance.getSceneById(5);
      expect(saved?.name, 'Sala antiga');
    },
  );
}
