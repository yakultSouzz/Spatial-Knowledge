# 02 — Arquivos Críticos (Dump para Arquitetura)
- **Data/Hora (UTC):** 2026-12-04 14:41:57 UTC
- **Executado por:** OpenCode (agente CLI)
- **Branch base:** main @ da1d6dd
- **Objetivo:** subsidiar o desenho do ImportService e a estratégia de testes de round-trip do Ciclo 02.

## 1. main.dart
```dart
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/screens/scene_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.initDb();
  runApp(const SkeApp());
}

class SkeApp extends StatelessWidget {
  const SkeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spatial Knowledge Explorer',
      theme: ThemeData.dark(),
      home: const SceneListScreen(),
    );
  }
}
```

## 2. scene_list_screen.dart
```dart
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/services/file_service.dart';

class SceneListScreen extends StatefulWidget {
  const SceneListScreen({super.key});

  @override
  State<SceneListScreen> createState() => _SceneListScreenState();
}

class _SceneListScreenState extends State<SceneListScreen> {
  late Future<List<Scene>> _scenesFuture;

  @override
  void initState() {
    super.initState();
    _scenesFuture = DatabaseHelper.instance.getAllScenes();
  }

  void _reloadScenes() {
    setState(() {
      _scenesFuture = DatabaseHelper.instance.getAllScenes();
    });
  }

  Future<void> _openScene(Scene scene) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => SceneViewer(scene: scene)),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  Future<void> _openUniverseMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const UniverseMapScreen()),
    );
    if (!mounted) {
      return;
    }
    _reloadScenes();
  }

  void _showCreateSceneDialog() {
    final nameController = TextEditingController();
    String? selectedImagePath;
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E1E),
              title: const Text('Nova cena'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      key: const Key('new_scene_name_field'),
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Nova Cena',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      key: const Key('pick_new_scene_image_button'),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Escolher Imagem da Galeria'),
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (picked == null) {
                          return;
                        }
                        final savedPath = await FileService()
                            .saveImagePermanently(picked.path);
                        if (!dialogContext.mounted) {
                          return;
                        }
                        setDialogState(() => selectedImagePath = savedPath);
                      },
                    ),
                    if (selectedImagePath != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        selectedImagePath!,
                        key: const Key('new_scene_image_path'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  key: const Key('cancel_scene_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('save_scene_button'),
                  onPressed: () => _createScene(
                    dialogContext,
                    nameController.text.trim(),
                    selectedImagePath,
                  ),
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameController.dispose();
      });
    });
  }

  Future<void> _createScene(
    BuildContext dialogContext,
    String name,
    String? imagePath,
  ) async {
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        dialogContext,
      ).showSnackBar(const SnackBar(content: Text('Informe o nome da cena')));
      return;
    }

    await DatabaseHelper.instance.insertScene(
      Scene(
        name: name,
        imagePath: imagePath?.isNotEmpty == true
            ? imagePath!
            : 'assets/salar.jpg',
        createdAt: DateTime.now(),
      ),
    );

    if (!dialogContext.mounted) {
      return;
    }
    Navigator.of(dialogContext).pop();
    if (!mounted) {
      return;
    }
    _reloadScenes();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Cena criada com sucesso')));
  }

  Future<void> _confirmExportBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('export_backup_dialog'),
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Exportar backup'),
          content: const Text(
            'O backup inclui todas as cenas, objetos e memórias. Imagens da galeria não serão incluídas neste arquivo, apenas os textos e caminhos.',
          ),
          actions: [
            TextButton(
              key: const Key('cancel_export_backup_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_export_backup_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Exportar'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }

    try {
      final path = await DatabaseHelper.instance.exportDatabaseToJson();
      await Share.shareXFiles([XFile(path)], text: 'Backup do SKE');
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao exportar backup: $e')),
      );
    }
  }

  Future<void> _confirmDeleteScene(Scene scene) async {
    final sceneId = scene.id;
    if (sceneId == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('delete_scene_dialog'),
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Excluir cena'),
          content: Text(
            "Deseja excluir a cena '${scene.name}'? Todos os pontos de interesse e portais desta cena serão removidos.",
          ),
          actions: [
            TextButton(
              key: const Key('cancel_delete_scene_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirm_delete_scene_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await DatabaseHelper.instance.deleteScene(sceneId);
    if (!mounted) {
      return;
    }
    _reloadScenes();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Cena excluída')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Universo Mental'),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('open_universe_map_button'),
            icon: const Icon(Icons.hub),
            tooltip: 'Mapa do Universo',
            onPressed: _openUniverseMap,
          ),
          IconButton(
            key: const Key('export_backup_button'),
            icon: const Icon(Icons.share),
            tooltip: 'Exportar backup',
            onPressed: _confirmExportBackup,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_scene_button'),
        backgroundColor: Colors.amber,
        foregroundColor: Colors.black,
        tooltip: 'Adicionar cena',
        onPressed: _showCreateSceneDialog,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Scene>>(
        future: _scenesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erro ao carregar cenas: ${snapshot.error}'),
            );
          }

          final scenes = snapshot.data ?? const <Scene>[];
          if (scenes.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.public_off,
                      size: 72,
                      color: Colors.amber,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Seu Universo Mental está vazio',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Crie sua primeira cena para começar a construir seu mundo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      key: const Key('empty_create_scene_button'),
                      onPressed: _showCreateSceneDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Criar Minha Primeira Cena'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            key: const Key('scene_list'),
            padding: const EdgeInsets.all(16),
            itemCount: scenes.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final scene = scenes[index];
              return Card(
                color: const Color(0xFF1E1E1E),
                child: ListTile(
                  key: Key('scene_tile_${scene.id}'),
                  leading: const Icon(Icons.public, color: Colors.amber),
                  title: Text(scene.name),
                  subtitle: Text(
                    scene.imagePath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openScene(scene),
                  onLongPress: () => _confirmDeleteScene(scene),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
```

