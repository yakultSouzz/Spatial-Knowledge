import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ske/models/memory.dart';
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
