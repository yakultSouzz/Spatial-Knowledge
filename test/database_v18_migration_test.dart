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
    'migra v18 para v19 criando custom_prefabs sem perder dados',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v18_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'ske_v18.db');
      final v18 = await openDatabase(
        path,
        version: 18,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE scenes (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              image_path TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
        },
      );
      await v18.insert('scenes', {
        'id': 4,
        'name': 'Cena preservada',
        'image_path': 'assets/salar.jpg',
        'created_at': DateTime.utc(2026).toIso8601String(),
      });
      await v18.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;
      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 19);

      final columns = await db.rawQuery('PRAGMA table_info(custom_prefabs)');
      expect(
        columns.map((row) => row['name']),
        containsAll(<String>[
          'id',
          'name',
          'category',
          'blocks_json',
          'created_at',
          'updated_at',
        ]),
      );
      final scene = await db.query('scenes', where: 'id = ?', whereArgs: [4]);
      expect(scene.single['name'], 'Cena preservada');
    },
  );
}
