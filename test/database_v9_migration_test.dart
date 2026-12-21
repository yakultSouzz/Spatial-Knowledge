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

  test('migra v9 para v11 criando estruturas sem perder cenas', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v9_');
    final path = p.join(dir.path, 'ske_v9.db');

    final v9 = await openDatabase(
      path,
      version: 9,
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
    await v9.insert('scenes', {
      'id': 9,
      'name': 'Cena preservada',
      'image_path': 'assets/salar.jpg',
      'created_at': DateTime.now().toIso8601String(),
    });
    await v9.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 13);

    final structures = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name IN ('structures', 'structure_blocks')",
    );
    expect(
      structures.map((row) => row['name']),
      containsAll(<String>['structures', 'structure_blocks']),
    );

    final scene = await db.query('scenes', where: 'id = ?', whereArgs: [9]);
    expect(scene.single['name'], 'Cena preservada');
  });
}