## 3. database_helper.dart
```dart
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:ske/models/association.dart';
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
        version: 5,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    if (Platform.isAndroid) {
      final databasesPath = await getDatabasesPath();
      return openDatabase(
        p.join(databasesPath, 'ske.db'),
        version: 5,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    return openDatabase(
      p.join(Directory.current.path, 'ske.db'),
      version: 5,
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
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN targetSceneId INTEGER',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE scenes ADD COLUMN is360 INTEGER DEFAULT 0',
      );
    }
    if (oldVersion < 4) {
      await db.execute(
        'ALTER TABLE hotspots ADD COLUMN customIconPath TEXT',
      );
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
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scenes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        image_path TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is360 INTEGER DEFAULT 0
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
      {
        'name': scene.name,
        'image_path': scene.imagePath,
      },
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
        'hotspots',
        where: 'scene_id = ?',
        whereArgs: [sceneId],
      );
      return txn.delete(
        'scenes',
        where: 'id = ?',
        whereArgs: [sceneId],
      );
    });
  }

  Future<int> deleteHotspot(int hotspotId) async {
    return _database!.delete(
      'hotspots',
      where: 'id = ?',
      whereArgs: [hotspotId],
    );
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

    final backup = <String, dynamic>{
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'scenes': scenes,
      'hotspots': hotspots,
      'memories': memories,
      'associations': associations,
    };

    final dir = directory ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'ske_backup.json'));
    await file.writeAsString(jsonEncode(backup));
    return file.path;
  }
}
```

## 4. scene.dart
```dart
class Scene {
  final int? id;
  final String name;
  final String imagePath;
  final DateTime createdAt;

  Scene({
    this.id,
    required this.name,
    required this.imagePath,
    required this.createdAt,
  });

  factory Scene.fromMap(Map<String, dynamic> map) {
    return Scene(
      id: map['id'] as int?,
      name: map['name'] as String,
      imagePath: map['image_path'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
```

## 5. hotspot.dart
```dart
class Hotspot {
  final int? id;
  final int sceneId;
  final double xCoord;
  final double yCoord;
  final String type;
  final String label;
  final int? targetSceneId;
  final String? customIconPath;
  final double scale;
  final double rotation;
  final int zIndex;

  Hotspot({
    this.id,
    required this.sceneId,
    required this.xCoord,
    required this.yCoord,
    required this.type,
    required this.label,
    this.targetSceneId,
    this.customIconPath,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.zIndex = 0,
  });

  factory Hotspot.fromMap(Map<String, dynamic> map) {
    return Hotspot(
      id: map['id'] as int?,
      sceneId: map['scene_id'] as int,
      xCoord: (map['x_coord'] as num).toDouble(),
      yCoord: (map['y_coord'] as num).toDouble(),
      type: map['type'] as String,
      label: map['label'] as String,
      targetSceneId: map['targetSceneId'] as int?,
      customIconPath: map['customIconPath'] as String?,
      scale: (map['scale'] as num?)?.toDouble() ?? 1.0,
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0.0,
      zIndex: (map['zIndex'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'scene_id': sceneId,
      'x_coord': xCoord,
      'y_coord': yCoord,
      'type': type,
      'label': label,
      'targetSceneId': targetSceneId,
      'customIconPath': customIconPath,
      'scale': scale,
      'rotation': rotation,
      'zIndex': zIndex,
    };
  }
}
```

