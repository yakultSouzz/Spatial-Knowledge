import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/models/folder.dart';
import 'package:ske/models/object_memory.dart';
import 'package:ske/models/room_object.dart';
import 'package:ske/models/custom_prefab.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/note.dart';
import 'package:ske/models/route_plan.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/scene_part.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/models/surface_layer.dart';
import 'package:ske/models/world.dart';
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
        version: 20,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    if (Platform.isAndroid) {
      final databasesPath = await getDatabasesPath();
      return openDatabase(
        p.join(databasesPath, 'ske.db'),
        version: 20,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    return openDatabase(
      p.join(Directory.current.path, 'ske.db'),
      version: 20,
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
        final columns = await db.rawQuery(
          'PRAGMA table_info(structure_blocks)',
        );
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
        final columns = await db.rawQuery(
          'PRAGMA table_info(structure_blocks)',
        );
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
    if (oldVersion < 16) {
      await _createWorldFolderTables(db);
      await _migrateOrganizationColumns(db);
      await _assignDefaultOrganization(db);
    }
    if (oldVersion < 17) {
      await _createNoteRouteTables(db);
    }
    if (oldVersion < 18) {
      await _addImageAdjustmentColumns(db, 'scene_parts');
      await _addImageAdjustmentColumns(db, 'structure_blocks');
    }
    if (oldVersion < 19) {
      await _createCustomPrefabTable(db);
    }
    if (oldVersion < 20) {
      await _createSurfaceLayerTable(db);
    }
  }

  Future<void> _createCustomPrefabTable(Database db) async {
    final exists = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      ['custom_prefabs'],
    );
    if (exists.isNotEmpty) return;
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
  }

  Future<void> _createSurfaceLayerTable(Database db) async {
    final exists = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      ['surface_layers'],
    );
    if (exists.isNotEmpty) return;
    await db.execute('''
      CREATE TABLE surface_layers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        target_type TEXT NOT NULL,
        target_id INTEGER NOT NULL,
        image_path TEXT,
        z_order INTEGER NOT NULL DEFAULT 0,
        offset_x REAL NOT NULL DEFAULT 0.0,
        offset_y REAL NOT NULL DEFAULT 0.0,
        scale REAL NOT NULL DEFAULT 1.0,
        rotation_deg REAL NOT NULL DEFAULT 0.0,
        opacity REAL NOT NULL DEFAULT 1.0,
        visible INTEGER NOT NULL DEFAULT 1,
        crop_rect_json TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _addImageAdjustmentColumns(Database db, String table) async {
    final exists = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      [table],
    );
    if (exists.isEmpty) return;
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final names = columns.map((row) => row['name']).toSet();
    final additions = <String, String>{
      'offset_x': 'REAL NOT NULL DEFAULT 0.0',
      'offset_y': 'REAL NOT NULL DEFAULT 0.0',
      'scale': 'REAL NOT NULL DEFAULT 1.0',
      'rotation_deg': 'REAL NOT NULL DEFAULT 0.0',
      'fit_mode': "TEXT NOT NULL DEFAULT 'cover'",
    };
    for (final entry in additions.entries) {
      if (!names.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE $table ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
  }

  Future<void> _createNoteRouteTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        world_id INTEGER,
        folder_id INTEGER,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        favorite INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_world_folder '
      'ON notes(world_id, folder_id)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS routes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        world_id INTEGER,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_routes_world ON routes(world_id)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS route_stops (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        route_id INTEGER NOT NULL,
        position INTEGER NOT NULL,
        target_type TEXT NOT NULL,
        target_id INTEGER NOT NULL,
        label TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (route_id) REFERENCES routes(id) ON DELETE CASCADE,
        UNIQUE (route_id, position)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_route_stops_route '
      'ON route_stops(route_id, position)',
    );
  }

  Future<void> _createWorldFolderTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS worlds (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS folders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        world_id INTEGER NOT NULL,
        parent_id INTEGER,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (world_id) REFERENCES worlds(id) ON DELETE CASCADE,
        FOREIGN KEY (parent_id) REFERENCES folders(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_folders_world_parent '
      'ON folders(world_id, parent_id)',
    );
  }

  Future<void> _migrateOrganizationColumns(Database db) async {
    for (final table in const ['scenes', 'structures']) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
      );
      if (tables.isEmpty) continue;
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      final names = columns.map((row) => row['name']).toSet();
      if (!names.contains('world_id')) {
        await db.execute('ALTER TABLE $table ADD COLUMN world_id INTEGER');
      }
      if (!names.contains('folder_id')) {
        await db.execute('ALTER TABLE $table ADD COLUMN folder_id INTEGER');
      }
      if (!names.contains('favorite')) {
        await db.execute(
          'ALTER TABLE $table ADD COLUMN favorite INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!names.contains('last_opened_at')) {
        await db.execute('ALTER TABLE $table ADD COLUMN last_opened_at TEXT');
      }
    }
  }

  Future<int> _insertDefaultWorld(Database db) async {
    final now = DateTime.now().toIso8601String();
    return db.insert('worlds', {
      'name': 'Meu mundo',
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> _assignDefaultOrganization(Database db) async {
    final worlds = await db.query('worlds', orderBy: 'id ASC', limit: 1);
    final defaultWorldId = worlds.isEmpty
        ? await _insertDefaultWorld(db)
        : worlds.first['id'] as int;
    for (final table in const ['scenes', 'structures']) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
      );
      if (tables.isEmpty) continue;
      await db.update(table, {
        'world_id': defaultWorldId,
      }, where: 'world_id IS NULL');
    }
  }

  Future<void> _validateNoteOrganization(
    DatabaseExecutor db,
    int worldId,
    int? folderId,
  ) async {
    final worldRows = await db.query(
      'worlds',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [worldId],
      limit: 1,
    );
    if (worldRows.isEmpty) {
      throw ArgumentError('Mundo não encontrado');
    }
    if (folderId == null) return;
    final folderRows = await db.query(
      'folders',
      columns: ['id', 'world_id'],
      where: 'id = ?',
      whereArgs: [folderId],
      limit: 1,
    );
    if (folderRows.isEmpty || folderRows.first['world_id'] != worldId) {
      throw ArgumentError('Pasta inválida para o mundo escolhido');
    }
  }

  Future<int> insertNote(Note note) async {
    final db = await database;
    final worldId = note.worldId ?? await getOrCreateDefaultWorld();
    await _validateNoteOrganization(db, worldId, note.folderId);
    final now = DateTime.now().toIso8601String();
    final row = Map<String, dynamic>.from(note.toMap());
    row['world_id'] = worldId;
    row['created_at'] ??= now;
    row['updated_at'] ??= now;
    return db.insert('notes', row);
  }

  Future<int> updateNote(Note note) async {
    final id = note.id;
    if (id == null) return 0;
    final db = await database;
    final existingRows = await db.query(
      'notes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (existingRows.isEmpty) return 0;
    final existing = Note.fromMap(existingRows.first);
    final worldId =
        note.worldId ?? existing.worldId ?? await getOrCreateDefaultWorld();
    await _validateNoteOrganization(db, worldId, note.folderId);
    return db.update(
      'notes',
      {
        'world_id': worldId,
        'folder_id': note.folderId,
        'title': note.title,
        'body': note.body,
        'tags': note.tags,
        'favorite': note.favorite ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> setNoteFavorite(int noteId, bool favorite) async {
    final db = await database;
    return db.update(
      'notes',
      {
        'favorite': favorite ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [noteId],
    );
  }

  Future<int> deleteNote(int noteId) async {
    final db = await database;
    return db.delete('notes', where: 'id = ?', whereArgs: [noteId]);
  }

  Future<Note?> getNoteById(int noteId) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'id = ?',
      whereArgs: [noteId],
      limit: 1,
    );
    return rows.isEmpty ? null : Note.fromMap(rows.first);
  }

  Future<List<Note>> getAllNotes() async {
    final db = await database;
    final rows = await db.query('notes', orderBy: 'updated_at DESC, id DESC');
    return rows.map((row) => Note.fromMap(row)).toList();
  }

  Future<List<Note>> getNotesForWorld(int worldId) async {
    final db = await database;
    final rows = await db.query(
      'notes',
      where: 'world_id = ?',
      whereArgs: [worldId],
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map((row) => Note.fromMap(row)).toList();
  }

  Future<int> insertRoute(RoutePlan route) async {
    final db = await database;
    final worldId = route.worldId ?? await getOrCreateDefaultWorld();
    final worldRows = await db.query(
      'worlds',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [worldId],
      limit: 1,
    );
    if (worldRows.isEmpty) {
      throw ArgumentError('Mundo não encontrado');
    }
    final now = DateTime.now().toIso8601String();
    final row = Map<String, dynamic>.from(route.toMap());
    row['world_id'] = worldId;
    row['created_at'] ??= now;
    row['updated_at'] ??= now;
    return db.insert('routes', row);
  }

  Future<int> updateRoute(RoutePlan route) async {
    final id = route.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'routes',
      {'name': route.name, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteRoute(int routeId) async {
    final db = await database;
    return db.delete('routes', where: 'id = ?', whereArgs: [routeId]);
  }

  Future<RoutePlan?> getRouteById(int routeId) async {
    final db = await database;
    final rows = await db.query(
      'routes',
      where: 'id = ?',
      whereArgs: [routeId],
      limit: 1,
    );
    return rows.isEmpty ? null : RoutePlan.fromMap(rows.first);
  }

  Future<List<RoutePlan>> getAllRoutes() async {
    final db = await database;
    final rows = await db.query('routes', orderBy: 'id ASC');
    return rows.map((row) => RoutePlan.fromMap(row)).toList();
  }

  Future<List<RoutePlan>> getRoutesForWorld(int worldId) async {
    final db = await database;
    final rows = await db.query(
      'routes',
      where: 'world_id = ?',
      whereArgs: [worldId],
      orderBy: 'id ASC',
    );
    return rows.map((row) => RoutePlan.fromMap(row)).toList();
  }

  Future<List<RouteStop>> getRouteStops(int routeId) async {
    final db = await database;
    final rows = await db.query(
      'route_stops',
      where: 'route_id = ?',
      whereArgs: [routeId],
      orderBy: 'position ASC, id ASC',
    );
    return rows.map((row) => RouteStop.fromMap(row)).toList();
  }

  Future<String?> _routeTargetLabel(
    DatabaseExecutor db,
    String targetType,
    int targetId,
  ) async {
    if (targetType == RouteStop.typeScene) {
      final rows = await db.query(
        'scenes',
        columns: ['name'],
        where: 'id = ?',
        whereArgs: [targetId],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['name'] as String?;
    }
    if (targetType == RouteStop.typeStructure) {
      final rows = await db.query(
        'structures',
        columns: ['name'],
        where: 'id = ?',
        whereArgs: [targetId],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['name'] as String?;
    }
    if (targetType == RouteStop.typeObjectMemory) {
      final rows = await db.query(
        'object_memories',
        columns: ['title'],
        where: 'id = ?',
        whereArgs: [targetId],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['title'] as String?;
    }
    return null;
  }

  Future<int> addRouteStop({
    required int routeId,
    required String targetType,
    required int targetId,
  }) async {
    if (!RouteStop.targetTypes.contains(targetType)) {
      throw ArgumentError('Tipo de parada inválido: $targetType');
    }
    final db = await database;
    return db.transaction((txn) async {
      final routeRows = await txn.query(
        'routes',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [routeId],
        limit: 1,
      );
      if (routeRows.isEmpty) {
        throw ArgumentError('Rota não encontrada');
      }
      final label = await _routeTargetLabel(txn, targetType, targetId);
      if (label == null) {
        throw ArgumentError('Destino da parada não encontrado');
      }
      final maxRows = await txn.rawQuery(
        'SELECT MAX(position) AS max_position FROM route_stops '
        'WHERE route_id = ?',
        [routeId],
      );
      final nextPosition = ((maxRows.first['max_position'] as int?) ?? -1) + 1;
      final now = DateTime.now().toIso8601String();
      final id = await txn.insert('route_stops', {
        'route_id': routeId,
        'position': nextPosition,
        'target_type': targetType,
        'target_id': targetId,
        'label': label,
        'created_at': now,
        'updated_at': now,
      });
      await txn.update(
        'routes',
        {'updated_at': now},
        where: 'id = ?',
        whereArgs: [routeId],
      );
      return id;
    });
  }

  Future<void> reorderRouteStops(int routeId, List<int> orderedStopIds) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'route_stops',
        columns: ['id', 'position'],
        where: 'route_id = ?',
        whereArgs: [routeId],
        orderBy: 'position ASC, id ASC',
      );
      final currentIds = rows.map((row) => row['id'] as int).toList();
      final orderedSet = orderedStopIds.toSet();
      if (orderedStopIds.length != currentIds.length ||
          orderedSet.length != currentIds.length ||
          !currentIds.every(orderedSet.contains)) {
        throw ArgumentError('Lista de paradas inválida');
      }
      for (var i = 0; i < orderedStopIds.length; i++) {
        await txn.update(
          'route_stops',
          {'position': -(i + 1)},
          where: 'id = ?',
          whereArgs: [orderedStopIds[i]],
        );
      }
      final now = DateTime.now().toIso8601String();
      for (var i = 0; i < orderedStopIds.length; i++) {
        await txn.update(
          'route_stops',
          {'position': i, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [orderedStopIds[i]],
        );
      }
      await txn.update(
        'routes',
        {'updated_at': now},
        where: 'id = ?',
        whereArgs: [routeId],
      );
    });
  }

  Future<int> deleteRouteStop(int stopId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'route_stops',
        columns: ['route_id'],
        where: 'id = ?',
        whereArgs: [stopId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final routeId = rows.first['route_id'] as int;
      final deleted = await txn.delete(
        'route_stops',
        where: 'id = ?',
        whereArgs: [stopId],
      );
      final remaining = await txn.query(
        'route_stops',
        columns: ['id'],
        where: 'route_id = ?',
        whereArgs: [routeId],
        orderBy: 'position ASC, id ASC',
      );
      for (var i = 0; i < remaining.length; i++) {
        await txn.update(
          'route_stops',
          {'position': i},
          where: 'id = ?',
          whereArgs: [remaining[i]['id']],
        );
      }
      await txn.update(
        'routes',
        {'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [routeId],
      );
      return deleted;
    });
  }

  Future<void> _createStructureTables(Database db) async {
    await db.execute('''
      CREATE TABLE structures (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'building',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        world_id INTEGER,
        folder_id INTEGER,
        favorite INTEGER NOT NULL DEFAULT 0,
        last_opened_at TEXT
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
        linked_structure_id INTEGER,
        offset_x REAL NOT NULL DEFAULT 0.0,
        offset_y REAL NOT NULL DEFAULT 0.0,
        scale REAL NOT NULL DEFAULT 1.0,
        rotation_deg REAL NOT NULL DEFAULT 0.0,
        fit_mode TEXT NOT NULL DEFAULT 'cover'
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
        floor_y REAL,
        world_id INTEGER,
        folder_id INTEGER,
        favorite INTEGER NOT NULL DEFAULT 0,
        last_opened_at TEXT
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
        offset_x REAL NOT NULL DEFAULT 0.0,
        offset_y REAL NOT NULL DEFAULT 0.0,
        scale REAL NOT NULL DEFAULT 1.0,
        rotation_deg REAL NOT NULL DEFAULT 0.0,
        fit_mode TEXT NOT NULL DEFAULT 'cover',
        FOREIGN KEY (scene_id) REFERENCES scenes(id) ON DELETE CASCADE,
        FOREIGN KEY (memory_id) REFERENCES memories(id) ON DELETE SET NULL
      )
    ''');
    await _createWorldFolderTables(db);
    await _insertDefaultWorld(db);
    await _createStructureTables(db);
    await _createCutoutTables(db);
    await _createObjectMemoryTable(db);
    await _createNoteRouteTables(db);
    await _createCustomPrefabTable(db);
    await _createSurfaceLayerTable(db);
  }

  Future<int> insertScene(Scene scene) async {
    final db = await database;
    final row = Map<String, dynamic>.from(scene.toMap());
    if (row['world_id'] == null) {
      row['world_id'] = await getOrCreateDefaultWorld();
    }
    return db.insert('scenes', row);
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

  Future<List<Hotspot>> getAllHotspots() async {
    final db = await database;
    final rows = await db.query('hotspots', orderBy: 'id ASC');
    return rows.map((row) => Hotspot.fromMap(row)).toList();
  }

  Future<List<Association>> getAllAssociations() async {
    final db = await database;
    final rows = await db.query(
      'associations',
      orderBy: 'hotspot_id ASC, memory_id ASC',
    );
    return rows.map((row) => Association.fromMap(row)).toList();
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
        'route_stops',
        where: "target_type = 'scene' AND target_id = ?",
        whereArgs: [sceneId],
      );
      await txn.delete(
        'route_stops',
        where:
            "target_type = 'object_memory' AND target_id IN "
            '(SELECT m.id FROM object_memories AS m '
            'INNER JOIN room_objects AS o ON o.id = m.room_object_id '
            'WHERE o.environment_id = ?)',
        whereArgs: [sceneId],
      );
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
    await db.delete(
      'surface_layers',
      where: 'target_type = ? AND target_id = ?',
      whereArgs: ['scene_part', partId],
    );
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

  Future<List<SurfaceLayer>> getSurfaceLayersForTarget(
    String targetType,
    int targetId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'surface_layers',
      where: 'target_type = ? AND target_id = ?',
      whereArgs: [targetType, targetId],
      orderBy: 'z_order ASC, id ASC',
    );
    return rows.map((row) => SurfaceLayer.fromMap(row)).toList();
  }

  Future<List<SurfaceLayer>> getAllSurfaceLayers() async {
    final db = await database;
    final rows = await db.query(
      'surface_layers',
      orderBy: 'target_type ASC, target_id ASC, z_order ASC, id ASC',
    );
    return rows.map((row) => SurfaceLayer.fromMap(row)).toList();
  }

  Future<int> insertSurfaceLayer(SurfaceLayer layer) async {
    final db = await database;
    final row = layer.toMap();
    row.remove('id');
    return db.insert('surface_layers', row);
  }

  Future<int> updateSurfaceLayer(SurfaceLayer layer) async {
    final id = layer.id;
    if (id == null) return 0;
    final db = await database;
    final row = layer.toMap();
    row.remove('id');
    return db.update('surface_layers', row, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteSurfaceLayer(int id) async {
    final db = await database;
    return db.delete('surface_layers', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteSurfaceLayersForTarget(
    String targetType,
    int targetId,
  ) async {
    final db = await database;
    return db.delete(
      'surface_layers',
      where: 'target_type = ? AND target_id = ?',
      whereArgs: [targetType, targetId],
    );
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
        'route_stops',
        where:
            "target_type = 'object_memory' AND target_id IN "
            '(SELECT id FROM object_memories WHERE room_object_id = ?)',
        whereArgs: [objectId],
      );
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
    return db.transaction((txn) async {
      await txn.delete(
        'route_stops',
        where: "target_type = 'object_memory' AND target_id = ?",
        whereArgs: [memoryId],
      );
      return txn.delete(
        'object_memories',
        where: 'id = ?',
        whereArgs: [memoryId],
      );
    });
  }

  Future<RoomObject?> getRoomObjectById(int objectId) async {
    final db = await database;
    final rows = await db.query(
      'room_objects',
      where: 'id = ?',
      whereArgs: [objectId],
      limit: 1,
    );
    return rows.isEmpty ? null : RoomObject.fromMap(rows.first);
  }

  Future<ObjectMemory?> getObjectMemoryById(int memoryId) async {
    final db = await database;
    final rows = await db.query(
      'object_memories',
      where: 'id = ?',
      whereArgs: [memoryId],
      limit: 1,
    );
    return rows.isEmpty ? null : ObjectMemory.fromMap(rows.first);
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
    final row = Map<String, dynamic>.from(structure.toMap());
    if (row['world_id'] == null) {
      row['world_id'] = await getOrCreateDefaultWorld();
    }
    return db.insert('structures', row);
  }

  Future<int> getOrCreateDefaultWorld() async {
    final db = await database;
    final rows = await db.query('worlds', orderBy: 'id ASC', limit: 1);
    if (rows.isNotEmpty) return rows.first['id'] as int;
    return _insertDefaultWorld(db);
  }

  Future<List<World>> getAllWorlds() async {
    final db = await database;
    final rows = await db.query('worlds', orderBy: 'id ASC');
    return rows.map((row) => World.fromMap(row)).toList();
  }

  Future<World?> getWorldById(int id) async {
    final db = await database;
    final rows = await db.query(
      'worlds',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return World.fromMap(rows.first);
  }

  Future<int> insertWorld(World world) async {
    final db = await database;
    return db.insert('worlds', world.toMap());
  }

  Future<int> renameWorld(int worldId, String name) async {
    final db = await database;
    return db.update(
      'worlds',
      {'name': name, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [worldId],
    );
  }

  Future<int> deleteWorld(int worldId) async {
    final db = await database;
    return db.transaction((txn) async {
      final worlds = await txn.query('worlds');
      if (worlds.length <= 1) return 0;
      final exists = worlds.any((row) => row['id'] == worldId);
      if (!exists) return 0;
      final folders = await txn.query(
        'folders',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      final scenes = await txn.query(
        'scenes',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      final structures = await txn.query(
        'structures',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      final notes = await txn.query(
        'notes',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      final routes = await txn.query(
        'routes',
        where: 'world_id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      if (folders.isNotEmpty ||
          scenes.isNotEmpty ||
          structures.isNotEmpty ||
          notes.isNotEmpty ||
          routes.isNotEmpty) {
        return 0;
      }
      return txn.delete('worlds', where: 'id = ?', whereArgs: [worldId]);
    });
  }

  Future<List<Folder>> getAllFolders() async {
    final db = await database;
    final rows = await db.query(
      'folders',
      orderBy: 'world_id ASC, sort_order ASC, id ASC',
    );
    return rows.map((row) => Folder.fromMap(row)).toList();
  }

  Future<List<Folder>> getFoldersForWorld(int worldId) async {
    final db = await database;
    final rows = await db.query(
      'folders',
      where: 'world_id = ?',
      whereArgs: [worldId],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map((row) => Folder.fromMap(row)).toList();
  }

  Future<Folder?> getFolderById(int id) async {
    final db = await database;
    final rows = await db.query(
      'folders',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Folder.fromMap(rows.first);
  }

  Future<int> insertFolder(Folder folder) async {
    final db = await database;
    return db.transaction((txn) async {
      final worldRows = await txn.query(
        'worlds',
        where: 'id = ?',
        whereArgs: [folder.worldId],
        limit: 1,
      );
      if (worldRows.isEmpty) {
        throw ArgumentError('Mundo não encontrado');
      }
      if (folder.parentId != null) {
        final parentRows = await txn.query(
          'folders',
          where: 'id = ?',
          whereArgs: [folder.parentId],
          limit: 1,
        );
        if (parentRows.isEmpty) {
          throw ArgumentError('Pasta pai não encontrada');
        }
        if (parentRows.first['world_id'] != folder.worldId) {
          throw ArgumentError('Pasta pai pertence a outro mundo');
        }
      }
      return txn.insert('folders', folder.toMap());
    });
  }

  Future<int> renameFolder(int folderId, String name) async {
    final db = await database;
    return db.update(
      'folders',
      {'name': name, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [folderId],
    );
  }

  Future<bool> wouldCreateFolderCycle(int folderId, int? newParentId) async {
    if (newParentId == null) return false;
    final db = await database;
    var current = newParentId;
    final visited = <int>{};
    while (true) {
      if (current == folderId) return true;
      if (!visited.add(current)) return false;
      final rows = await db.query(
        'folders',
        where: 'id = ?',
        whereArgs: [current],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final parent = rows.first['parent_id'] as int?;
      if (parent == null) return false;
      current = parent;
    }
  }

  Future<int> reparentFolder(int folderId, int? newParentId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'folders',
        where: 'id = ?',
        whereArgs: [folderId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final worldId = rows.first['world_id'] as int;
      if (newParentId != null) {
        if (newParentId == folderId) {
          throw ArgumentError('Ciclo de pastas não permitido');
        }
        final parentRows = await txn.query(
          'folders',
          where: 'id = ?',
          whereArgs: [newParentId],
          limit: 1,
        );
        if (parentRows.isEmpty) {
          throw ArgumentError('Pasta pai não encontrada');
        }
        if (parentRows.first['world_id'] != worldId) {
          throw ArgumentError('Pasta pai pertence a outro mundo');
        }
        var current = newParentId;
        final visited = <int>{};
        while (true) {
          if (current == folderId) {
            throw ArgumentError('Ciclo de pastas não permitido');
          }
          if (!visited.add(current)) break;
          final cursor = await txn.query(
            'folders',
            where: 'id = ?',
            whereArgs: [current],
            limit: 1,
          );
          if (cursor.isEmpty) break;
          final parent = cursor.first['parent_id'] as int?;
          if (parent == null) break;
          current = parent;
        }
      }
      return txn.update(
        'folders',
        {
          'parent_id': newParentId,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [folderId],
      );
    });
  }

  Future<int> deleteFolder(int folderId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'folders',
        where: 'id = ?',
        whereArgs: [folderId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final parentId = rows.first['parent_id'] as int?;
      final now = DateTime.now().toIso8601String();
      await txn.update(
        'folders',
        {'parent_id': parentId, 'updated_at': now},
        where: 'parent_id = ?',
        whereArgs: [folderId],
      );
      await txn.update(
        'scenes',
        {'folder_id': parentId},
        where: 'folder_id = ?',
        whereArgs: [folderId],
      );
      await txn.update(
        'structures',
        {'folder_id': parentId},
        where: 'folder_id = ?',
        whereArgs: [folderId],
      );
      await txn.update(
        'notes',
        {'folder_id': parentId},
        where: 'folder_id = ?',
        whereArgs: [folderId],
      );
      return txn.delete('folders', where: 'id = ?', whereArgs: [folderId]);
    });
  }

  Future<int> moveSceneToFolder(
    int sceneId, {
    required int worldId,
    int? folderId,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final sceneRows = await txn.query(
        'scenes',
        where: 'id = ?',
        whereArgs: [sceneId],
        limit: 1,
      );
      if (sceneRows.isEmpty) return 0;
      final worldRows = await txn.query(
        'worlds',
        where: 'id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      if (worldRows.isEmpty) {
        throw ArgumentError('Mundo não encontrado');
      }
      if (folderId != null) {
        final folderRows = await txn.query(
          'folders',
          where: 'id = ?',
          whereArgs: [folderId],
          limit: 1,
        );
        if (folderRows.isEmpty || folderRows.first['world_id'] != worldId) {
          throw ArgumentError('Pasta inválida para o mundo escolhido');
        }
      }
      return txn.update(
        'scenes',
        {'world_id': worldId, 'folder_id': folderId},
        where: 'id = ?',
        whereArgs: [sceneId],
      );
    });
  }

  Future<int> moveStructureToFolder(
    int structureId, {
    required int worldId,
    int? folderId,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'structures',
        where: 'id = ?',
        whereArgs: [structureId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final worldRows = await txn.query(
        'worlds',
        where: 'id = ?',
        whereArgs: [worldId],
        limit: 1,
      );
      if (worldRows.isEmpty) {
        throw ArgumentError('Mundo não encontrado');
      }
      if (folderId != null) {
        final folderRows = await txn.query(
          'folders',
          where: 'id = ?',
          whereArgs: [folderId],
          limit: 1,
        );
        if (folderRows.isEmpty || folderRows.first['world_id'] != worldId) {
          throw ArgumentError('Pasta inválida para o mundo escolhido');
        }
      }
      return txn.update(
        'structures',
        {'world_id': worldId, 'folder_id': folderId},
        where: 'id = ?',
        whereArgs: [structureId],
      );
    });
  }

  Future<int> setSceneFavorite(int sceneId, bool favorite) async {
    final db = await database;
    return db.update(
      'scenes',
      {'favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [sceneId],
    );
  }

  Future<int> setStructureFavorite(int structureId, bool favorite) async {
    final db = await database;
    return db.update(
      'structures',
      {'favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [structureId],
    );
  }

  Future<int> markSceneOpened(int sceneId) async {
    final db = await database;
    return db.update(
      'scenes',
      {'last_opened_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [sceneId],
    );
  }

  Future<int> markStructureOpened(int structureId) async {
    final db = await database;
    return db.update(
      'structures',
      {'last_opened_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [structureId],
    );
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
      await txn.delete(
        'route_stops',
        where: "target_type = 'structure' AND target_id = ?",
        whereArgs: [structureId],
      );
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

  Future<List<CustomPrefab>> getCustomPrefabs() async {
    final db = await database;
    final rows = await db.query('custom_prefabs', orderBy: 'id ASC');
    return rows.map((row) => CustomPrefab.fromMap(row)).toList();
  }

  Future<CustomPrefab?> getCustomPrefabById(int id) async {
    final db = await database;
    final rows = await db.query(
      'custom_prefabs',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return CustomPrefab.fromMap(rows.first);
  }

  Future<int> insertCustomPrefab(CustomPrefab prefab) async {
    final db = await database;
    return db.insert('custom_prefabs', prefab.toMap());
  }

  Future<int> updateCustomPrefab(CustomPrefab prefab) async {
    final id = prefab.id;
    if (id == null) return 0;
    final db = await database;
    return db.update(
      'custom_prefabs',
      prefab.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteCustomPrefab(int id) async {
    final db = await database;
    return db.delete('custom_prefabs', where: 'id = ?', whereArgs: [id]);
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
    List<Map<String, dynamic>> worlds = const [],
    List<Map<String, dynamic>> folders = const [],
    List<Map<String, dynamic>> notes = const [],
    List<Map<String, dynamic>> routes = const [],
    List<Map<String, dynamic>> routeStops = const [],
    List<Map<String, dynamic>> customPrefabs = const [],
    List<Map<String, dynamic>> surfaceLayers = const [],
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('surface_layers');
      await txn.delete('custom_prefabs');
      await txn.delete('route_stops');
      await txn.delete('routes');
      await txn.delete('notes');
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
      await txn.delete('folders');
      await txn.delete('worlds');

      final now = DateTime.now().toIso8601String();
      final worldRows = worlds
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      if (worldRows.isEmpty) {
        worldRows.add({
          'id': 1,
          'name': 'Meu mundo',
          'created_at': now,
          'updated_at': now,
        });
      }
      int? defaultWorldId;
      for (var i = 0; i < worldRows.length; i++) {
        final row = worldRows[i];
        row['name'] ??= 'Meu mundo';
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        final insertedId = await txn.insert('worlds', row);
        if (i == 0) {
          defaultWorldId = (row['id'] as int?) ?? insertedId;
        }
      }
      defaultWorldId ??= 1;
      for (final folder in folders) {
        final row = Map<String, dynamic>.from(folder);
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        await txn.insert('folders', row);
      }
      Map<String, dynamic> withOrganization(Map<String, dynamic> source) {
        final row = Map<String, dynamic>.from(source);
        row['world_id'] ??= defaultWorldId;
        if (!row.containsKey('folder_id')) row['folder_id'] = null;
        if (row['favorite'] == null) row['favorite'] = 0;
        if (!row.containsKey('last_opened_at')) row['last_opened_at'] = null;
        return row;
      }

      for (final row in scenes) {
        await txn.insert('scenes', withOrganization(row));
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
        await txn.insert('structures', withOrganization(row));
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
      for (final note in notes) {
        final row = Map<String, dynamic>.from(note);
        row['world_id'] ??= defaultWorldId;
        if (!row.containsKey('folder_id')) row['folder_id'] = null;
        row['title'] ??= '';
        row['body'] ??= '';
        row['tags'] ??= '';
        row['favorite'] ??= 0;
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        await txn.insert('notes', row);
      }
      for (final route in routes) {
        final row = Map<String, dynamic>.from(route);
        row['world_id'] ??= defaultWorldId;
        row['name'] ??= 'Percurso';
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        await txn.insert('routes', row);
      }
      for (final stop in routeStops) {
        final row = Map<String, dynamic>.from(stop);
        row['position'] ??= 0;
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        await txn.insert('route_stops', row);
      }
      for (final prefab in customPrefabs) {
        final row = Map<String, dynamic>.from(prefab);
        row['name'] ??= 'Prefab';
        row['category'] = normalizeCustomPrefabCategory(
          row['category'] as String?,
        );
        row['blocks_json'] ??= '[]';
        row['created_at'] ??= now;
        row['updated_at'] ??= now;
        await txn.insert('custom_prefabs', row);
      }
      for (final layer in surfaceLayers) {
        final row = Map<String, dynamic>.from(layer);
        row['z_order'] ??= 0;
        row['offset_x'] ??= 0.0;
        row['offset_y'] ??= 0.0;
        row['scale'] ??= 1.0;
        row['rotation_deg'] ??= 0.0;
        row['opacity'] ??= 1.0;
        row['visible'] ??= 1;
        row['created_at'] ??= now;
        await txn.insert('surface_layers', row);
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
    final worlds = await db.query('worlds', orderBy: 'id ASC');
    final folders = await db.query(
      'folders',
      orderBy: 'world_id ASC, sort_order ASC, id ASC',
    );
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
    final notes = await db.query('notes', orderBy: 'id ASC');
    final routes = await db.query('routes', orderBy: 'id ASC');
    final routeStops = await db.query(
      'route_stops',
      orderBy: 'route_id ASC, position ASC, id ASC',
    );
    final customPrefabs = await db.query('custom_prefabs', orderBy: 'id ASC');
    final surfaceLayers = await db.query(
      'surface_layers',
      orderBy: 'target_type ASC, target_id ASC, z_order ASC, id ASC',
    );

    final backup = <String, dynamic>{
      'version': 16,
      'exportedAt': DateTime.now().toIso8601String(),
      'worlds': worlds,
      'folders': folders,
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
      'notes': notes,
      'routes': routes,
      'routeStops': routeStops,
      'customPrefabs': customPrefabs,
      'surfaceLayers': surfaceLayers,
    };

    final dir = directory ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'ske_backup.json'));
    await file.writeAsString(jsonEncode(backup));
    return file.path;
  }
}
