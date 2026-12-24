import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _database;

  Future<void> initDb({String? databasePath}) async {
    _database ??= await _openDatabase(databasePath);
  }

  Future<Database> get database async {
    await initDb();
    return _database!;
  }

  Future<Database> _openDatabase(String? databasePath) async {
    if (databasePath != null) {
      return openDatabase(
        databasePath,
        version: 15,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    if (Platform.isAndroid) {
      final databasesPath = await getDatabasesPath();
      return openDatabase(
        p.join(databasesPath, 'ske.db'),
        version: 15,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    return openDatabase(
      p.join(Directory.current.path, 'ske.db'),
      version: 15,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE hotspots ADD COLUMN targetSceneId INTEGER');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE scenes ADD COLUMN is360 INTEGER DEFAULT 0');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE hotspots ADD COLUMN customIconPath TEXT');
    }
    if (oldVersion < 5) {
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN scale REAL DEFAULT 1.0',
      );
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN rotation REAL DEFAULT 0.0',
      );
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN zIndex INTEGER DEFAULT 0',
      );
    }
    if (oldVersion < 6) {
      await db.execute(
        "ALTER TABLE scenes ADD COLUMN type TEXT DEFAULT 'image'",
      );
      await db.execute('ALTER TABLE scenes ADD COLUMN width REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN depth REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN height REAL');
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
          FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE,
          FOREIGN KEY (memory_id) REFERENCES memories(id) ON DELETE SET NULL
        )
      ''');
    }
    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE scenes ADD COLUMN vp_mode INTEGER DEFAULT 0',
      );
      await db.execute('ALTER TABLE scenes ADD COLUMN vp1_x REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN vp1_y REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN vp2_x REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN vp2_y REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN vp3_x REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN vp3_y REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN horizon_y REAL');
      await db.execute('ALTER TABLE scenes ADD COLUMN floor_y REAL');
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN on_ground INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'UPDATE hotspots SET on_ground = 1 '
        'WHERE scene_id IN (SELECT id FROM scenes WHERE floor_y IS NOT NULL)',
      );
    }
    if (oldVersion < 9) {
      await db.execute(
        'ALTER TABLE scene_parts ADD COLUMN target_scene_id INTEGER',
      );
    }
    if (oldVersion < 10) {
      await _createStructureTables(db);
    }
    if (oldVersion < 11) {
      final columns = await db.rawQuery('PRAGMA table_info(structure_blocks)');
      final names = columns.map((row) => row['name']).toSet();
      if (!names.contains('image_path')) {
        await db.execute(
          'ALTER TABLE structure_blocks ADD COLUMN image_path TEXT',
        );
      }
      if (!names.contains('color')) {
        await db.execute(
          'ALTER TABLE structure_blocks ADD COLUMN color INTEGER',
        );
      }
    }
    if (oldVersion < 12) {
      await _createCutoutTables(db);
    }
    if (oldVersion < 13) {
      final columns = await db.rawQuery('PRAGMA table_info(room_objects)');
      final names = columns.map((row) => row['name']).toSet();
      if (!names.contains('billboard')) {
        await db.execute(
          'ALTER TABLE room_objects ADD COLUMN billboard INTEGER NOT NULL DEFAULT 0',
        );
      }
      await _createObjectMemoryTable(db);
    }
    if (oldVersion < 14) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name = 'structure_blocks'",
      );
      if (tables.isNotEmpty) {
        final columns = await db.rawQuery('PRAGMA table_info(structure_blocks)');
        final names = columns.map((row) => row['name']).toSet();
        if (!names.contains('door_face')) {
          await db.execute(
            'ALTER TABLE structure_blocks ADD COLUMN door_face TEXT',
          );
        }
      }
    }
    if (oldVersion < 15) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name = 'structure_blocks'",
      );
      if (tables.isNotEmpty) {
        final columns = await db.rawQuery('PRAGMA table_info(structure_blocks)');
        final names = columns.map((row) => row['name']).toSet();
        if (!names.contains('link_kind')) {
          await db.execute(
            'ALTER TABLE structure_blocks ADD COLUMN link_kind TEXT',
          );
        }
        if (!names.contains('linked_structure_id')) {
          await db.execute(
            'ALTER TABLE structure_blocks '
            'ADD COLUMN linked_structure_id INTEGER',
          );
        }
      }
    }
  }

  Future<void> _createStructureTables(Database db) async {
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
        door_face TEXT,
        link_kind TEXT,
        linked_structure_id INTEGER
      )
    ''');
  }

  Future<void> _createCutoutTables(Database db) async {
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
        billboard INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createObjectMemoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE object_memories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_object_id INTEGER NOT NULL UNIQUE,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        image_path TEXT,
        locus_number INTEGER NOT NULL,
        recall_ok INTEGER NOT NULL DEFAULT 0,
        recall_miss INTEGER NOT NULL DEFAULT 0,
        last_reviewed_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onCreate(Database db, int version) async {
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
        on_ground INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE memories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        content_markdown TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE associations (
        hotspot_id INTEGER NOT NULL,
        memory_id INTEGER NOT NULL,
        relation_type TEXT NOT NULL,
        PRIMARY KEY (hotspot_id, memory_id),
        FOREIGN KEY (hotspot_id) REFERENCES hotspots(id) ON DELETE CASCADE,
        FOREIGN KEY (memory_id) REFERENCES memories(id) ON DELETE CASCADE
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
        target_scene_id INTEGER,
        z_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE,
        FOREIGN KEY (memory_id) REFERENCES memories(id) ON DELETE SET NULL
      )
    ''');
    await _createStructureTables(db);
    await _createCutoutTables(db);
    await _createObjectMemoryTable(db);
  }

  Future<int> insertScene(Scene scene) async {
    final db = await database;
    return db.insert('scenes', scene.toMap());
  }

  Future<int> updateScene(Scene scene) async {
    final id = scene.id;
    if (id == null) {
      return 0;
    }
    final db = await database;
    return db.update(
      'scenes',
      {'name': scene.name, 'image_path': scene.imagePath},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> insertHotspot(Hotspot hotspot) async {
    return _database!.insert('hotspots', hotspot.toMap());
  }

  Future<int> updateHotspot(Hotspot hotspot) async {
    final id = hotspot.id;
    if (id == null) {
      return 0;
    }
    final db = await database;
    return db.update(
      'hotspots',
      {
        'x_coord': hotspot.xCoord,
        'y_coord': hotspot.yCoord,
        'scale': hotspot.scale,
        'rotation': hotspot.rotation,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateHotspotOnGround(int hotspotId, bool onGround) async {
    final db = await database;
    return db.update(
      'hotspots',
      {'on_ground': onGround ? 1 : 0},
      where: 'id = ?',
      whereArgs: [hotspotId],
    );
  }

  Future<Scene?> getFirstScene() async {
    final rows = await _database!.query('scenes', limit: 1);
    if (rows.isEmpty) {
      return null;
    }
    return Scene.fromMap(rows.first);
  }

  Future<List<Scene>> getAllScenes() async {
    final rows = await _database!.query('scenes', orderBy: 'id ASC');
    return rows.map((row) => Scene.fromMap(row)).toList();
  }

  Future<Scene?> getSceneById(int sceneId) async {
    final rows = await _database!.query(
      'scenes',
      where: 'id = ?',
      whereArgs: [sceneId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Scene.fromMap(rows.first);
  }

  Future<List<Hotspot>> getHotspotsForScene(int sceneId) async {
    final rows = await _database!.query('hotspots', orderBy: 'id ASC');
    return rows
        .where((row) => row['scene_id'] == sceneId)
        .map((row) => Hotspot.fromMap(row))
        .toList();
  }

  Future<void> seedDatabase() async {
    final rows = await _database!.query('scenes', limit: 1);
    final now = DateTime.now();

    if (rows.isEmpty) {
      await insertScene(
        Scene(
          id: 1,
          name: 'Salar de Uyuni',
          imagePath: 'assets/salar.jpg',
          createdAt: now,
        ),
      );
      await insertHotspot(
        Hotspot(
          id: 1,
          sceneId: 1,
          xCoord: 0.30,
          yCoord: 0.40,
          type: 'orientation',
          label: 'Marco de Orientação',
        ),
      );
      await insertHotspot(
        Hotspot(
          id: 2,
          sceneId: 1,
          xCoord: 0.70,
          yCoord: 0.60,
          type: 'formation',
          label: 'Formação de Sal',
        ),
      );
      await insertHotspot(
        Hotspot(
          id: 3,
          sceneId: 1,
          xCoord: 0.50,
          yCoord: 0.80,
          type: 'island',
          label: 'Ilha Distante',
        ),
      );

      await insertMemory(
        Memory(
          id: 1,
          title: 'O EIXO (Propósito)',
          contentMarkdown: 'Tornar-se um polímata. O maior inventor do século 21. Usar o Universo Mental para superar a autossabotagem e alinhar a vontade com o infinito.',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await insertMemory(
        Memory(
          id: 2,
          title: 'Raziel (Alter Ego)',
          contentMarkdown: 'O \'Batman Effect\'. A pupila roxo-prata. A versão sem desvantagens. O mistério de Deus.',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await insertMemory(
        Memory(
          id: 3,
          title: 'Método de Loci',
          contentMarkdown: 'O Salar de Uyuni como espelho. A navegação por portas sensoriais. O hiperfoco como ferramenta.',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await insertAssociation(
        Association(hotspotId: 1, memoryId: 1, relationType: 'reference'),
      );
      await insertAssociation(
        Association(hotspotId: 2, memoryId: 2, relationType: 'reference'),
      );
      await insertAssociation(
        Association(hotspotId: 3, memoryId: 3, relationType: 'reference'),
      );
    } else {
      await _database!.update('scenes', {
        'image_path': 'assets/salar.jpg',
      }, where: "id = 1 AND image_path LIKE 'http%'");
    }

    final citySceneId = await _ensureCityScene(now);
    await _ensurePortalHotspot(citySceneId);
  }

  Future<int> _ensureCityScene(DateTime now) async {
    final rows = await _database!.query(
      'scenes',
      where: 'name = ?',
      whereArgs: ['Cidade Flutuante'],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return rows.first['id'] as int;
    }
    return insertScene(
      Scene(
        name: 'Cidade Flutuante',
        imagePath: 'assets/cidade.jpg',
        createdAt: now,
      ),
    );
  }

  Future<void> _ensurePortalHotspot(int targetSceneId) async {
    final rows = await _database!.query(
      'hotspots',
      where: "scene_id = ? AND type = 'portal'",
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return;
    }
    await insertHotspot(
      Hotspot(
        sceneId: 1,
        xCoord: 0.8,
        yCoord: 0.2,
        type: 'portal',
        label: 'Portal para Cidade',
        targetSceneId: targetSceneId,
      ),
    );
  }

  Future<int> insertMemory(Memory memory) async {
    final db = await database;
    return db.insert('memories', memory.toMap());
  }

  Future<void> insertAssociation(Association association) async {
    await _database!.insert('associations', association.toMap());
  }

  Future<int> deleteScene(int sceneId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.delete(
        'associations',
        where: 'hotspot_id IN (SELECT id FROM hotspots WHERE scene_id = ?)',
        whereArgs: [sceneId],
      );
      await txn.delete(
        'memories',
        where:
            'id IN (SELECT memory_id FROM scene_parts '
            'WHERE scene_id = ? AND memory_id IS NOT NULL)',
        whereArgs: [sceneId],
      );
      await txn.delete(
        'scene_parts',
        where: 'scene_id = ?',
        whereArgs: [sceneId],
      );
      await txn.delete(
        'object_memories',
        where:
            'room_object_id IN (SELECT id FROM room_objects '
            'WHERE environment_id = ?)',
        whereArgs: [sceneId],
      );
      await txn.delete(
        'room_objects',
        where: 'environment_id = ?',
        whereArgs: [sceneId],
      );
      await txn.delete('hotspots', where: 'scene_id = ?', whereArgs: [sceneId]);
      return txn.delete('scenes', where: 'id = ?', whereArgs: [sceneId]);
    });
  }

  Future<int> deleteHotspot(int hotspotId) async {
    return _database!.delete(
      'hotspots',
      where: 'id = ?',
      whereArgs: [hotspotId],
    );
  }

  Future<int> insertScenePart(ScenePart part) async {
    final db = await database;
    return db.insert('scene_parts', part.toMap());
  }

  Future<int> updateScenePart(ScenePart part) async {
    final id = part.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'scene_parts',
      part.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteScenePart(int partId) async {
    final db = await database;
    return db.delete('scene_parts', where: 'id = ?', whereArgs: [partId]);
  }

  Future<void> setPiecePortalTarget(
    int sceneId,
    String partType,
    int targetSceneId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'scene_parts',
      columns: ['id'],
      where: 'scene_id = ? AND part_type = ?',
      whereArgs: [sceneId, partType],
      limit: 1,
    );
    if (rows.isEmpty) {
      await db.insert(
        'scene_parts',
        ScenePart(
          sceneId: sceneId,
          partType: partType,
          width: 0,
          height: 0,
          depth: 0,
          targetSceneId: targetSceneId,
        ).toMap(),
      );
      return;
    }
    await db.update(
      'scene_parts',
      {'target_scene_id': targetSceneId},
      where: 'id = ?',
      whereArgs: [rows.first['id']],
    );
  }

  Future<void> clearPiecePortalTarget(int sceneId, String partType) async {
    final db = await database;
    final rows = await db.query(
      'scene_parts',
      where: 'scene_id = ? AND part_type = ?',
      whereArgs: [sceneId, partType],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final part = ScenePart.fromMap(rows.first);
    if (part.targetSceneId == null || part.id == null) return;
    final hasImage = (part.imagePath ?? '').trim().isNotEmpty;
    if (!hasImage && part.memoryId == null) {
      await db.delete('scene_parts', where: 'id = ?', whereArgs: [part.id]);
      return;
    }
    await db.update(
      'scene_parts',
      {'target_scene_id': null},
      where: 'id = ?',
      whereArgs: [part.id],
    );
  }

  Future<List<ScenePart>> getScenePartsForScene(int sceneId) async {
    final db = await database;
    final rows = await db.query(
      'scene_parts',
      where: 'scene_id = ?',
      whereArgs: [sceneId],
      orderBy: 'z_order ASC, id ASC',
    );
    return rows.map((r) => ScenePart.fromMap(r)).toList();
  }

  Future<List<ScenePart>> getAllSceneParts() async {
    final db = await database;
    final rows = await db.query('scene_parts', orderBy: 'scene_id ASC, id ASC');
    return rows.map((row) => ScenePart.fromMap(row)).toList();
  }

  Future<int> insertCutout(Cutout cutout) async {
    final db = await database;
    return db.insert('cutouts', cutout.toMap());
  }

  Future<int> updateCutout(Cutout cutout) async {
    final id = cutout.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'cutouts',
      cutout.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteCutout(int cutoutId) async {
    final db = await database;
    return db.delete('cutouts', where: 'id = ?', whereArgs: [cutoutId]);
  }

  Future<Cutout?> getCutoutById(int cutoutId) async {
    final db = await database;
    final rows = await db.query(
      'cutouts',
      where: 'id = ?',
      whereArgs: [cutoutId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Cutout.fromMap(rows.first);
  }

  Future<List<Cutout>> getAllCutouts() async {
    final db = await database;
    final rows = await db.query('cutouts', orderBy: 'id ASC');
    return rows.map((row) => Cutout.fromMap(row)).toList();
  }

  Future<int> insertRoomObject(RoomObject object) async {
    final db = await database;
    return db.insert('room_objects', object.toMap());
  }

  Future<int> updateRoomObject(RoomObject object) async {
    final id = object.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'room_objects',
      object.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteRoomObject(int objectId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.delete(
        'object_memories',
        where: 'room_object_id = ?',
        whereArgs: [objectId],
      );
      return txn.delete('room_objects', where: 'id = ?', whereArgs: [objectId]);
    });
  }

  Future<List<RoomObject>> getRoomObjectsForEnvironment(
    int environmentId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'room_objects',
      where: 'environment_id = ?',
      whereArgs: [environmentId],
      orderBy: 'id ASC',
    );
    return rows.map((row) => RoomObject.fromMap(row)).toList();
  }

  Future<({List<RoomObject> objects, List<ObjectMemory> memories})>
  getRoomObjectsWithMemoriesForEnvironment(int environmentId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT o.*, '
      'm.id AS m_id, m.room_object_id AS m_room_object_id, '
      'm.title AS m_title, m.body AS m_body, m.tags AS m_tags, '
      'm.image_path AS m_image_path, m.locus_number AS m_locus_number, '
      'm.recall_ok AS m_recall_ok, m.recall_miss AS m_recall_miss, '
      'm.last_reviewed_at AS m_last_reviewed_at, '
      'm.created_at AS m_created_at, m.updated_at AS m_updated_at '
      'FROM room_objects AS o '
      'LEFT JOIN object_memories AS m ON m.room_object_id = o.id '
      'WHERE o.environment_id = ? ORDER BY o.id ASC',
      [environmentId],
    );
    final objects = <RoomObject>[];
    final memories = <ObjectMemory>[];
    for (final row in rows) {
      objects.add(RoomObject.fromMap(row));
      if (row['m_id'] == null) continue;
      memories.add(
        ObjectMemory.fromMap({
          'id': row['m_id'],
          'room_object_id': row['m_room_object_id'],
          'title': row['m_title'],
          'body': row['m_body'],
          'tags': row['m_tags'],
          'image_path': row['m_image_path'],
          'locus_number': row['m_locus_number'],
          'recall_ok': row['m_recall_ok'],
          'recall_miss': row['m_recall_miss'],
          'last_reviewed_at': row['m_last_reviewed_at'],
          'created_at': row['m_created_at'],
          'updated_at': row['m_updated_at'],
        }),
      );
    }
    return (objects: objects, memories: memories);
  }

  Future<List<RoomObject>> getAllRoomObjects() async {
    final db = await database;
    final rows = await db.query('room_objects', orderBy: 'id ASC');
    return rows.map((row) => RoomObject.fromMap(row)).toList();
  }

  Future<int> insertObjectMemory(ObjectMemory memory) async {
    final db = await database;
    return db.insert('object_memories', memory.toMap());
  }

  Future<int> updateObjectMemory(ObjectMemory memory) async {
    final id = memory.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'object_memories',
      memory.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteObjectMemory(int memoryId) async {
    final db = await database;
    return db.delete(
      'object_memories',
      where: 'id = ?',
      whereArgs: [memoryId],
    );
  }

  Future<ObjectMemory?> getObjectMemoryForRoomObject(int objectId) async {
    final db = await database;
    final rows = await db.query(
      'object_memories',
      where: 'room_object_id = ?',
      whereArgs: [objectId],
      limit: 1,
    );
    return rows.isEmpty ? null : ObjectMemory.fromMap(rows.first);
  }

  Future<List<ObjectMemory>> getObjectMemoriesForEnvironment(
    int environmentId,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT m.* FROM object_memories AS m '
      'INNER JOIN room_objects AS o ON o.id = m.room_object_id '
      'WHERE o.environment_id = ? ORDER BY m.locus_number ASC, m.id ASC',
      [environmentId],
    );
    return rows.map((row) => ObjectMemory.fromMap(row)).toList();
  }

  Future<List<ObjectMemory>> getAllObjectMemories() async {
    final db = await database;
    final rows = await db.query('object_memories', orderBy: 'id ASC');
    return rows.map((row) => ObjectMemory.fromMap(row)).toList();
  }

  Future<int> nextLocusNumber(int environmentId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT MAX(m.locus_number) AS max_locus FROM object_memories AS m '
      'INNER JOIN room_objects AS o ON o.id = m.room_object_id '
      'WHERE o.environment_id = ?',
      [environmentId],
    );
    final value = rows.first['max_locus'] as int?;
    return (value ?? 0) + 1;
  }

  Future<List<Structure>> getAllStructures() async {
    final db = await database;
    final rows = await db.query('structures', orderBy: 'id ASC');
    return rows.map((row) => Structure.fromMap(row)).toList();
  }

  Future<Structure?> getStructureById(int id) async {
    final db = await database;
    final rows = await db.query(
      'structures',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Structure.fromMap(rows.first);
  }

  Future<int> insertStructure(Structure structure) async {
    final db = await database;
    return db.insert('structures', structure.toMap());
  }

  Future<int> updateStructure(Structure structure) async {
    final id = structure.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'structures',
      {
        'name': structure.name,
        'kind': structure.kind,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> renameStructure(int structureId, String name) async {
    final db = await database;
    return db.update(
      'structures',
      {'name': name, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [structureId],
    );
  }

  Future<int> deleteStructure(int structureId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.update(
        'structure_blocks',
        {'link_kind': null, 'linked_structure_id': null},
        where: 'linked_structure_id = ?',
        whereArgs: [structureId],
      );
      await txn.delete(
        'structure_blocks',
        where: 'structure_id = ?',
        whereArgs: [structureId],
      );
      return txn.delete(
        'structures',
        where: 'id = ?',
        whereArgs: [structureId],
      );
    });
  }

  Future<List<Structure>> getStructuresUsingScene(int sceneId) async {
    final db = await database;
    final rows = await db.query(
      'structures',
      where:
          'id IN (SELECT structure_id FROM structure_blocks '
          'WHERE scene_id = ?)',
      whereArgs: [sceneId],
      orderBy: 'id ASC',
    );
    return rows.map((row) => Structure.fromMap(row)).toList();
  }

  Future<List<StructureBlock>> getBlocksForStructure(int structureId) async {
    final db = await database;
    final rows = await db.query(
      'structure_blocks',
      where: 'structure_id = ?',
      whereArgs: [structureId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map((row) => StructureBlock.fromMap(row)).toList();
  }

  Future<List<StructureBlock>> getAllStructureBlocks() async {
    final db = await database;
    final rows = await db.query(
      'structure_blocks',
      orderBy: 'structure_id ASC, sort_order ASC, id ASC',
    );
    return rows.map((row) => StructureBlock.fromMap(row)).toList();
  }

  Future<int> insertStructureBlock(StructureBlock block) async {
    final db = await database;
    return db.insert('structure_blocks', block.toMap());
  }

  Future<List<int>> insertStructureBlocks(List<StructureBlock> blocks) async {
    if (blocks.isEmpty) return const <int>[];
    final db = await database;
    return db.transaction((txn) async {
      final ids = <int>[];
      for (final block in blocks) {
        ids.add(await txn.insert('structure_blocks', block.toMap()));
      }
      return ids;
    });
  }

  Future<int> updateStructureBlock(StructureBlock block) async {
    final id = block.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'structure_blocks',
      block.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteStructureBlock(int blockId) async {
    final db = await database;
    return db.delete('structure_blocks', where: 'id = ?', whereArgs: [blockId]);
  }

  Future<int> addFloorBlock(int structureId, int sceneId) async {
    final db = await database;
    return db.transaction((txn) async {
      final sceneRows = await txn.query(
        'scenes',
        where: 'id = ?',
        whereArgs: [sceneId],
        limit: 1,
      );
      if (sceneRows.isEmpty) {
        throw StateError('Ambiente não encontrado');
      }
      final scene = Scene.fromMap(sceneRows.first);
      final blocks = await txn.query(
        'structure_blocks',
        where: 'structure_id = ?',
        whereArgs: [structureId],
        orderBy: 'sort_order ASC, id ASC',
      );
      var posY = 0.0;
      var nextOrder = 0;
      for (final row in blocks) {
        final block = StructureBlock.fromMap(row);
        posY += block.sizeH;
        if (block.sortOrder + 1 > nextOrder) {
          nextOrder = block.sortOrder + 1;
        }
      }
      final block = StructureBlock(
        structureId: structureId,
        sceneId: sceneId,
        posY: posY,
        sizeW: scene.width ?? 4.0,
        sizeD: scene.depth ?? 4.0,
        sizeH: scene.height ?? 3.0,
        sortOrder: nextOrder,
      );
      return txn.insert('structure_blocks', block.toMap());
    });
  }

  Future<int> addShapeBlock(
    int structureId,
    String shape, {
    String? imagePath,
    int? color,
    String? label,
    double sizeW = 3,
    double sizeD = 3,
    double sizeH = 3,
    double rotY = 0,
  }) async {
    if (!structureBlockShapes.contains(shape)) {
      throw ArgumentError('Forma inválida: $shape');
    }
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'structure_blocks',
        where: 'structure_id = ?',
        whereArgs: [structureId],
        orderBy: 'sort_order ASC, id ASC',
      );
      var top = 0.0;
      var nextOrder = 0;
      for (final row in rows) {
        final block = StructureBlock.fromMap(row);
        top = math.max(top, block.posY + block.sizeH);
        if (block.sortOrder + 1 > nextOrder) {
          nextOrder = block.sortOrder + 1;
        }
      }
      final block = StructureBlock(
        structureId: structureId,
        shape: shape,
        label: label,
        imagePath: imagePath,
        color: color,
        posY: shape == 'plane' ? 0 : top,
        rotY: rotY,
        sizeW: sizeW,
        sizeD: sizeD,
        sizeH: sizeH,
        sortOrder: nextOrder,
      );
      return txn.insert('structure_blocks', block.toMap());
    });
  }

  Future<void> reorderStructureBlocks(
    int structureId,
    List<int> orderedBlockIds,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'structure_blocks',
        where: 'structure_id = ?',
        whereArgs: [structureId],
        orderBy: 'sort_order ASC, id ASC',
      );
      final currentIds = rows.map((row) => row['id'] as int).toList();
      final orderedSet = orderedBlockIds.toSet();
      if (orderedBlockIds.length != currentIds.length ||
          orderedSet.length != currentIds.length ||
          !currentIds.every(orderedSet.contains)) {
        throw ArgumentError('Lista de blocos inválida');
      }

      var posY = 0.0;
      for (var index = 0; index < orderedBlockIds.length; index++) {
        final rowsForBlock = await txn.query(
          'structure_blocks',
          columns: ['size_h'],
          where: 'id = ?',
          whereArgs: [orderedBlockIds[index]],
          limit: 1,
        );
        final height = (rowsForBlock.first['size_h'] as num).toDouble();
        await txn.update(
          'structure_blocks',
          {'sort_order': index, 'pos_y': posY},
          where: 'id = ?',
          whereArgs: [orderedBlockIds[index]],
        );
        posY += height;
      }
    });
  }

  Future<int> getOrCreateSingletonEnvironment() async {
    final db = await database;
    final rows = await db.query(
      'scenes',
      where: "type = 'environment'",
      orderBy: 'id ASC',
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return rows.first['id'] as int;
    }
    return db.insert('scenes', {
      'name': 'Meu Ambiente',
      'image_path': 'assets/salar.jpg',
      'created_at': DateTime.now().toIso8601String(),
      'is360': 0,
      'type': 'environment',
      'width': 3.0,
      'depth': 3.0,
      'height': 2.7,
    });
  }

  Future<Memory?> getMemoryById(int id) async {
    final db = await database;
    final rows = await db.query(
      'memories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Memory.fromMap(rows.first);
  }

  Future<int> updateSceneDimensions(
    int sceneId, {
    required double width,
    required double depth,
    required double height,
  }) async {
    final db = await database;
    return db.update(
      'scenes',
      {'width': width, 'depth': depth, 'height': height},
      where: 'id = ?',
      whereArgs: [sceneId],
    );
  }

  Future<int> updateSceneGuides(
    int sceneId, {
    required int mode,
    double? vp1X,
    double? vp1Y,
    double? vp2X,
    double? vp2Y,
    double? vp3X,
    double? vp3Y,
    double? horizonY,
    double? floorY,
  }) async {
    final db = await database;
    return db.update(
      'scenes',
      {
        'vp_mode': mode,
        'vp1_x': vp1X,
        'vp1_y': vp1Y,
        'vp2_x': vp2X,
        'vp2_y': vp2Y,
        'vp3_x': vp3X,
        'vp3_y': vp3Y,
        'horizon_y': horizonY,
        'floor_y': floorY,
      },
      where: 'id = ?',
      whereArgs: [sceneId],
    );
  }

  Future<void> replaceAllData({
    required List<Map<String, dynamic>> scenes,
    required List<Map<String, dynamic>> hotspots,
    required List<Map<String, dynamic>> memories,
    required List<Map<String, dynamic>> associations,
    List<Map<String, dynamic>> sceneParts = const [],
    List<Map<String, dynamic>> structures = const [],
    List<Map<String, dynamic>> structureBlocks = const [],
    List<Map<String, dynamic>> cutouts = const [],
    List<Map<String, dynamic>> roomObjects = const [],
    List<Map<String, dynamic>> objectMemories = const [],
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('associations');
      await txn.delete('scene_parts');
      await txn.delete('hotspots');
      await txn.delete('memories');
      await txn.delete('object_memories');
      await txn.delete('room_objects');
      await txn.delete('scenes');
      await txn.delete('cutouts');
      await txn.delete('structure_blocks');
      await txn.delete('structures');
      for (final row in scenes) {
        await txn.insert('scenes', row);
      }
      for (final row in memories) {
        await txn.insert('memories', row);
      }
      for (final row in hotspots) {
        await txn.insert('hotspots', row);
      }
      for (final row in sceneParts) {
        await txn.insert('scene_parts', row);
      }
      for (final row in associations) {
        await txn.insert('associations', row);
      }
      for (final row in structures) {
        await txn.insert('structures', row);
      }
      for (final row in structureBlocks) {
        await txn.insert('structure_blocks', row);
      }
      for (final row in cutouts) {
        await txn.insert('cutouts', row);
      }
      for (final row in roomObjects) {
        await txn.insert('room_objects', row);
      }
      for (final row in objectMemories) {
        await txn.insert('object_memories', row);
      }
    });
  }

  Future<int> deleteMemory(int memoryId) async {
    return _database!.delete(
      'memories',
      where: 'id = ?',
      whereArgs: [memoryId],
    );
  }

  String _escapeSqlLiteral(String value) {
    return value.replaceAll("'", "''");
  }

  Future<int> updateMemory(Memory memory) async {
    final id = memory.id;
    if (id == null) {
      return 0;
    }
    final now = DateTime.now().toIso8601String();
    return _database!.rawUpdate(
      'UPDATE memories SET '
      "title = '${_escapeSqlLiteral(memory.title)}', "
      "content_markdown = '${_escapeSqlLiteral(memory.contentMarkdown)}', "
      "updated_at = '$now' "
      'WHERE id = $id',
    );
  }

  Future<Memory?> getMemoryByHotspotId(int hotspotId) async {
    final rows = await _database!.rawQuery(
      'SELECT m.* FROM associations AS a '
      'INNER JOIN memories AS m ON m.id = a.memory_id '
      'WHERE a.hotspot_id = $hotspotId LIMIT 1',
    );
    if (rows.isEmpty) {
      return null;
    }
    return Memory.fromMap(rows.first);
  }

  Future<List<Memory>> getAllMemories() async {
    final db = await database;
    final rows = await db.query('memories', orderBy: 'id ASC');
    return rows.map((row) => Memory.fromMap(row)).toList();
  }

  Future<List<Hotspot>> getAllPortals() async {
    final db = await database;
    final rows = await db.query(
      'hotspots',
      where: 'targetSceneId IS NOT NULL',
      orderBy: 'id ASC',
    );
    return rows.map((row) => Hotspot.fromMap(row)).toList();
  }

  Future<String> exportDatabaseToJson({Directory? directory}) async {
    final db = await database;
    final scenes = await db.query('scenes', orderBy: 'id ASC');
    final hotspots = await db.query('hotspots', orderBy: 'id ASC');
    final memories = await db.query('memories', orderBy: 'id ASC');
    final associations = await db.query(
      'associations',
      orderBy: 'hotspot_id ASC, memory_id ASC',
    );
    final sceneParts = await db.query('scene_parts', orderBy: 'id ASC');
    final structures = await db.query('structures', orderBy: 'id ASC');
    final structureBlocks = await db.query(
      'structure_blocks',
      orderBy: 'structure_id ASC, sort_order ASC, id ASC',
    );
    final cutouts = await db.query('cutouts', orderBy: 'id ASC');
    final roomObjects = await db.query('room_objects', orderBy: 'id ASC');
    final objectMemories = await db.query('object_memories', orderBy: 'id ASC');

    final backup = <String, dynamic>{
      'version': 11,
      'exportedAt': DateTime.now().toIso8601String(),
      'scenes': scenes,
      'hotspots': hotspots,
      'memories': memories,
      'associations': associations,
      'sceneParts': sceneParts,
      'structures': structures,
      'structureBlocks': structureBlocks,
      'cutouts': cutouts,
      'roomObjects': roomObjects,
      'objectMemories': objectMemories,
    };

    final dir = directory ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'ske_backup.json'));
    await file.writeAsString(jsonEncode(backup));
    return file.path;
  }
}