## 6. memory.dart
```dart
class Memory {
  final int? id;
  final String title;
  final String contentMarkdown;
  final DateTime createdAt;
  final DateTime updatedAt;

  Memory({
    this.id,
    required this.title,
    required this.contentMarkdown,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Memory.fromMap(Map<String, dynamic> map) {
    return Memory(
      id: map['id'] as int?,
      title: map['title'] as String,
      contentMarkdown: map['content_markdown'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content_markdown': contentMarkdown,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
```

## 7. association.dart
```dart
class Association {
  final int hotspotId;
  final int memoryId;
  final String relationType;

  Association({
    required this.hotspotId,
    required this.memoryId,
    required this.relationType,
  });

  factory Association.fromMap(Map<String, dynamic> map) {
    return Association(
      hotspotId: map['hotspot_id'] as int,
      memoryId: map['memory_id'] as int,
      relationType: map['relation_type'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'hotspot_id': hotspotId,
      'memory_id': memoryId,
      'relation_type': relationType,
    };
  }
}
```

## 8. file_service.dart
```dart
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileService {
  Future<String> saveImagePermanently(String sourcePath) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final extension = p.extension(sourcePath);
    final fileName =
        'scene_${DateTime.now().millisecondsSinceEpoch}${extension.isEmpty ? '.jpg' : extension}';
    final newPath = p.join(documentsDirectory.path, fileName);
    await File(sourcePath).copy(newPath);
    return newPath;
  }
}
```

## 9. Localização do botão de Export
```text
$ grep -nE "export|backup|Share|share_plus|IconButton|FloatingActionButton|PopupMenu" lib/screens/scene_list_screen.dart
3:import 'package:share_plus/share_plus.dart';
174:          key: const Key('export_backup_dialog'),
176:          title: const Text('Exportar backup'),
178:            'O backup inclui todas as cenas, objetos e memórias. Imagens da galeria não serão incluídas neste arquivo, apenas os textos e caminhos.',
182:              key: const Key('cancel_export_backup_button'),
187:              key: const Key('confirm_export_backup_button'),
200:      final path = await DatabaseHelper.instance.exportDatabaseToJson();
201:      await Share.shareXFiles([XFile(path)], text: 'Backup do SKE');
207:        SnackBar(content: Text('Erro ao exportar backup: $e')),
264:          IconButton(
270:          IconButton(
271:            key: const Key('export_backup_button'),
273:            tooltip: 'Exportar backup',
278:      floatingActionButton: FloatingActionButton(
---
$ grep -rnE "exportBackup|exportData|_export|backup" lib/ | grep -v "ciclo-02"
lib/database/database_helper.dart:445:  Future<String> exportDatabaseToJson({Directory? directory}) async {
lib/database/database_helper.dart:455:    final backup = <String, dynamic>{
lib/database/database_helper.dart:465:    final file = File(p.join(dir.path, 'ske_backup.json'));
lib/database/database_helper.dart:466:    await file.writeAsString(jsonEncode(backup));
lib/screens/scene_list_screen.dart:174:          key: const Key('export_backup_dialog'),
lib/screens/scene_list_screen.dart:176:          title: const Text('Exportar backup'),
lib/screens/scene_list_screen.dart:178:            'O backup inclui todas as cenas, objetos e memórias. Imagens da galeria não serão incluídas neste arquivo, apenas os textos e caminhos.',
lib/screens/scene_list_screen.dart:182:              key: const Key('cancel_export_backup_button'),
lib/screens/scene_list_screen.dart:187:              key: const Key('confirm_export_backup_button'),
lib/screens/scene_list_screen.dart:200:      final path = await DatabaseHelper.instance.exportDatabaseToJson();
lib/screens/scene_list_screen.dart:207:        SnackBar(content: Text('Erro ao exportar backup: $e')),
lib/screens/scene_list_screen.dart:271:            key: const Key('export_backup_button'),
lib/screens/scene_list_screen.dart:273:            tooltip: 'Exportar backup',
---
$ grep -rnE "Share\.|SharePlus|shareXFiles|share_plus" lib/
lib/screens/scene_list_screen.dart:3:import 'package:share_plus/share_plus.dart';
lib/screens/scene_list_screen.dart:201:      await Share.shareXFiles([XFile(path)], text: 'Backup do SKE');
```

**Botão de export localizado em:** `lib/screens/scene_list_screen.dart:270`. **Handler:** `_confirmExportBackup`.

## 10. Inventário de testes
```text
$ find test -type f -name "*.dart" | sort
test/database_test.dart
test/widget_test.dart
---
===== test/widget_test.dart =====
import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Finder memoryContentContaining(String text) {
  return find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  );
}

void main() {
  late Scene salarScene;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
    final scenes = await DatabaseHelper.instance.getAllScenes();
    salarScene = scenes.first;
  });

===== test/database_test.dart =====
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/association.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/memory.dart';
import 'package:ske/models/scene.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('inserts and retrieves a memory', () async {
    final now = DateTime.now();
    final memory = Memory(
      title: 'Memória de teste',
      contentMarkdown: '# Conteúdo\nteste',
      createdAt: now,
      updatedAt: now,
    );

    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final id = await DatabaseHelper.instance.insertMemory(memory);
    final memories = await DatabaseHelper.instance.getAllMemories();

```

