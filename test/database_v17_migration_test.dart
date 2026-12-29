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
    'migra v17 para v18 adicionando ajuste de imagem sem perder peças e blocos',
    () async {
      final dir = await Directory.systemTemp.createTemp('ske_v17_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'ske_v17.db');
      final v17 = await openDatabase(
        path,
        version: 17,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE scene_parts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              scene_id INTEGER NOT NULL,
              part_type TEXT NOT NULL,
              image_path TEXT,
              target_scene_id INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE structure_blocks (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              structure_id INTEGER NOT NULL,
              shape TEXT NOT NULL DEFAULT 'box',
              image_path TEXT
            )
          ''');
        },
      );
      await v17.insert('scene_parts', {
        'scene_id': 7,
        'part_type': 'piece_wall_front',
        'image_path': '/tmp/face.png',
      });
      await v17.insert('structure_blocks', {
        'structure_id': 3,
        'shape': 'plane',
        'image_path': '/tmp/forma.png',
      });
      await v17.close();

      await DatabaseHelper.instance.initDb(databasePath: path);
      final db = await DatabaseHelper.instance.database;
      final version = await db.rawQuery('PRAGMA user_version');
      expect(version.first.values.first, 18);

      const adjustColumns = <String>[
        'offset_x',
        'offset_y',
        'scale',
        'rotation_deg',
        'fit_mode',
      ];
      for (final table in const ['scene_parts', 'structure_blocks']) {
        final columns = await db.rawQuery('PRAGMA table_info($table)');
        expect(
          columns.map((row) => row['name']),
          containsAll(adjustColumns),
          reason: table,
        );
      }

      final part = (await db.query('scene_parts')).single;
      expect(part['image_path'], '/tmp/face.png');
      expect(part['offset_x'], 0.0);
      expect(part['offset_y'], 0.0);
      expect(part['scale'], 1.0);
      expect(part['rotation_deg'], 0.0);
      expect(part['fit_mode'], 'cover');

      final block = (await db.query('structure_blocks')).single;
      expect(block['image_path'], '/tmp/forma.png');
      expect(block['offset_x'], 0.0);
      expect(block['offset_y'], 0.0);
      expect(block['scale'], 1.0);
      expect(block['rotation_deg'], 0.0);
      expect(block['fit_mode'], 'cover');
    },
  );
}
