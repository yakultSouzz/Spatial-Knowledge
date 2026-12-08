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

  test('migra v6 para v7 preservando cenas e criando guias nulas', () async {
    final dir = await Directory.systemTemp.createTemp('ske_v6_');
    final path = p.join(dir.path, 'ske_v6.db');

    final v6 = await openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE scenes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            created_at TEXT NOT NULL,
            is360 INTEGER DEFAULT 0,
            type TEXT DEFAULT 'image',
            width REAL,
            depth REAL,
            height REAL
          )
        ''');
      },
    );
    await v6.insert('scenes', {
      'id': 7,
      'name': 'Cena antiga',
      'image_path': 'assets/salar.jpg',
      'created_at': DateTime.now().toIso8601String(),
      'type': 'image',
      'width': null,
      'depth': null,
      'height': null,
    });
    await v6.close();

    await DatabaseHelper.instance.initDb(databasePath: path);
    final db = await DatabaseHelper.instance.database;

    final version = await db.rawQuery('PRAGMA user_version');
    expect(version.first.values.first, 7);

    final columns = await db.rawQuery('PRAGMA table_info(scenes)');
    final names = columns.map((row) => row['name']).toSet();
    expect(names, containsAll(<String>['vp_mode', 'vp1_x', 'horizon_y']));

    final antiga = await DatabaseHelper.instance.getSceneById(7);
    expect(antiga?.name, 'Cena antiga');
    expect(antiga?.imagePath, 'assets/salar.jpg');
    expect(antiga?.vpMode, 0);
    expect(antiga?.vp1X, isNull);
    expect(antiga?.horizonY, isNull);

    final updated = await DatabaseHelper.instance.updateSceneGuides(
      7,
      mode: 1,
      vp1X: 0.5,
      vp1Y: 0.5,
      horizonY: 0.5,
    );
    expect(updated, 1);
    final comGuia = await DatabaseHelper.instance.getSceneById(7);
    expect(comGuia?.vpMode, 1);
    expect(comGuia?.vp1X, closeTo(0.5, 1e-9));
  });
}