**Existem 2 arquivos de teste; cobertura aparente:** banco (CRUD, exclusão, propriedades espaciais, export JSON) e widgets (navegação, memórias, hotspots, construtor, parallax, mapa, estado vazio e arraste).

## 11. Análise assistida
**P1.** Nenhum método explícito de exclusão em massa (`deleteAllScenes`, `clearDatabase`, `truncate`). Existem apenas exclusões por ID: `Future<int> deleteScene(int sceneId)`, `Future<int> deleteHotspot(int hotspotId)` e `Future<int> deleteMemory(int memoryId)`; `deleteScene` remove em cascata os filhos daquela cena via transação.

**P2.** Sim, em `Future<int> deleteScene(int sceneId)`, que usa `db.transaction((txn) async { ... })` para apagar `associations`, `hotspots` e `scenes`. Nenhum outro método usa transação.

**P3.** Nenhum dos quatro modelos implementa `==`, `hashCode` ou `copyWith`: `Scene` (não/não/não), `Hotspot` (não/não/não), `Memory` (não/não/não) e `Association` (não/não/não).

**P4.** Nenhuma classe é registrada via `ChangeNotifierProvider`, `Provider` ou `MultiProvider`. `main.dart` apenas inicializa o `DatabaseHelper` e usa `SceneListScreen` como `home`; o estado é local em `StatefulWidget`/`FutureBuilder`.

**P5.** O export está localizado em `DatabaseHelper.exportDatabaseToJson({Directory? directory})`. As chaves de topo do JSON são `version` (valor `1`), `exportedAt` (ISO-8601), `scenes`, `hotspots`, `memories` e `associations`; cada chave de dados contém a lista de linhas cruas do banco. O arquivo `ske_backup.json` é gravado no diretório temporário (ou no `Directory` informado) e compartilhado via `Share.shareXFiles`.

**P6.** Sim. `database_helper.dart` usa `Directory.current.path` para abrir o banco fora do Android, `getDatabasesPath()` no Android, `getTemporaryDirectory()` e `File(...).writeAsString(...)` no `exportDatabaseToJson`. `file_service.dart` usa `getApplicationDocumentsDirectory()` e `File(sourcePath).copy(newPath)` para persistir imagens. Nenhum modelo persiste arquivos diretamente.

## 12. Observações do executor
- **Riscos identificados ao desenhar o ImportService:**
  - O JSON exporta linhas cruas do banco, incluindo IDs e a coluna legada `is360`; o import precisa validar e mapear diretamente para o schema v5.
  - O `version: 1` do backup é independente da versão 5 do banco; é necessário definir compatibilidade e rejeitar versões desconhecidas.
  - O export não inclui arquivos de imagem, apenas caminhos locais; importar em outro dispositivo pode deixar imagens ausentes.
  - Não há operação de limpeza global do banco; uma importação por substituição precisará de transação com ordem segura de exclusão/inserção e preservação de FKs.
  - IDs fixos e referências cruzadas (`scene_id`, `targetSceneId`, `hotspot_id`, `memory_id`) exigem estratégia de remapeamento ou preservação explícita.
  - Vários métodos de escrita usam `_database!` diretamente; o import deve garantir `initDb()` antes e executar tudo em uma única transação.
- **Dependências ocultas encontradas:**
  - Não há provider/notifier global; após importar, a UI precisa chamar `_reloadScenes()` ou recriar o `FutureBuilder`, senão a lista permanece desatualizada.
  - `Share.shareXFiles` é usado apenas na exportação; não há fluxo de seleção/leitura de arquivo para importação.
  - Testes usam banco em memória e `seedDatabase()`; o ImportService não deve disparar seed nem assumir dados existentes.
- **Recomendações curtas para o plano de arquitetura:**
  - Criar `ImportService` com parse, validação de chaves/versão, preview dry-run e confirmação antes da transação.
  - Adicionar ao `DatabaseHelper` métodos transacionais de limpeza e inserção em lote, respeitando a ordem `associations` → `hotspots`/`memories` → `scenes`.
  - Definir política de IDs (preservar com remapeamento de referências ou substituir tudo) e tratar `is360` como campo legado ignorado.
  - Validar imagens referenciadas e oferecer fallback; futuro pacote de backup pode incluir os arquivos.
  - Adicionar testes de round-trip export/import, versão inválida, referências quebradas, imagens ausentes e rollback.
