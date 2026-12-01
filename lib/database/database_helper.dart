import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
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
        version: 1,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
      );
    }

    if (Platform.isAndroid) {
      final databasesPath = await getDatabasesPath();
      return openDatabase(
        p.join(databasesPath, 'ske.db'),
        version: 1,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
      );
    }

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    return openDatabase(
      p.join(Directory.current.path, 'ske.db'),
      version: 1,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scenes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        image_path TEXT NOT NULL,
        created_at TEXT NOT NULL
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
  }

  Future<void> insertScene(Scene scene) async {
    await _database!.insert('scenes', scene.toMap());
  }

  Future<void> insertHotspot(Hotspot hotspot) async {
    await _database!.insert('hotspots', hotspot.toMap());
  }

  Future<Scene?> getFirstScene() async {
    final rows = await _database!.query('scenes', limit: 1);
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
    if (rows.isNotEmpty) {
      return;
    }

    final now = DateTime.now();
    await insertScene(
      Scene(
        id: 1,
        name: 'Salar de Uyuni',
        imagePath:
            'https://images.unsplash.com/photo-1580619305218-8423a7ef79b4?q=80&w=1200&auto=format&fit=crop',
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
  }

  Future<int> insertMemory(Memory memory) async {
    final db = await database;
    return db.insert('memories', memory.toMap());
  }

  Future<List<Memory>> getAllMemories() async {
    final db = await database;
    final rows = await db.query('memories', orderBy: 'id ASC');
    return rows.map((row) => Memory.fromMap(row)).toList();
  }
}
