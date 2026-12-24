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
    'migra v7 para v8 preservando hotspots e on_ground por floor_y',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v7_');
      final path = p.join(dir.path, 'ske_v7.db');

      final v7 = await openDatabase(
        path,
        version: 7,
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
            height REAL,
            vp_mode INTEGER DEFAULT 0,
            vp1_x REAL,
            vp1_y REAL,
            vp2_x REAL,
            vp2_y REAL,
            vp3_x REAL,
            vp3_y REAL,
            horizon_y REAL,
            floor_y REAL
          )
        ''');
          await db.execute('''
          CREATE TABLE hotspots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            scene_id INTEGER NOT NULL,
            x_coord REAL NOT NULL,
            y_coord REAL NOT NULL,
            type TEXT NOT NULL,
            label TEXT NOT NULL,
            targetSceneId INTEGER,
            customIconPath TEXT,
            scale REAL DEFAULT 1.0,
            rotation REAL DEFAULT 0.0,
            zIndex INTEGER DEFAULT 0,
            FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE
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
            z_order INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE
          )
        ''');
        },
      );
      await v7.insert('scenes', {
        'id': 7,
        'name': 'Cena com chão',
        'image_path': 'assets/salar.jpg',
        'created_at': DateTime.now().toIso8601String(),
        'type': 'image',
        'floor_y': 0.5,
      });
      await v7.insert('scenes', {
        'id': 8,
        'name': 'Cena sem chão',
        'image_path': 'assets/salar.jpg',
        'created_at': DateTime.now().toIso8601String(),
        'type': 'image',
        'floor_y': null,
      });
      await v7.insert('hotspots', {
        'id': 1,
        'scene_id': 7,
        'x_coord': 0.2,
        'y_coord': 0.9,
        'type': 'memory',
        'label': 'Pousado',
        'scale': 1.0,
        'rotation': 0.0,
        'zIndex': 0,
      });
      await v7.insert('hotspots', {
        'id': 2,
        'scene_id': 8,
        'x_coord': 0.8,
        'y_coord': 0.2,
        'type': 'memory',
        'label': 'Flutuando',
        'scale': 1.0,
        'rotation': 0.0,
        'zIndex': 0,
      });
      await v7.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;

      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 15);

      final columns = await db.rawQuery('PRAGMA table_info(hotspots)');
      final names = columns.map((row) => row['name']).toSet();
      expect(names, contains('on_ground'));

      final comChao = await DatabaseHelper.instance.getSceneById(7);
      expect(comChao?.name, 'Cena com chão');
      expect(comChao?.floorY, closeTo(0.5, 1e-9));

      final pousado = (await DatabaseHelper.instance.getHotspotsForScene(7))
          .single;
      expect(pousado.label, 'Pousado');
      expect(pousado.onGround, isTrue);

      final flutuando = (await DatabaseHelper.instance.getHotspotsForScene(8))
          .single;
      expect(flutuando.label, 'Flutuando');
      expect(flutuando.onGround, isFalse);
    },
  );
}
